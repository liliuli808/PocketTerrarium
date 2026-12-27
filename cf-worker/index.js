// Cloudflare Worker — streams the Android APK over Cloudflare's edge and serves static site assets
const APK_UPSTREAM =
  "https://github.com/liliuli808/PocketTerrarium/releases/download/v1.0.4/PocketTerrarium.apk";
const APK_FILENAME = "PocketTerrarium-v1.0.4.apk";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (
      url.pathname === "/download/PocketTerrarium.apk" ||
      url.pathname === "/download/PocketTerrarium-v1.0.1.apk" ||
      url.pathname === "/download/PocketTerrarium-v1.0.2.apk" ||
      url.pathname === "/download/PocketTerrarium-v1.0.3.apk" ||
      url.pathname === "/download/PocketTerrarium-v1.0.4.apk" ||
      url.pathname === "/PocketTerrarium.apk"
    ) {
      if (request.method !== "GET" && request.method !== "HEAD") {
        return new Response("Method Not Allowed", { status: 405 });
      }

      const upstreamHeaders = new Headers({
        "User-Agent": "PocketTerrarium-Cloudflare-Worker/1.0",
      });
      const range = request.headers.get("Range");
      if (range) {
        upstreamHeaders.set("Range", range);
      }

      const upstream = await fetch(APK_UPSTREAM, {
        method: request.method,
        headers: upstreamHeaders,
        redirect: "follow",
      });

      if (!upstream.ok && upstream.status !== 206) {
        return Response.redirect(APK_UPSTREAM, 302);
      }

      const headers = new Headers();
      headers.set("Content-Type", "application/vnd.android.package-archive");
      headers.set(
        "Content-Disposition",
        `attachment; filename="${APK_FILENAME}"`
      );
      headers.set("Cache-Control", "public, max-age=86400");
      headers.set("Accept-Ranges", "bytes");
      headers.set("X-Content-Type-Options", "nosniff");

      for (const key of [
        "content-length",
        "content-range",
        "etag",
        "last-modified",
      ]) {
        const value = upstream.headers.get(key);
        if (value) headers.set(key, value);
      }

      return new Response(request.method === "HEAD" ? null : upstream.body, {
        status: upstream.status,
        headers,
      });
    }

    return env.ASSETS.fetch(request);
  },
};
