# hls.js

[hls.js](https://github.com/video-dev/hls.js) 1.6.15, `dist/hls.light.min.js`
from the npm package, unchanged. Apache-2.0 (`LICENSE`).

The web admin's player (docker-web-player D4) loads it from the setup server,
so watching needs no internet. Safari plays the server's HLS itself and never
loads it.

SHA-256 of `hls.light.min.js`:
`9467b9a3278bce740773e59423409a02fbcbb8dc668371f17198b18c2a1ab336`

To update: take `dist/hls.light.min.js` and `LICENSE` from the new npm
release, replace both here and `assets/licenses/hls_js.txt`, and update the
version and checksum above.
