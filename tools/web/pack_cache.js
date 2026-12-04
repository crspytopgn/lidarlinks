// LidarLinks web loader: keeps the game's data between visits.
// Written into index.html by tools/web/pack_cache.py (docs/web-loading.md),
// with window.LIDARLINKS_PACK naming the pack's pieces by a hash of their
// bytes. Godot fetches 'index.pck' and 'index.wasm' as usual; this answers
// those two from the browser's Cache Storage where it can (a piece with
// the same name has the same bytes, so it never needs fetching again) and
// from the network otherwise, keeping what it fetched for the next visit.
// Anything going wrong falls back to the plain files.
(function () {
	'use strict';
	const M = window.LIDARLINKS_PACK;
	if (!M || typeof window.fetch !== 'function' || typeof ReadableStream === 'undefined') {
		return;
	}
	const CACHE = 'lidarlinks-files';
	const realFetch = window.fetch.bind(window);
	const here = new URL('.', location.href);
	const abs = (name) => new URL(name, here).href;
	const packUrl = abs(M.pack);
	const wasmUrl = abs('index.wasm');
	const wanted = new Set(M.pieces.map((p) => abs(p[0])).concat([abs(M.wasm)]));
	const stats = { cached: 0, fetched: 0, started: performance.now(), pack_ms: 0, fallback: false };
	window.LIDARLINKS_PACK_STATS = stats;
	let broken = false;
	let cachePromise = null;

	function openCache() {
		if (cachePromise === null) {
			cachePromise = (async () => {
				try {
					return 'caches' in window ? await caches.open(CACHE) : null;
				} catch (e) {
					return null; // Private browsing, or storage turned off.
				}
			})();
		}
		return cachePromise;
	}

	async function fromCache(cache, url, size) {
		if (cache === null) {
			return null;
		}
		try {
			const hit = await cache.match(url);
			if (!hit) {
				return null;
			}
			const buf = await hit.arrayBuffer();
			if (size >= 0 && buf.byteLength !== size) {
				cache.delete(url).catch(() => {});
				return null;
			}
			return buf;
		} catch (e) {
			return null;
		}
	}

	function keep(cache, url, body, type) {
		if (cache === null) {
			return;
		}
		try {
			cache.put(url, new Response(body, { headers: { 'Content-Type': type } })).catch(() => {});
		} catch (e) {
			// Out of room: the next visit fetches it again.
		}
	}

	// A piece from the cache, or its network response with the headers in
	// (the body still to come).
	async function open(cache, name, size) {
		const url = abs(name);
		const hit = await fromCache(cache, url, size);
		if (hit !== null) {
			return { name, size, buf: hit };
		}
		const r = await realFetch(url, { credentials: 'same-origin' });
		if (!r.ok) {
			throw new Error(`Failed loading '${name}' (${r.status})`);
		}
		return { name, size, resp: r };
	}

	// The piece's bytes. A body cut off on the way is fetched again: by now
	// the piece is known to exist.
	async function bytes(cache, entry) {
		if (entry.buf) {
			stats.cached += entry.buf.byteLength;
			return entry.buf;
		}
		let resp = entry.resp;
		for (let attempt = 0; ; attempt++) {
			try {
				const buf = await resp.arrayBuffer();
				if (buf.byteLength !== entry.size) {
					throw new Error(`'${entry.name}' is ${buf.byteLength} bytes, expected ${entry.size}`);
				}
				stats.fetched += buf.byteLength;
				keep(cache, abs(entry.name), buf, 'application/octet-stream');
				return buf;
			} catch (e) {
				if (attempt >= 3) {
					throw e;
				}
				await new Promise((done) => setTimeout(done, 1000));
				resp = await realFetch(abs(entry.name), { credentials: 'same-origin', cache: 'reload' });
			}
		}
	}

	function header() {
		const s = atob(M.header);
		const out = new Uint8Array(s.length);
		for (let i = 0; i < s.length; i++) {
			out[i] = s.charCodeAt(i);
		}
		return out;
	}

	// The whole pack as one stream: header, then the pieces in order, all
	// of them loading at once.
	async function pack() {
		const cache = await openCache();
		// Every piece is found (in the cache, or the server has it) before
		// Godot is handed the stream: its loader can't recover from a
		// stream that fails part way, but here a missing piece (a page
		// older than the site's last deploy) can still fall back to the
		// plain index.pck.
		const entries = await Promise.all(M.pieces.map((p) => open(cache, p[0], p[1])));
		let done = 0;
		const stream = new ReadableStream({
			start(ctrl) {
				ctrl.enqueue(header());
			},
			async pull(ctrl) {
				if (done >= entries.length) {
					stats.pack_ms = Math.round(performance.now() - stats.started);
					console.log(`LidarLinks pack: ${(stats.cached / 1e6).toFixed(1)} MB kept on this device, ${(stats.fetched / 1e6).toFixed(1)} MB downloaded, ${stats.pack_ms} ms`);
					ctrl.close();
					try {
						sessionStorage.removeItem('lidarlinks-reloaded');
					} catch (ignored) {
						// Fine.
					}
					setTimeout(tidy, 20000);
					return;
				}
				try {
					const buf = await bytes(cache, entries[done]);
					entries[done] = null;
					done++;
					ctrl.enqueue(new Uint8Array(buf));
				} catch (e) {
					// The network went away part way: a fresh start is the
					// only way back (once; Godot's loader would wait forever).
					console.warn('LidarLinks loader:', e);
					stats.fallback = true;
					try {
						if (!sessionStorage.getItem('lidarlinks-reloaded')) {
							sessionStorage.setItem('lidarlinks-reloaded', '1');
							location.reload();
						}
					} catch (ignored) {
						// No session storage: nothing more to try.
					}
					ctrl.error(e);
				}
			},
		});
		return new Response(stream, {
			headers: { 'Content-Type': 'application/octet-stream', 'Content-Length': String(M.size) },
		});
	}

	async function wasm() {
		const cache = await openCache();
		const url = abs(M.wasm);
		if (cache !== null) {
			try {
				const hit = await cache.match(url);
				if (hit) {
					stats.cached += Number(hit.headers.get('X-Size') || 0);
					return hit;
				}
			} catch (e) {
				// Fetch it instead.
			}
		}
		const r = await realFetch(url, { credentials: 'same-origin' });
		if (!r.ok) {
			throw new Error(`Failed loading the engine (${r.status})`);
		}
		if (cache !== null) {
			// Kept from a copy of the stream, so the engine still compiles
			// while it downloads.
			const copy = r.clone();
			copy.arrayBuffer().then((buf) => {
				stats.fetched += buf.byteLength;
				return cache.put(url, new Response(buf, {
					headers: { 'Content-Type': 'application/wasm', 'X-Size': String(buf.byteLength) },
				}));
			}).catch(() => {});
		}
		return r;
	}

	// Drops pieces no build uses any more (an older pack's), once the game
	// has what it needs.
	async function tidy() {
		const cache = await openCache();
		if (cache === null) {
			return;
		}
		try {
			for (const req of await cache.keys()) {
				if (!wanted.has(req.url)) {
					await cache.delete(req);
				}
			}
		} catch (e) {
			// Next visit.
		}
	}

	window.fetch = function (input, init) {
		let url = '';
		try {
			url = new URL(typeof input === 'string' ? input : input.url, location.href).href;
		} catch (e) {
			return realFetch(input, init);
		}
		if (!broken && (url === packUrl || url === wasmUrl)) {
			const job = url === packUrl ? pack() : wasm();
			return job.catch((e) => {
				console.warn('LidarLinks loader: using the plain file:', e);
				broken = true;
				stats.fallback = true;
				return realFetch(input, init);
			});
		}
		return realFetch(input, init);
	};
}());
