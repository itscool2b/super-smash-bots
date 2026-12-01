// Anonymous visit + presence tracking stored in D1 (binding DB).
// Privacy: no raw IPs. A visitor id is sha256(daily random salt + IP + UA), and each salt
// is deleted after a day, so ids cannot be linked across days or reversed.

export const TZ = "America/New_York";
const dayFmt = new Intl.DateTimeFormat("en-CA", { timeZone: TZ, year: "numeric", month: "2-digit", day: "2-digit" });

export const now = () => Math.floor(Date.now() / 1000);
export const dayOf = (ms = Date.now()) => dayFmt.format(new Date(ms));
export const daysAgo = (n) => dayOf(Date.now() - n * 86400000);

const BOT_RE = /bot|crawl|spider|slurp|preview|facebookexternalhit|embedly|curl|wget|python|httpclient|headless|lighthouse|monitor|uptime/i;
export const isBot = (ua) => !ua || BOT_RE.test(ua);

export function deviceOf(ua = "") {
  if (/ipad|tablet|playbook|silk|(android(?!.*mobile))/i.test(ua)) return "tablet";
  if (/mobi|iphone|ipod|android|blackberry|opera mini|iemobile/i.test(ua)) return "mobile";
  return "desktop";
}

export function refHost(referer, selfHost) {
  if (!referer) return null;
  try {
    const h = new URL(referer).hostname.replace(/^www\./, "");
    if (!h || h === selfHost.replace(/^www\./, "")) return null;
    return h.slice(0, 120);
  } catch {
    return null;
  }
}

const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
export const sha256 = async (s) => hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)));

let saltCache = { day: "", salt: "" };
async function dailySalt(db, day) {
  if (saltCache.day === day) return saltCache.salt;
  const fresh = hex(crypto.getRandomValues(new Uint8Array(32)));
  await db.prepare("INSERT OR IGNORE INTO salts(day, salt) VALUES (?, ?)").bind(day, fresh).run();
  const row = await db.prepare("SELECT salt FROM salts WHERE day = ?").bind(day).first();
  saltCache = { day, salt: row.salt };
  return row.salt;
}

export async function visitorId(db, request, day) {
  let ip = request.headers.get("CF-Connecting-IP") || "";
  // IPv6 clients rotate the interface half of their address; key on the /64 network instead.
  if (ip.includes(":")) ip = ip.split(":").slice(0, 4).join(":");
  const ua = request.headers.get("User-Agent") || "";
  return (await sha256(`${await dailySalt(db, day)}|${ip}|${ua}`)).slice(0, 24);
}

function meta(request) {
  const ua = request.headers.get("User-Agent") || "";
  return { ua, country: (request.cf && request.cf.country) || null, device: deviceOf(ua) };
}

// Called (via waitUntil) when the game page HTML is served to a real browser.
export async function recordPageview(env, request, path) {
  const { ua, country, device } = meta(request);
  if (isBot(ua)) return;
  const url = new URL(request.url);
  const day = dayOf();
  const vid = await visitorId(env.DB, request, day);
  await env.DB.batch([
    env.DB.prepare(
      "INSERT INTO pageviews(ts, day, vid, path, referrer, country, device) VALUES (?, ?, ?, ?, ?, ?, ?)"
    ).bind(now(), day, vid, path, refHost(request.headers.get("Referer"), url.hostname), country, device),
    env.DB.prepare("INSERT INTO counters(k, n) VALUES ('pageviews', 1) ON CONFLICT(k) DO UPDATE SET n = n + 1"),
  ]);
}

const EVENTS = new Set(["start", "beat", "game_start", "match_start", "match_end"]);
const SID_RE = /^[a-f0-9]{16,40}$/;

// POST /api/t  {e, sid, r}  from the heartbeat script injected into index.html.
export async function handleTrack(env, request, ctx) {
  if (request.method !== "POST") return new Response(null, { status: 405, headers: { Allow: "POST" } });
  const { ua, country, device } = meta(request);
  if (isBot(ua)) return new Response(null, { status: 204 });
  if (env.TRACK_LIMIT) {
    const { success } = await env.TRACK_LIMIT.limit({ key: request.headers.get("CF-Connecting-IP") || "?" });
    if (!success) return new Response(null, { status: 429 });
  }
  let body;
  try {
    body = JSON.parse((await request.text()).slice(0, 2000));
  } catch {
    return new Response(null, { status: 400 });
  }
  const e = String(body.e || "");
  const sid = String(body.sid || "");
  if (!EVENTS.has(e) || !SID_RE.test(sid)) return new Response(null, { status: 400 });
  const t = now();
  const db = env.DB;
  const work = (async () => {
    if (e === "start") {
      const day = dayOf();
      const vid = await visitorId(db, request, day);
      const ref = refHost(String(body.r || ""), new URL(request.url).hostname);
      await db
        .prepare(
          `INSERT INTO sessions(sid, vid, day, started, last_seen, country, device, referrer)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(sid) DO UPDATE SET last_seen = excluded.last_seen`
        )
        .bind(sid, vid, day, t, t, country, device, ref)
        .run();
    } else if (e === "beat") {
      await db.prepare("UPDATE sessions SET last_seen = ? WHERE sid = ?").bind(t, sid).run();
    } else if (e === "game_start") {
      await db.prepare("UPDATE sessions SET last_seen = ?, game_started = 1 WHERE sid = ?").bind(t, sid).run();
    } else if (e === "match_start") {
      await db.batch([
        db.prepare("UPDATE sessions SET last_seen = ?, matches = matches + 1 WHERE sid = ?").bind(t, sid),
        db.prepare("INSERT INTO counters(k, n) VALUES ('matches', 1) ON CONFLICT(k) DO UPDATE SET n = n + 1"),
      ]);
    } else if (e === "match_end") {
      await db.prepare("UPDATE sessions SET last_seen = ?, matches_done = matches_done + 1 WHERE sid = ?").bind(t, sid).run();
    }
  })();
  ctx.waitUntil(work.catch((err) => console.error("track", err)));
  return new Response(null, { status: 204, headers: { "Cache-Control": "no-store" } });
}

