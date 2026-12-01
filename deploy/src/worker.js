// Serves index.wasm from R2 (too large for Workers Static Assets); everything else
// falls through to the static assets binding (which Cloudflare serves before this Worker runs).
const R2_FILES = { "/index.wasm": "application/wasm" };

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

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
};
