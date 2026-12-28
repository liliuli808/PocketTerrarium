// Cloudflare Worker — streams Android APK and Windows/macOS Desktop Pet packages over Cloudflare's edge
const RELEASE_BASE =
  "https://github.com/liliuli808/PocketTerrarium/releases/download/v1.0.6";

const DOWNLOAD_ROUTES = [
  {
    paths: [
      "/download/PocketTerrarium.apk",
      "/download/PocketTerrarium-v1.0.1.apk",
      "/download/PocketTerrarium-v1.0.2.apk",
      "/download/PocketTerrarium-v1.0.3.apk",
      "/download/PocketTerrarium-v1.0.4.apk",
      "/download/PocketTerrarium-v1.0.5.apk",
      "/download/PocketTerrarium-v1.0.6.apk",
      "/PocketTerrarium.apk",
    ],
    upstream: `${RELEASE_BASE}/PocketTerrarium.apk`,
    filename: "PocketTerrarium-v1.0.6.apk",
    contentType: "application/vnd.android.package-archive",
  },
  {
    paths: [
      "/download/PocketTerrarium-Windows-x64.zip",
      "/download/PocketTerrarium-v1.0.5-Windows-x64.zip",
      "/download/PocketTerrarium-v1.0.6-Windows-x64.zip",
    ],
    upstream: `${RELEASE_BASE}/PocketTerrarium-Windows-x64.zip`,
    filename: "PocketTerrarium-v1.0.6-Windows-x64.zip",
    contentType: "application/zip",
  },
  {
    paths: [
      "/download/PocketTerrarium-macOS-Universal.zip",
      "/download/PocketTerrarium-v1.0.5-macOS-Universal.zip",
      "/download/PocketTerrarium-v1.0.6-macOS-Universal.zip",
    ],
    upstream: `${RELEASE_BASE}/PocketTerrarium-macOS-Universal.zip`,
    filename: "PocketTerrarium-v1.0.6-macOS-Universal.zip",
    contentType: "application/zip",
  },
  {
    paths: [
      "/download/PocketTerrarium-macOS-Universal.dmg",
      "/download/PocketTerrarium-v1.0.5-macOS-Universal.dmg",
      "/download/PocketTerrarium-v1.0.6-macOS-Universal.dmg",
    ],
    upstream: `${RELEASE_BASE}/PocketTerrarium-macOS-Universal.dmg`,
    filename: "PocketTerrarium-v1.0.6-macOS-Universal.dmg",
    contentType: "application/x-apple-diskimage",
  },
];

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const route = DOWNLOAD_ROUTES.find((r) => r.paths.includes(url.pathname));

    if (route) {
      if (request.method !== "GET" && request.method !== "HEAD") {
        return new Response("Method Not Allowed", { status: 405 });
      }

      const upstreamHeaders = new Headers({
        "User-Agent": "PocketTerrarium-Cloudflare-Worker/1.1",
      });
      const range = request.headers.get("Range");
      if (range) {
        upstreamHeaders.set("Range", range);
      }

      const upstream = await fetch(route.upstream, {
        method: request.method,
        headers: upstreamHeaders,
        redirect: "follow",
      });

      if (!upstream.ok && upstream.status !== 206) {
        return Response.redirect(route.upstream, 302);
      }

      const headers = new Headers();
      headers.set("Content-Type", route.contentType);
      headers.set(
        "Content-Disposition",
        `attachment; filename="${route.filename}"`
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