// Small heartbeat injected before </body> of the game page. Pings every 30s while the tab is
// visible so "active now" is real, and reports when the engine finishes loading and when matches
// start/end (battle.gd calls window.ssbTrack via JavaScriptBridge).
export const HEARTBEAT_JS = `<script>(function(){try{
var E='/api/t',K='ssb_sid',sid=sessionStorage.getItem(K);
if(!sid){sid=(crypto.randomUUID?crypto.randomUUID():String(Math.random()).slice(2)+Date.now()).replace(/[^a-f0-9]/g,'').slice(0,32);while(sid.length<16)sid+='0';sessionStorage.setItem(K,sid);}
function send(e){try{fetch(E,{method:'POST',keepalive:true,headers:{'content-type':'application/json'},body:JSON.stringify({e:e,sid:sid,r:document.referrer||''})}).catch(function(){});}catch(_){}}
send('start');
setInterval(function(){if(document.visibilityState==='visible')send('beat');},30000);
document.addEventListener('visibilitychange',function(){if(document.visibilityState==='visible')send('beat');});
var gs=setInterval(function(){if(!document.getElementById('status')){clearInterval(gs);send('game_start');}},1000);
window.ssbTrack=function(e){if(e==='match_start'||e==='match_end')send(e);};
}catch(_){}})();</script>`;

export async function stats(env) {
  const db = env.DB;
  const t = now();
  const today = dayOf();
  const d7 = daysAgo(6);
  const d30 = daysAgo(29);
  const [act, actPlaying, pvDaily, sDaily, refs, countries, devices, recent, counters] = (
    await db.batch([
      db.prepare("SELECT COUNT(*) AS n FROM sessions WHERE last_seen > ?").bind(t - 120),
      db.prepare("SELECT COUNT(*) AS n FROM sessions WHERE last_seen > ? AND game_started = 1").bind(t - 120),
      db.prepare("SELECT day, COUNT(*) AS visits, COUNT(DISTINCT vid) AS uniques FROM pageviews WHERE day >= ? GROUP BY day").bind(d30),
      db.prepare(
        `SELECT day, COUNT(*) AS sessions, SUM(game_started) AS games, SUM(matches) AS matches,
                SUM(matches_done) AS matches_done, CAST(AVG(last_seen - started) AS INTEGER) AS avg_secs
         FROM sessions WHERE day >= ? GROUP BY day`
      ).bind(d30),
      db.prepare("SELECT COALESCE(referrer, '(direct)') AS k, COUNT(*) AS n FROM pageviews WHERE day >= ? GROUP BY k ORDER BY n DESC LIMIT 12").bind(d30),
      db.prepare("SELECT COALESCE(country, '??') AS k, COUNT(*) AS n FROM pageviews WHERE day >= ? GROUP BY k ORDER BY n DESC LIMIT 15").bind(d30),
      db.prepare("SELECT COALESCE(device, '?') AS k, COUNT(*) AS n FROM pageviews WHERE day >= ? GROUP BY k ORDER BY n DESC").bind(d30),
      db.prepare(
        `SELECT started, last_seen, country, device, referrer, game_started, matches, matches_done
         FROM sessions ORDER BY started DESC LIMIT 25`
      ),
      db.prepare("SELECT k, n FROM counters"),
    ])
  ).map((r) => r.results);

  const byDay = {};
  for (let i = 29; i >= 0; i--) {
    const d = daysAgo(i);
    byDay[d] = { day: d, visits: 0, uniques: 0, sessions: 0, games: 0, matches: 0, matches_done: 0, avg_secs: 0 };
  }
  for (const r of pvDaily) if (byDay[r.day]) Object.assign(byDay[r.day], { visits: r.visits, uniques: r.uniques });
  for (const r of sDaily) if (byDay[r.day]) Object.assign(byDay[r.day], { ...r, games: r.games || 0, matches: r.matches || 0, matches_done: r.matches_done || 0 });
  const daily = Object.values(byDay);
  const sum = (from, k) => daily.filter((d) => d.day >= from).reduce((a, d) => a + (d[k] || 0), 0);
  const range = (from) => ({
    visits: sum(from, "visits"),
    uniques: sum(from, "uniques"),
    sessions: sum(from, "sessions"),
    games: sum(from, "games"),
    matches: sum(from, "matches"),
  });
  const c = Object.fromEntries(counters.map((r) => [r.k, r.n]));
  return {
    generated: t,
    timezone: TZ,
    active_now: act[0].n,
    active_playing: actPlaying[0].n,
    today: range(today),
    last7: range(d7),
    last30: range(d30),
    all_time: { visits: c.pageviews || 0, matches: c.matches || 0 },
    daily,
    referrers: refs,
    countries,
    devices,
    recent,
  };
}

// Daily cron (just after midnight New York): keep 90 days of rows, delete every salt but
// today's, and drop old login-failure records.
export async function cleanup(env) {
  const t = now();
  await env.DB.batch([
    env.DB.prepare("DELETE FROM pageviews WHERE ts < ?").bind(t - 90 * 86400),
    env.DB.prepare("DELETE FROM sessions WHERE started < ?").bind(t - 90 * 86400),
    env.DB.prepare("DELETE FROM salts WHERE day < ?").bind(dayOf()),
    env.DB.prepare("DELETE FROM login_fail WHERE ts < ?").bind(t - 86400),
  ]);
}
