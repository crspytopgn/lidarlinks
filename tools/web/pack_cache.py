#!/usr/bin/env python3
"""Split the Web export's index.pck into content-named pieces the browser
keeps between visits (docs/web-loading.md).

GitHub Pages rewrites every file on each deploy, so its ETags change and
the browser fetched the whole 57 MB pack (and the 39 MB engine) again
after every merge. This rewrites the pack as the same files in a fixed
order, cut into pieces named by a hash of their bytes (pck/<hash>.bin):
a piece whose files did not change keeps its name, and the page's loader
(tools/web/pack_cache.js, written into index.html here) takes it from the
browser's Cache Storage instead of the network. The pack's header is
inlined in the page; its directory is a piece of its own.

Godot never sees the pieces: the loader hands it one stream that is a
valid pack, with the same files, paths and md5s. The original index.pck
stays in the export as the loader's fallback.

  python3 tools/web/pack_cache.py game/export/web
  python3 tools/web/pack_cache.py --check game/export/web   (re-joins and compares)
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import re
import struct
import sys
from pathlib import Path

MAGIC = b"GDPC"
ALIGN = 16
# A file this big is a piece of its own; smaller files share pieces by
# folder and kind, each up to GROUP_MAX bytes. Imported models (.scn) come
# out of every fresh import with new bytes (Godot gives their parts new
# ids), so they are kept apart from the textures, which don't.
OWN_PIECE = 256 * 1024
GROUP_MAX = 1024 * 1024
PIECE_DIR = "pck"
MARK_BEGIN = "<!-- lidarlinks-pack-cache -->"
MARK_END = "<!-- /lidarlinks-pack-cache -->"


def _pad(n: int) -> int:
	return (ALIGN - n % ALIGN) % ALIGN


def read_pack(data: bytes) -> tuple[bytes, list[dict]]:
	"""The pack's header bytes (up to its file base) and its file entries."""
	if data[:4] != MAGIC:
		raise ValueError("not a Godot pack")
	version, _maj, _min, _pat, flags = struct.unpack_from("<5I", data, 4)
	if version not in (3, 4):
		raise ValueError(f"pack version {version} not handled")
	if flags & 1:
		raise ValueError("encrypted pack directory not handled")
	if flags & 4:
		raise ValueError("sparse pack not handled")
	file_base, dir_offset = struct.unpack_from("<QQ", data, 24)
	rel = version >= 3 or bool(flags & 2)
	o = dir_offset
	count = struct.unpack_from("<I", data, o)[0]
	o += 4
	entries = []
	for _ in range(count):
		sl = struct.unpack_from("<I", data, o)[0]
		o += 4
		raw_path = data[o:o + sl]
		o += sl
		ofs, size = struct.unpack_from("<QQ", data, o)
		o += 16
		md5 = data[o:o + 16]
		o += 16
		fflags = struct.unpack_from("<I", data, o)[0]
		o += 4
		start = (file_base + ofs) if rel else ofs
		entries.append({
			"raw_path": raw_path,
			"path": raw_path.rstrip(b"\0").decode("utf-8"),
			"bytes": data[start:start + size],
			"md5": md5,
			"flags": fflags,
		})
	return data[:file_base], entries


def _group(path: str) -> str:
	parts = path.replace("res://", "").split("/")
	folder = "/".join(parts[:2]) if len(parts) > 2 else parts[0] if len(parts) > 1 else ""
	return folder + "|" + path.rsplit(".", 1)[-1]


def plan_pieces(entries: list[dict]) -> list[list[dict]]:
	"""Files in a fixed order, cut into pieces that keep their bytes when
	files elsewhere change."""
	big = sorted((e for e in entries if len(e["bytes"]) >= OWN_PIECE), key=lambda e: e["path"])
	small = sorted((e for e in entries if len(e["bytes"]) < OWN_PIECE), key=lambda e: (_group(e["path"]), e["path"]))
	pieces: list[list[dict]] = [[e] for e in big]
	current: list[dict] = []
	size = 0
	group = None
	for e in small:
		g = _group(e["path"])
		n = len(e["bytes"]) + _pad(len(e["bytes"]))
		if current and (g != group or size + n > GROUP_MAX):
			pieces.append(current)
			current, size = [], 0
		current.append(e)
		size += n
		group = g
	if current:
		pieces.append(current)
	return pieces


