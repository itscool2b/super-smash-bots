// Serves index.wasm from R2 (too large for Workers Static Assets); everything else
// falls through to the static assets binding (which Cloudflare serves before this Worker runs).
// The Worker also runs first (assets.run_worker_first) for the game page, /api/* and /admin*:
//  - "/" and "/index.html": counts the visit and injects the analytics heartbeat script.
//  - /api/t: heartbeat + game events.   - /admin: password-protected analytics dashboard.
import { HEARTBEAT_JS, recordPageview, handleTrack, cleanup } from "./analytics.js";
import { handleAdmin } from "./admin.js";

const R2_FILES = { "/index.wasm": "application/wasm" };

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);

    if (url.pathname === "/admin" || url.pathname.startsWith("/admin/")) return handleAdmin(env, request);
    if (url.pathname === "/api/t") return handleTrack(env, request, ctx);
    if (url.pathname.startsWith("/api/")) return new Response("Not Found", { status: 404 });
    if (url.pathname === "/" || url.pathname === "/index.html") return gamePage(request, env, ctx);

    const type = R2_FILES[url.pathname];
    if (type) {
      if (request.method !== "GET" && request.method !== "HEAD") {
        return new Response("Method Not Allowed", { status: 405, headers: { Allow: "GET, HEAD" } });
      }
      const key = url.pathname.slice(1);
      const object = await env.WASM_BUCKET.get(key, {
        onlyIf: request.headers,
        range: request.headers,
      });
      if (object === null) return new Response("Not Found", { status: 404 });

      const headers = new Headers();
      object.writeHttpMetadata(headers);
      headers.set("Content-Type", type);
      headers.set("ETag", object.httpEtag);
      headers.set("Cache-Control", "public, max-age=3600");
      headers.set("Accept-Ranges", "bytes");

      if (!("body" in object)) {
        // Precondition (If-None-Match etc.) matched: nothing changed.
        return new Response(null, { status: 304, headers });
      }
      if (object.range && request.headers.has("range")) {
        const { offset, length } = object.range;
        headers.set("Content-Range", `bytes ${offset}-${offset + length - 1}/${object.size}`);
        return new Response(request.method === "HEAD" ? null : object.body, { status: 206, headers });
      }
      headers.set("Content-Length", String(object.size));
      return new Response(request.method === "HEAD" ? null : object.body, { headers });
    }

    return env.ASSETS.fetch(request);
  },

  async scheduled(_event, env, ctx) {
    ctx.waitUntil(cleanup(env));
  },
};

async function gamePage(request, env, ctx) {
  // Always fetch the full page (no 304s) so every load gets the current injected script.
  const h = new Headers(request.headers);
  h.delete("If-None-Match");
  h.delete("If-Modified-Since");
  const res = await env.ASSETS.fetch(new Request(request, { headers: h }));
  const type = res.headers.get("Content-Type") || "";
  if (request.method === "GET" && res.status === 200 && env.DB) {
    ctx.waitUntil(recordPageview(env, request, new URL(request.url).pathname).catch((e) => console.error("pageview", e)));
  }
  if (res.status !== 200 || !type.includes("text/html")) return res;
  const out = new HTMLRewriter()
    .on("body", { element: (el) => el.append(HEARTBEAT_JS, { html: true }) })
    .transform(res);
  const headers = new Headers(out.headers);
  headers.delete("ETag"); // body differs from the stored asset
  headers.set("Cache-Control", "no-cache");
  return new Response(out.body, { status: out.status, headers });
}
