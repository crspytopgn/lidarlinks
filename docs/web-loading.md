# Web loading: keeping the game between visits

The web build is two big downloads: the engine (`index.wasm`, 39.5 MB, about
10 MB gzipped) and the game's data (`index.pck`, about 57 MB of textures,
models, sounds and scripts that barely compress). GitHub Pages serves both
with `max-age=600` and an ETag made from the file's time, and every merge to
`main` redeploys every file. So after any deploy (several a day) the
browser fetched the full 66 MB again, however little had changed.

## Pieces named by their bytes

`tools/web/pack_cache.py` runs on the Web export in CI (after the size
report). It rewrites the pack as the same files in a fixed order, cut into
pieces under `pck/`, each named by a hash of its bytes:

- a file of 256 KiB or more is a piece of its own;
- smaller files share pieces by folder and kind (`scripts/ui` .gdc, `.godot/imported` .ctex...),
  up to 1 MiB each (imported models get new bytes from every fresh import, so they are kept apart from textures);
- the pack's directory is a piece of its own, and its 112-byte header is
  written into `index.html`.

A piece whose files did not change keeps its name from one deploy to the
next. `tools/web/pack_cache.js`, written into `index.html` with the list of
pieces (`window.LIDARLINKS_PACK`), wraps the page's `fetch`: when Godot asks
for `index.pck` it answers with one stream joined from the pieces, taking
each from the browser's Cache Storage when it has it and from the network
otherwise (all at once over HTTP/2), and keeps what it fetched. The engine
is kept the same way under `index.wasm?v=<hash>`. Pieces no build uses any
more are dropped 20 s after the pack is in.

Godot never sees the pieces; the joined pack holds the same files, paths
and md5s (`pack_cache.py --check` proves it on every export). The plain
`index.pck` stays in the export as the fallback: if a piece is missing
(a page older than the site's last deploy) or Cache Storage is off, the
loader uses it. Godot's own loader can't recover from a stream that fails
part way, so every piece is found before the stream is handed over; a body
cut off later is fetched again, then the page reloads once.

The console says what a load took, e.g.
`LidarLinks pack: 56.8 MB kept on this device, 0.0 MB downloaded, 454 ms`;
`window.LIDARLINKS_PACK_STATS` holds the same numbers.

Tests: `node tools/web/test_pack_cache.mjs` (CI build job).

## Crowd people kept

The crowd cards' people (`CrowdImpostors`) used to be baked behind the
loading card of every first round: sixteen people made and drawn for a few
dozen frames, seconds in a browser, with the card waiting up to 15 s. The
atlas is now kept in `user://cache/crowd_people_<stamp>.png` (per renderer,
model and bake version; `BAKE_VERSION` bumps it), and the bake starts while
the ground is being shaped instead of after.
