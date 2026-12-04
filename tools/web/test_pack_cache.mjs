// Checks tools/web/pack_cache.js (the web loader that keeps the game's data
// between visits) against a fake page, server and Cache Storage.
//   node tools/web/test_pack_cache.mjs
import { readFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import vm from "node:vm";
import assert from "node:assert/strict";

const here = dirname(fileURLToPath(import.meta.url));
const source = readFileSync(join(here, "pack_cache.js"), "utf8");
const BASE = "https://example.test/game/";

const enc = (s) => new TextEncoder().encode(s);
const PIECES = { "pck/aaa.bin": enc("first piece|"), "pck/bbb.bin": enc("second|"), "pck/dir.bin": enc("directory") };
const HEADER = enc("HEAD|");
const PLAIN = enc("the plain index.pck");
const WASM = enc("\0asm engine");

function manifest() {
  const pieces = Object.entries(PIECES).map(([n, b]) => [n, b.length]);
  return {
    pack: "index.pck",
    header: Buffer.from(HEADER).toString("base64"),
    pieces,
    size: HEADER.length + pieces.reduce((t, p) => t + p[1], 0),
    wasm: "index.wasm?v=1234",
  };
}

// One browser profile: its Cache Storage outlives a page.
function profile() {
  const store = new Map();
  return {
    caches: {
      async open() {
        return {
          async match(url) {
            const b = store.get(url);
            return b ? new Response(b.body.slice(0), { headers: b.headers }) : undefined;
          },
          async put(url, resp) {
            store.set(url, { body: new Uint8Array(await resp.arrayBuffer()), headers: resp.headers });
          },
          async delete(url) {
            return store.delete(typeof url === "string" ? url : url.url);
          },
          async keys() {
            return [...store.keys()].map((url) => ({ url }));
          },
        };
      },
    },
    store,
  };
}

// A page load: runs the loader, returns the page's fetch and what the
// server was asked for.
function page(prof, { missing = [], noCaches = false } = {}) {
  const asked = [];
  const server = async (url) => {
    const u = new URL(url, BASE);
    const name = u.pathname.replace("/game/", "");
    asked.push(name + u.search);
    if (missing.includes(name)) return new Response("gone", { status: 404 });
    if (PIECES[name]) return new Response(PIECES[name].slice(0));
    if (name === "index.pck") return new Response(PLAIN.slice(0));
    if (name === "index.wasm") return new Response(WASM.slice(0), { headers: { "Content-Type": "application/wasm" } });
    return new Response("?", { status: 404 });
  };
  const session = new Map();
  const win = {
    fetch: server,
    LIDARLINKS_PACK: manifest(),
    location: { href: BASE + "index.html", reload() { win.reloaded = true; } },
    sessionStorage: { getItem: (k) => session.get(k) ?? null, setItem: (k, v) => session.set(k, v), removeItem: (k) => session.delete(k) },
    reloaded: false,
  };
  if (!noCaches) win.caches = prof.caches;
  const ctx = {
    window: win, location: win.location, sessionStorage: win.sessionStorage,
    caches: win.caches, URL, Response, ReadableStream, Uint8Array, Promise, Map, Set, Number, String, Math, Error,
    performance, console: { log() {}, warn() {} }, atob, setTimeout: () => 0,
  };
  vm.runInNewContext(source, ctx);
  return { fetch: win.fetch, asked, win };
}

const text = async (r) => new TextDecoder().decode(await r.arrayBuffer());
const settle = () => new Promise((r) => setTimeout(r, 10));
const joined = new TextDecoder().decode(HEADER) + Object.values(PIECES).map((b) => new TextDecoder().decode(b)).join("");

// First visit: everything from the network, joined into one pack; the
// engine and every piece kept.
{
  const prof = profile();
  const p = page(prof);
  assert.equal(await text(await p.fetch("index.pck")), joined);
  const w = await p.fetch("index.wasm");
  assert.equal(await text(w), "\0asm engine");
  await settle();
  assert.deepEqual(p.asked.sort(), ["index.wasm?v=1234", "pck/aaa.bin", "pck/bbb.bin", "pck/dir.bin"]);
  assert.equal(prof.store.size, 4);

  // Next visit: nothing asked of the server for the game's data.
  const q = page(prof);
  assert.equal(await text(await q.fetch("index.pck")), joined);
  const w2 = await q.fetch("index.wasm");
  assert.equal(w2.headers.get("Content-Type"), "application/wasm");
  assert.equal(await text(w2), "\0asm engine");
  assert.deepEqual(q.asked, []);
  assert.equal(q.win.LIDARLINKS_PACK_STATS.fetched, 0);

  // Other requests pass straight through.
  await q.fetch("https://example.test/elsewhere.json").catch(() => {});
  assert.deepEqual(q.asked, ["/elsewhere.json"]);
}

// A piece the server no longer has (a page older than the last deploy):
// the plain index.pck, before Godot sees any of the stream.
{
  const p = page(profile(), { missing: ["pck/bbb.bin"] });
  assert.equal(await text(await p.fetch("index.pck")), "the plain index.pck");
  assert.equal(p.win.LIDARLINKS_PACK_STATS.fallback, true);
}

// No Cache Storage (private browsing): still loads, from the network.
{
  const p = page(profile(), { noCaches: true });
  assert.equal(await text(await p.fetch("index.pck")), joined);
}

// A kept piece of the wrong size is fetched again.
{
  const prof = profile();
  prof.store.set(BASE + "pck/aaa.bin", { body: enc("short"), headers: new Headers() });
  const p = page(prof);
  assert.equal(await text(await p.fetch("index.pck")), joined);
  assert.ok(p.asked.includes("pck/aaa.bin"));
}

console.log("pack_cache.js tests passed");