def build(header: bytes, entries: list[dict]) -> tuple[bytes, list[bytes], bytes]:
	"""(new header, data pieces, directory): header + pieces + directory is
	a valid pack holding the same files."""
	file_base = len(header)
	pieces = plan_pieces(entries)
	blobs = []
	offset = 0
	for piece in pieces:
		buf = bytearray()
		for e in piece:
			e["new_ofs"] = offset + len(buf)
			buf += e["bytes"]
			buf += b"\0" * _pad(len(e["bytes"]))
		blobs.append(bytes(buf))
		offset += len(buf)
	directory = bytearray(struct.pack("<I", len(entries)))
	# Same order as the original directory (Godot does not care, but a
	# stable order keeps the directory piece's bytes stable too).
	for e in sorted(entries, key=lambda e: e["path"]):
		directory += struct.pack("<I", len(e["raw_path"])) + e["raw_path"]
		directory += struct.pack("<QQ", e["new_ofs"], len(e["bytes"])) + e["md5"]
		directory += struct.pack("<I", e["flags"])
	new_header = bytearray(header)
	struct.pack_into("<Q", new_header, 32, file_base + offset)
	return bytes(new_header), blobs, bytes(directory)


def _name(blob: bytes) -> str:
	return f"{PIECE_DIR}/{hashlib.sha256(blob).hexdigest()[:24]}.bin"


def _short_hash(path: Path) -> str:
	h = hashlib.sha256()
	with open(path, "rb") as f:
		for block in iter(lambda: f.read(1 << 20), b""):
			h.update(block)
	return h.hexdigest()[:16]


def write(export: Path) -> dict:
	pck = export / "index.pck"
	data = pck.read_bytes()
	header, entries = read_pack(data)
	new_header, blobs, directory = build(header, entries)
	out = export / PIECE_DIR
	out.mkdir(exist_ok=True)
	pieces = []
	for blob in blobs + [directory]:
		name = _name(blob)
		(export / name).write_bytes(blob)
		pieces.append([name, len(blob)])
	total = len(new_header) + sum(n for _, n in pieces)
	manifest = {
		"pack": "index.pck",
		"header": base64.b64encode(new_header).decode("ascii"),
		"pieces": pieces,
		"size": total,
		# The engine keeps its usual name; the hash in the query names the
		# cached copy, so a new engine is fetched once and then kept.
		"wasm": f"index.wasm?v={_short_hash(export / 'index.wasm')}",
	}
	_patch_html(export / "index.html", manifest)
	return manifest


def _patch_html(html_path: Path, manifest: dict) -> None:
	html = html_path.read_text(encoding="utf-8")
	html = re.sub(re.escape(MARK_BEGIN) + ".*?" + re.escape(MARK_END) + "\n?", "", html, flags=re.S)
	loader = (Path(__file__).with_name("pack_cache.js")).read_text(encoding="utf-8")
	block = (f"{MARK_BEGIN}\n<script>window.LIDARLINKS_PACK = {json.dumps(manifest, separators=(',', ':'))};</script>\n"
		f"<script>\n{loader}</script>\n{MARK_END}\n")
	tag = '<script src="index.js"></script>'
	if tag not in html:
		raise ValueError("index.html has no index.js script tag")
	html = html.replace(tag, block + "\t\t" + tag, 1)
	# Progress counts the joined pack's bytes.
	html = re.sub(r'"index\.pck":\d+', f'"index.pck":{manifest["size"]}', html, count=1)
	html_path.write_text(html, encoding="utf-8")


def check(export: Path) -> None:
	html = (export / "index.html").read_text(encoding="utf-8")
	m = re.search(r"window\.LIDARLINKS_PACK = (\{.*?\});</script>", html)
	if not m:
		raise SystemExit("no pack manifest in index.html")
	manifest = json.loads(m.group(1))
	joined = base64.b64decode(manifest["header"]) + b"".join((export / name).read_bytes() for name, _ in manifest["pieces"])
	if len(joined) != manifest["size"]:
		raise SystemExit("joined size differs from the manifest")
	_, a = read_pack((export / "index.pck").read_bytes())
	_, b = read_pack(joined)
	fa = {e["path"]: (e["bytes"], e["md5"], e["flags"]) for e in a}
	fb = {e["path"]: (e["bytes"], e["md5"], e["flags"]) for e in b}
	if fa != fb:
		raise SystemExit("joined pack's files differ from index.pck")
	print(f"pack cache OK: {len(fb)} files in {len(manifest['pieces'])} pieces, {len(joined)} bytes")


def main() -> int:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("export", type=Path, help="the Web export folder (index.html, index.pck, index.wasm)")
	ap.add_argument("--check", action="store_true", help="re-join the pieces and compare with index.pck")
	args = ap.parse_args()
	if args.check:
		check(args.export)
		return 0
	manifest = write(args.export)
	sizes = sorted((n for _, n in manifest["pieces"]), reverse=True)
	print(f"{len(sizes)} pieces, {manifest['size'] / 1e6:.1f} MB; biggest {', '.join(f'{s / 1e6:.1f}' for s in sizes[:5])} MB")
	check(args.export)
	return 0


if __name__ == "__main__":
	sys.exit(main())
