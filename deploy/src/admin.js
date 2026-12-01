// /admin: login form -> HTTP-only signed session cookie -> analytics dashboard.
// Secrets (set with `wrangler secret put`, never in the repo):
//   ADMIN_PASSWORD_HASH  pbkdf2-sha256$<iterations>$<salt b64>$<hash b64>
//                        Fallback hash if D1 admin_config.password_hash is unset.
//   SESSION_SECRET       random string used to HMAC-sign session cookies
//   ADMIN_SETUP_TOKEN    single-use token for GET/POST /admin/setup?token=...
import { now, sha256, stats } from "./analytics.js";

const COOKIE = "ssb_admin";
const SESSION_SECS = 12 * 3600;
const MAX_FAILS = 10; // per IP per 15 minutes (plus the LOGIN_LIMIT binding: 5/min)
const enc = new TextEncoder();

const b64 = (buf) => btoa(String.fromCharCode(...new Uint8Array(buf)));
const unb64 = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
const b64url = (buf) => b64(buf).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");

function safeEqual(a, b) {
  const x = enc.encode(a);
  const y = enc.encode(b);
  if (x.byteLength !== y.byteLength) return false;
  return crypto.subtle.timingSafeEqual(x, y);
}

const PBKDF2_ITERS = 100000;

async function verifyPbkdf2(password, stored) {
  const [alg, iter, salt, hash] = String(stored || "").split("$");
  if (alg !== "pbkdf2-sha256" || !hash) return false;
  const key = await crypto.subtle.importKey("raw", enc.encode(password), "PBKDF2", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits(
    { name: "PBKDF2", hash: "SHA-256", salt: unb64(salt), iterations: Number(iter) },
    key,
    256
  );
  return safeEqual(b64(bits), hash);
}

async function hashPassword(password) {
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const key = await crypto.subtle.importKey("raw", enc.encode(password), "PBKDF2", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits(
    { name: "PBKDF2", hash: "SHA-256", salt, iterations: PBKDF2_ITERS },
    key,
    256
  );
  return `pbkdf2-sha256$${PBKDF2_ITERS}$${b64(salt)}$${b64(bits)}`;
}

async function checkPassword(env, password) {
  const row = await env.DB.prepare("SELECT v FROM admin_config WHERE k = ?").bind("password_hash").first();
  if (row && row.v) return verifyPbkdf2(password, row.v);
  return verifyPbkdf2(password, env.ADMIN_PASSWORD_HASH);
}

async function setupUsed(env) {
  const row = await env.DB.prepare("SELECT v FROM admin_config WHERE k = ?").bind("setup_used").first();
  return !!(row && row.v === "1");
}

function tokenOk(env, token) {
  const expected = String(env.ADMIN_SETUP_TOKEN || "");
  const got = String(token || "").trim();
  return !!(expected && got && safeEqual(got, expected));
}

async function hmac(env, msg) {
  const key = await crypto.subtle.importKey("raw", enc.encode(env.SESSION_SECRET), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return b64url(await crypto.subtle.sign("HMAC", key, enc.encode(msg)));
}

async function makeSession(env) {
  const exp = now() + SESSION_SECS;
  const nonce = b64url(crypto.getRandomValues(new Uint8Array(12)));
  const payload = `${exp}.${nonce}`;
  return `${payload}.${await hmac(env, payload)}`;
}

async function isAuthed(env, request) {
  if (!env.SESSION_SECRET) return false;
  const m = (request.headers.get("Cookie") || "").match(/(?:^|;\s*)ssb_admin=([^;]+)/);
  if (!m) return false;
  const [exp, nonce, sig] = m[1].split(".");
  if (!exp || !nonce || !sig || Number(exp) < now()) return false;
  return safeEqual(sig, await hmac(env, `${exp}.${nonce}`));
}

const SEC_HEADERS = {
  "X-Robots-Tag": "noindex, nofollow, noarchive",
  "Cache-Control": "no-store",
  "X-Frame-Options": "DENY",
  "Referrer-Policy": "no-referrer",
  "X-Content-Type-Options": "nosniff",
};

const html = (body, status = 200, extra = {}) =>
  new Response(body, { status, headers: { "Content-Type": "text/html; charset=utf-8", ...SEC_HEADERS, ...extra } });

const json = (obj, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json", ...SEC_HEADERS } });

export async function handleAdmin(env, request) {
  const url = new URL(request.url);
  const path = url.pathname.replace(/\/+$/, "") || "/admin";

  if (path === "/admin/setup") return setup(env, request, url);
  if (path === "/admin/login" && request.method === "POST") return login(env, request);
  if (path === "/admin/logout" && request.method === "POST") {
    return new Response(null, {
      status: 303,
      headers: { Location: "/admin", "Set-Cookie": `${COOKIE}=; Path=/admin; HttpOnly; Secure; SameSite=Strict; Max-Age=0`, ...SEC_HEADERS },
    });
  }

  const authed = await isAuthed(env, request);
  if (path === "/admin/api/stats") {
    if (!authed) return json({ error: "unauthorized" }, 401);
    return json(await stats(env));
  }
  if (path === "/admin") return authed ? html(DASHBOARD) : html(loginPage());
  return html("Not found", 404);
}

async function login(env, request) {
  const ip = request.headers.get("CF-Connecting-IP") || "?";
  if (env.LOGIN_LIMIT) {
    const { success } = await env.LOGIN_LIMIT.limit({ key: ip });
    if (!success) return html(loginPage("Too many attempts. Wait a minute and try again."), 429, { "Retry-After": "60" });
  }
  const ipkey = (await sha256(`login|${ip}`)).slice(0, 24);
  const t = now();
  const fails = await env.DB.prepare("SELECT COUNT(*) AS n FROM login_fail WHERE ipkey = ? AND ts > ?").bind(ipkey, t - 900).first();
  if (fails.n >= MAX_FAILS) return html(loginPage("Too many failed attempts. Try again in 15 minutes."), 429, { "Retry-After": "900" });

  const form = await request.formData().catch(() => null);
  const user = String((form && form.get("username")) || "");
  const pass = String((form && form.get("password")) || "");
  const okUser = safeEqual(user, "admin");
  const okPass = pass.length > 0 && pass.length < 256 && (await checkPassword(env, pass));
  if (!(okUser && okPass) || !env.SESSION_SECRET) {
    await env.DB.prepare("INSERT INTO login_fail(ipkey, ts) VALUES (?, ?)").bind(ipkey, t).run();
    return html(loginPage("Wrong username or password."), 401);
  }
  return new Response(null, {
    status: 303,
    headers: {
      Location: "/admin",
      "Set-Cookie": `${COOKIE}=${await makeSession(env)}; Path=/admin; HttpOnly; Secure; SameSite=Strict; Max-Age=${SESSION_SECS}`,
      ...SEC_HEADERS,
    },
  });
}

async function setupLimit(env, request, recordFail) {
  const ip = request.headers.get("CF-Connecting-IP") || "?";
  if (env.LOGIN_LIMIT) {
    const { success } = await env.LOGIN_LIMIT.limit({ key: `setup:${ip}` });
    if (!success) return { blocked: true, retry: 60 };
  }
  const ipkey = (await sha256(`setup|${ip}`)).slice(0, 24);
  const t = now();
  const fails = await env.DB.prepare("SELECT COUNT(*) AS n FROM login_fail WHERE ipkey = ? AND ts > ?").bind(ipkey, t - 900).first();
  if (fails.n >= MAX_FAILS) return { blocked: true, retry: 900 };
  if (recordFail) await env.DB.prepare("INSERT INTO login_fail(ipkey, ts) VALUES (?, ?)").bind(ipkey, t).run();
  return { blocked: false, ipkey };
}

async function setup(env, request, url) {
  if (request.method !== "GET" && request.method !== "POST") {
    return html("Method Not Allowed", 405, { Allow: "GET, POST" });
  }
  const limited = await setupLimit(env, request, false);
  if (limited.blocked) {
    return html(setupPage("", "Too many attempts. Wait and try again."), 429, { "Retry-After": String(limited.retry) });
  }

  const token = url.searchParams.get("token") || "";
  if (!tokenOk(env, token) || (await setupUsed(env))) {
    await setupLimit(env, request, true);
    return html("Forbidden", 403);
  }

  if (request.method === "GET") return html(setupPage(token));

  const form = await request.formData().catch(() => null);
  const pass = String((form && form.get("password")) || "");
  const confirm = String((form && form.get("confirm")) || "");
  if (pass.length < 20 || pass.length >= 256) return html(setupPage(token, "Password must be at least 20 characters."), 400);
  if (pass !== confirm) return html(setupPage(token, "Passwords do not match."), 400);

  // Recheck just before consuming the token, in case it was used mid-request.
  if (await setupUsed(env) || !tokenOk(env, token)) return html("Forbidden", 403);

  const hash = await hashPassword(pass);
  try {
    // INSERT setup_used first; a second request hits the primary key and the batch rolls back.
    await env.DB.batch([
      env.DB.prepare("INSERT INTO admin_config(k, v) VALUES ('setup_used', '1')"),
      env.DB.prepare("INSERT INTO admin_config(k, v) VALUES ('password_hash', ?)").bind(hash),
    ]);
  } catch {
    return html("Forbidden", 403);
  }
  return html(setupDonePage());
}

function setupPage(token, msg = "") {
  const esc = (s) => s.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
  const action = `/admin/setup?token=${encodeURIComponent(token)}`;
  return `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow,noarchive"><title>Set admin password · Super Smash Bots</title><style>${STYLE}
.wrap{min-height:100vh;display:grid;place-items:center;padding:20px}form{width:min(360px,100%);display:grid;gap:12px}label{display:grid;gap:6px;color:var(--dim);font-size:12px}.err{color:var(--accent2);min-height:1.2em}</style></head>
<body><div class="wrap"><form class="card" method="post" action="${esc(action)}" autocomplete="on">
<h1>SUPER SMASH <b>BOTS</b></h1><div style="color:var(--dim)">Set a new admin password. This link works once.</div>
<label>Username<input name="username" value="admin" autocomplete="username" required></label>
<label>New password<input name="password" type="password" autocomplete="new-password" required minlength="20"></label>
<label>Confirm password<input name="confirm" type="password" autocomplete="new-password" required minlength="20"></label>
<div class="err">${esc(msg)}</div><button type="submit">Save password</button></form></div></body></html>`;
}

function setupDonePage() {
  return `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow,noarchive"><title>Admin password set · Super Smash Bots</title><style>${STYLE}
.wrap{min-height:100vh;display:grid;place-items:center;padding:20px}.card{width:min(360px,100%);display:grid;gap:12px}a{color:var(--accent)}</style></head>
<body><div class="wrap"><div class="card"><h1>SUPER SMASH <b>BOTS</b></h1>
<div>Admin password saved. This setup link will not work again.</div>
<div><a href="/admin">Sign in</a></div></div></div></body></html>`;
}

const STYLE = `
:root{--bg:#0d0f1a;--card:#161a2b;--line:#262b45;--text:#e9ebf5;--dim:#8d93b3;--accent:#ffcc33;--accent2:#ff4f6d;--good:#38e08c}
*{box-sizing:border-box}html{background:var(--bg)}body{margin:0;min-height:100vh;background:radial-gradient(1200px 600px at 10% -10%,#25204a 0,transparent 60%),var(--bg);background-attachment:fixed;color:var(--text);font:14px/1.45 system-ui,-apple-system,Segoe UI,Roboto,sans-serif}
h1{font:800 22px/1 system-ui;letter-spacing:.5px;margin:0}h1 b{color:var(--accent)}h2{font-size:12px;text-transform:uppercase;letter-spacing:1.5px;color:var(--dim);margin:0 0 10px}
.card{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:16px}
input,button{font:inherit;border-radius:10px;border:1px solid var(--line);background:#0f1222;color:var(--text);padding:10px 12px}
button{background:var(--accent);color:#1a1300;font-weight:700;border:0;cursor:pointer}button.ghost{background:transparent;color:var(--dim);border:1px solid var(--line)}
`;

function loginPage(msg = "") {
  const esc = (s) => s.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
  return `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow"><title>Admin · Super Smash Bots</title><style>${STYLE}
.wrap{min-height:100vh;display:grid;place-items:center;padding:20px}form{width:min(360px,100%);display:grid;gap:12px}.err{color:var(--accent2);min-height:1.2em}</style></head>
<body><div class="wrap"><form class="card" method="post" action="/admin/login" autocomplete="on">
<h1>SUPER SMASH <b>BOTS</b></h1><div style="color:var(--dim)">Admin sign in</div>
<input name="username" placeholder="Username" autocomplete="username" required>
<input name="password" type="password" placeholder="Password" autocomplete="current-password" required>
<div class="err">${esc(msg)}</div><button type="submit">Sign in</button></form></div></body></html>`;
}

const DASHBOARD = `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow"><title>Admin · Super Smash Bots</title><style>${STYLE}
main{max-width:1200px;margin:0 auto;padding:22px}header{display:flex;align-items:center;gap:14px;margin-bottom:18px}header .sp{flex:1}
.dim{color:var(--dim)}.grid{display:grid;gap:14px}.kpis{grid-template-columns:repeat(auto-fit,minmax(170px,1fr))}
.kpi .v{font:800 34px/1.1 system-ui;margin-top:2px}.kpi .s{color:var(--dim);font-size:12px}
.live .v{color:var(--good)}.dot{display:inline-block;width:9px;height:9px;border-radius:50%;background:var(--good);box-shadow:0 0 0 0 #38e08c88;animation:p 1.8s infinite;margin-right:6px}
@keyframes p{70%{box-shadow:0 0 0 9px #38e08c00}100%{box-shadow:0 0 0 0 #38e08c00}}
.cols{grid-template-columns:repeat(auto-fit,minmax(280px,1fr))}
table{width:100%;border-collapse:collapse}td,th{padding:7px 6px;border-bottom:1px solid var(--line);text-align:left;white-space:nowrap}th{color:var(--dim);font-weight:600;font-size:12px}
td.n{text-align:right;font-variant-numeric:tabular-nums}.bar{height:6px;border-radius:3px;background:linear-gradient(90deg,var(--accent),var(--accent2));margin-top:4px}
.chart svg{width:100%;height:220px;display:block}.legend span{margin-right:14px;font-size:12px;color:var(--dim)}.legend i{display:inline-block;width:10px;height:10px;border-radius:2px;margin-right:5px;vertical-align:-1px}
.scroll{overflow-x:auto}
</style></head><body><main>
<header><h1>SUPER SMASH <b>BOTS</b> · admin</h1><span class="sp"></span><span class="dim" id="upd">loading…</span>
<form method="post" action="/admin/logout"><button class="ghost">Sign out</button></form></header>
<section class="grid kpis" id="kpis"></section>
<section class="card chart" style="margin-top:14px"><h2>Last 30 days</h2><div class="legend"><span><i style="background:#ffcc33"></i>Visits</span><span><i style="background:#ff4f6d"></i>Unique visitors</span><span><i style="background:#38e08c"></i>Matches</span></div><div id="chart"></div></section>
<section class="grid cols" style="margin-top:14px">
<div class="card"><h2>Top referrers · 30d</h2><div id="refs"></div></div>
<div class="card"><h2>Countries · 30d</h2><div id="countries"></div></div>
<div class="card"><h2>Devices · 30d</h2><div id="devices"></div></div>
</section>
<section class="card" style="margin-top:14px"><h2>Recent sessions</h2><div class="scroll" id="recent"></div></section>
<p class="dim" style="font-size:12px;margin-top:14px">Visits = page loads by real browsers (bots filtered). Unique visitors use a daily-rotating salted hash of IP+UA (no IPs stored), so multi-day "uniques" are daily uniques summed. Active = a heartbeat in the last 2 minutes. Days are America/New_York. Auto-refreshes every 30s.</p>
</main><script>
const $=s=>document.getElementById(s),fmt=n=>(n||0).toLocaleString();
const esc=s=>String(s??'').replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const flag=cc=>cc&&/^[A-Z]{2}$/.test(cc)?String.fromCodePoint(...[...cc].map(c=>127397+c.charCodeAt(0))):'🏳️';
const dur=s=>s<60?s+'s':s<3600?Math.floor(s/60)+'m '+(s%60)+'s':Math.floor(s/3600)+'h '+Math.floor(s%3600/60)+'m';
const ago=t=>{const s=Math.floor(Date.now()/1000)-t;return s<60?s+'s ago':s<3600?Math.floor(s/60)+'m ago':s<86400?Math.floor(s/3600)+'h ago':Math.floor(s/86400)+'d ago'};
function kpi(label,v,sub,cls=''){return '<div class="card kpi '+cls+'"><h2>'+label+'</h2><div class="v">'+v+'</div><div class="s">'+sub+'</div></div>'}
function list(rows,label=x=>esc(x)){if(!rows.length)return '<div class="dim">No data yet</div>';const max=Math.max(...rows.map(r=>r.n));return '<table>'+rows.map(r=>'<tr><td>'+label(r.k)+'<div class="bar" style="width:'+(r.n/max*100).toFixed(1)+'%"></div></td><td class="n">'+fmt(r.n)+'</td></tr>').join('')+'</table>'}
function chart(d){const W=1000,H=220,P=28,n=d.length,bw=(W-P*2)/n,max=Math.max(1,...d.map(x=>Math.max(x.visits,x.matches)));
let g='';for(let i=0;i<=4;i++){const y=H-P-(H-P*2)*i/4;g+='<line x1="'+P+'" x2="'+(W-P)+'" y1="'+y+'" y2="'+y+'" stroke="#262b45"/><text x="4" y="'+(y+4)+'" fill="#8d93b3" font-size="11">'+Math.round(max*i/4)+'</text>'}
d.forEach((x,i)=>{const X=P+i*bw,h=v=>(H-P*2)*v/max;
g+='<rect x="'+(X+bw*.12)+'" y="'+(H-P-h(x.visits))+'" width="'+(bw*.38)+'" height="'+h(x.visits)+'" rx="2" fill="#ffcc33"><title>'+x.day+': '+x.visits+' visits</title></rect>';
g+='<rect x="'+(X+bw*.5)+'" y="'+(H-P-h(x.uniques))+'" width="'+(bw*.38)+'" height="'+h(x.uniques)+'" rx="2" fill="#ff4f6d"><title>'+x.day+': '+x.uniques+' uniques</title></rect>';
if(i%5==4||i==n-1)g+='<text x="'+(X+bw/2)+'" y="'+(H-8)+'" fill="#8d93b3" font-size="11" text-anchor="middle">'+x.day.slice(5)+'</text>'});
const pts=d.map((x,i)=>(P+i*bw+bw/2)+','+(H-P-(H-P*2)*x.matches/max)).join(' ');g+='<polyline points="'+pts+'" fill="none" stroke="#38e08c" stroke-width="2.5"/>';
return '<svg viewBox="0 0 '+W+' '+H+'" preserveAspectRatio="none">'+g+'</svg>'}
async function load(){try{const r=await fetch('/admin/api/stats',{cache:'no-store'});if(r.status===401){location.reload();return}const s=await r.json();
$('kpis').innerHTML=kpi('<span class="dot"></span>Active now',fmt(s.active_now),fmt(s.active_playing)+' in game · last 2 min','live')+
kpi('Today',fmt(s.today.visits),fmt(s.today.uniques)+' unique · '+fmt(s.today.matches)+' matches')+
kpi('Last 7 days',fmt(s.last7.visits),fmt(s.last7.uniques)+' unique · '+fmt(s.last7.sessions)+' sessions')+
kpi('Last 30 days',fmt(s.last30.visits),fmt(s.last30.uniques)+' unique · '+fmt(s.last30.games)+' games loaded')+
kpi('All time',fmt(s.all_time.visits),fmt(s.all_time.matches)+' matches played');
$('chart').innerHTML=chart(s.daily);
$('refs').innerHTML=list(s.referrers);$('countries').innerHTML=list(s.countries,k=>flag(k)+' '+esc(k));$('devices').innerHTML=list(s.devices);
$('recent').innerHTML=s.recent.length?'<table><tr><th>Started</th><th>Duration</th><th>Status</th><th>Country</th><th>Device</th><th>Referrer</th><th>Game</th><th>Matches</th></tr>'+s.recent.map(x=>{const live=Date.now()/1000-x.last_seen<120;return '<tr><td>'+ago(x.started)+'</td><td>'+dur(x.last_seen-x.started)+'</td><td>'+(live?'<span class="dot"></span>live':'<span class="dim">left</span>')+'</td><td>'+flag(x.country)+' '+esc(x.country||'??')+'</td><td>'+esc(x.device)+'</td><td>'+esc(x.referrer||'(direct)')+'</td><td>'+(x.game_started?'loaded':'<span class="dim">—</span>')+'</td><td class="n">'+x.matches+(x.matches_done?' ('+x.matches_done+' done)':'')+'</td></tr>'}).join('')+'</table>':'<div class="dim">No sessions yet</div>';
$('upd').textContent='Updated '+new Date().toLocaleTimeString();}catch(e){$('upd').textContent='Refresh failed, retrying…'}}
load();setInterval(load,30000);
</script></body></html>`;
