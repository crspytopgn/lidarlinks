class_name ScannedTree
extends RefCounted
## Photoscanned trees from Poly Haven (CC0), cut down for the game by
## tools/trees/scan_tree.py into res://assets/trees/<name>.oltree: the bark
## decimated, every leaf or sprig one quad. Their textures come from
## tools/fetch_free_assets.py (scan_<asset>_*). TreeFactory draws them in
## place of its generated trees when both are there.
##
## The mesh is built like TreeFactory's own: surface 0 bark, surface 1
## leaves. Leaf COLOR: r random, g how far out in the crown, b sway, a 1
## (0 for a conifer's core cards); leaf normals point out from the crown's middle, so a
## crown shades as one soft mass. Bark COLOR.r picks the texture (0 trunk,
## 1 branches).

const DIR := "res://assets/trees/"
## Textures of the scans that aren't on Poly Haven (PlantCatalog's red
## oak, CC BY: credits in that folder), committed with the trees and
## written by scan_tree.py --atlas.
const TEXTURE_DIR := "res://assets/trees/textures/"
## High and Ultra on desktop (Forward+): the leaf atlases at full size
## (scan_<asset>_leaves_hd*, written by scan_tree.py --atlas; left out of
## the web build), so close crowns stay crisp. (Ultra only until round 5
## of the one-hole pass: the Natural look's crowns were the half-size
## atlas magnified, a big part of why its trees read as painted.) Set by main from the
## graphics settings; a change clears TreeFactory's materials so the next
## trees built use the other atlas.
static var hd := false:
	set(v):
		if v != hd:
			hd = v
			TreeFactory.clear_materials()
## Leaf cards in a lite mesh (see build).
const LITE_CARDS := 1000.0
## Lobes and gaps in broadleaf crowns (see build): the size (m) of a lobe,
## about the share of leaf clusters dropped to open the gaps, and how far
## out from the crown's middle (0 to 1 of its radius) they start, so the
## heart of the crown stays a dark mass behind them.
const LOBE_M := 1.9
const GAP_SHARE := 0.33
const GAP_FROM := 0.3
## lobe_noise above this is a gap: about GAP_SHARE of the clusters.
const GAP_CUT := 0.56
## Holes: small openings through the outer crown, a leaf cluster or two
## across, where the sky shows through, as in any real broadleaf (and in
## 2K25's crowns beside our solid ones, round 6). From HOLE_FROM of the
## radius out, clusters where a finer lobe noise (cells of HOLE_M) passes
## HOLE_CUT are dropped: about 15% more of the outer crown.
const HOLE_M := 1.1
const HOLE_FROM := 0.45
const HOLE_CUT := 0.62
## A lacy edge: a real crown's outermost sprigs stand apart against the
## sky; ours were a solid rind (most of a scan's clusters lie at or past
## the crown radius: red oak's median is 1.0, its 90th percentile 1.21).
## Past EDGE_FROM of the radius, sprigs (cells of EDGE_M) are dropped, more
## the further out, up to EDGE_THIN of them at EDGE_TO (round 7).
const EDGE_M := 0.4
const EDGE_FROM := 1.0
const EDGE_TO := 1.4
const EDGE_THIN := 0.65

## Tree name -> Poly Haven asset (the textures' prefix).
const ASSETS := {
	"fir_a": "fir_tree_01",
	"fir_b": "fir_tree_01",
	"fir_c": "fir_tree_01",
	"red_oak": "red_oak",
	"island_01": "island_tree_01",
	"island_02": "island_tree_02",
}


## True for the scans whose leaves are TreeFactory's needle sprig cards
## (the fir scan models single needles, far too many to draw).
static func is_conifer(name: String) -> bool:
	return ASSETS[name] == "fir_tree_01"


## True when the tree's mesh and its textures are both there.
static func available(name: String) -> bool:
	if not ResourceLoader.exists(DIR + name + ".oltree") and not FileAccess.file_exists(DIR + name + ".oltree"):
		return false
	return texture(name, "trunk.jpg") != null and leaf_textures(name).size() == 2


## A texture of the tree's asset: "trunk.jpg", "trunk_normal.jpg", "bark.jpg".
static func texture(name: String, file: String) -> Texture2D:
	return _texture("scan_%s_%s" % [ASSETS[name], file])


## A committed texture (TEXTURE_DIR) or else a fetched one (FreeAssets).
static func _texture(file: String) -> Texture2D:
	if ResourceLoader.exists(TEXTURE_DIR + file):
		return load(TEXTURE_DIR + file) as Texture2D
	return FreeAssets.tree_texture(file)


## [colour, opacity] of the leaves (the firs use the shared twig maps).
static func leaf_textures(name: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var asset: String = ASSETS[name]
	var col: Texture2D
	var alpha: Texture2D
	if asset == "fir_tree_01":
		col = FreeAssets.tree_texture("twig_albedo.jpg")
		alpha = FreeAssets.tree_texture("twig_opacity.png")
	else:
		if hd and ResourceLoader.exists(TEXTURE_DIR + "scan_%s_leaves_hd.jpg" % asset):
			col = _texture("scan_%s_leaves_hd.jpg" % asset)
			alpha = _texture("scan_%s_leaves_hd_alpha.png" % asset)
		if col == null or alpha == null:
			col = _texture("scan_%s_leaves.jpg" % asset)
			alpha = _texture("scan_%s_leaves_alpha.png" % asset)
	if col != null and alpha != null:
		out = [col, alpha]
	return out


## The tree's mesh, mirrored left to right with `mirror` (a second variant
## from one scan), or null. `lite` gives the cheap version drawn between
## TreeFactory's lite and impostor distances: about LITE_CARDS leaves,
## grown to keep the crown's cover, and the lite bark.
static func build(name: String, mirror: bool, lite := false, gaps := true) -> ArrayMesh:
	var f := FileAccess.open(DIR + name + ".oltree", FileAccess.READ)
	if f == null or f.get_buffer(8).get_string_from_ascii() != "OLTREE1":
		return null
	var size := f.get_32()
	var d := f.get_buffer(f.get_length() - f.get_position()).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if d.size() != size:
		return null
	var sx := -1.0 if mirror else 1.0
	var crown_c := Vector3(d.decode_float(0) * sx, d.decode_float(4), d.decode_float(8))
	var crown_r := Vector3(d.decode_float(12), d.decode_float(16), d.decode_float(20)).max(Vector3.ONE * 0.1)
	var top := crown_c.y + crown_r.y
	var bark := []
	var o := _read_bark(d, 24, sx, bark)
	# Leaves: one quad per card.
	var nc := d.decode_u32(o)
	o += 4
	# The lite leaves: about LITE_CARDS of them, grown to hold the cover.
	var step := maxi(1, roundi(float(nc) / LITE_CARDS)) if lite else 1
	var grow := minf(sqrt(float(step)), 2.6)
	# A grown card shows its cluster `tiles` times each way (the shader's
	# lite tiling), so the leaves stay their real size: one cluster
	# stretched 2.6 times drew mid-distance crowns as big flat brush
	# strokes (one-hole 2K25 pass).
	var tiles := float(maxi(1, roundi(grow))) if lite else 1.0
	var kept := ceili(float(nc) / step)
	var lv := PackedVector3Array()
	var ln := PackedVector3Array()
	var lu := PackedVector2Array()
	var lc := PackedColorArray()
	var li := PackedInt32Array()
	var lr := PackedFloat32Array()  ## each corner's card rect in the atlas (lite)
	var lt := PackedVector2Array()  ## x: the tiles each way (lite)
	if lite:
		lr.resize(kept * 16)
		lt.resize(kept * 4)
	lv.resize(kept * 4)
	ln.resize(kept * 4)
	lu.resize(kept * 4)
	lc.resize(kept * 4)
	li.resize(kept * 6)
	var c := 0
	for k in nc:
		if k % step != 0:
			o += 28
			continue
		var p := Vector3(d.decode_half(o) * sx, d.decode_half(o + 2), d.decode_half(o + 4))
		var ua := Vector3(d.decode_half(o + 6) * sx, d.decode_half(o + 8), d.decode_half(o + 10)) * grow
		var va := Vector3(d.decode_half(o + 12) * sx, d.decode_half(o + 14), d.decode_half(o + 16)) * grow
		var x0 := d.decode_u16(o + 18) / 65535.0
		var y0 := d.decode_u16(o + 20) / 65535.0
		var x1 := d.decode_u16(o + 22) / 65535.0
		var y1 := d.decode_u16(o + 24) / 65535.0
		var r := d.decode_u8(o + 26) / 255.0
		var kind := d.decode_u8(o + 27)
		o += 28
		var rel := (p - crown_c) / crown_r
		var out := clampf(rel.length(), 0.0, 1.0)
		# Gaps between the crown's lobes: real broadleaf crowns are clumps of
		# foliage on their limbs with sky and shade between them. With
		# every scanned cluster kept, a crown drew as one solid painted
		# mass (one-hole 2K25 pass, round 3).
		if kind != 2 and gaps and out > GAP_FROM and lobe_noise(p / LOBE_M) > GAP_CUT:
			continue
		if kind != 2 and gaps and out > HOLE_FROM and lobe_noise(p / HOLE_M + Vector3(17.3, 5.1, 9.7)) > HOLE_CUT:
			continue
		if kind != 2 and gaps and _lattice((p / EDGE_M).floor()) < EDGE_THIN * clampf((rel.length() - EDGE_FROM) / (EDGE_TO - EDGE_FROM), 0.0, 1.0):
			continue
		var n := (rel / crown_r).normalized() if rel.length_squared() > 1e-6 else Vector3.UP
		var sway := clampf(out * 0.6 + p.y / top * 0.6, 0.0, 1.0)
		# Kind 2: a core card of a conifer, the solid shaded middle.
		var col := Color(r, out, sway, 0.0 if kind == 2 else 1.0)
		var b := c * 4
		lv[b] = p - ua - va
		lv[b + 1] = p + ua - va
		lv[b + 2] = p + ua + va
		lv[b + 3] = p - ua + va
		lu[b] = Vector2(x0, y0)
		lu[b + 1] = Vector2(x1, y0)
		lu[b + 2] = Vector2(x1, y1)
		lu[b + 3] = Vector2(x0, y1)
		for q in 4:
			ln[b + q] = n
			lc[b + q] = col
			if lite:
				lr[(b + q) * 4] = x0
				lr[(b + q) * 4 + 1] = y0
				lr[(b + q) * 4 + 2] = x1
				lr[(b + q) * 4 + 3] = y1
				lt[b + q] = Vector2(tiles, 0.0)
		var t := c * 6
		li[t] = b
		li[t + 1] = b + 1
		li[t + 2] = b + 2
		li[t + 3] = b
		li[t + 4] = b + 2
		li[t + 5] = b + 3
		c += 1
	# The gaps left fewer cards than were made room for.
	lv.resize(c * 4)
	ln.resize(c * 4)
	lu.resize(c * 4)
	lc.resize(c * 4)
	li.resize(c * 6)
	if lite:
		lr.resize(c * 16)
		lt.resize(c * 4)
	if lite and o < d.size():
		bark = []
		_read_bark(d, o, sx, bark)
	var m := ArrayMesh.new()
	var surfaces := [bark, [lv, ln, lu, lc, li]]
	for si in surfaces.size():
		var surf: Array = surfaces[si]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surf[0]
		arrays[Mesh.ARRAY_NORMAL] = surf[1]
		arrays[Mesh.ARRAY_TEX_UV] = surf[2]
		arrays[Mesh.ARRAY_COLOR] = surf[3]
		arrays[Mesh.ARRAY_INDEX] = surf[4]
		var flags := 0
		if lite and si == 1:
			arrays[Mesh.ARRAY_TEX_UV2] = lt
			arrays[Mesh.ARRAY_CUSTOM0] = lr
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return m


## Reads a bark block at `o` into `out` ([vertices, normals, uvs, colours,
## indices]); returns the offset after it.
## Smooth value noise in 0..1 at `p` (lattice cells of 1), for the crowns'
## lobes: the same everywhere a tree of a kind is built, so its full, lite
## and impostor forms open the same gaps.
static func lobe_noise(p: Vector3) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector3.ONE * 3.0 - f * 2.0)
	var n000 := _lattice(i)
	var n100 := _lattice(i + Vector3(1, 0, 0))
	var n010 := _lattice(i + Vector3(0, 1, 0))
	var n110 := _lattice(i + Vector3(1, 1, 0))
	var n001 := _lattice(i + Vector3(0, 0, 1))
	var n101 := _lattice(i + Vector3(1, 0, 1))
	var n011 := _lattice(i + Vector3(0, 1, 1))
	var n111 := _lattice(i + Vector3(1, 1, 1))
	var x00 := lerpf(n000, n100, u.x)
	var x10 := lerpf(n010, n110, u.x)
	var x01 := lerpf(n001, n101, u.x)
	var x11 := lerpf(n011, n111, u.x)
	return lerpf(lerpf(x00, x10, u.y), lerpf(x01, x11, u.y), u.z)


static func _lattice(c: Vector3) -> float:
	var h := int(c.x) * 73856093 ^ int(c.y) * 19349663 ^ int(c.z) * 83492791
	h = (h ^ (h >> 13)) * 1274126177
	return float((h ^ (h >> 16)) & 0xFFFF) / 65535.0


static func _read_bark(d: PackedByteArray, o: int, sx: float, out: Array) -> int:
	var nv := d.decode_u32(o)
	var ni := d.decode_u32(o + 4)
	o += 8
	var bv := PackedVector3Array()
	var bn := PackedVector3Array()
	var bu := PackedVector2Array()
	var bc := PackedColorArray()
	bv.resize(nv)
	bn.resize(nv)
	bu.resize(nv)
	bc.resize(nv)
	for i in nv:
		bv[i] = Vector3(d.decode_half(o) * sx, d.decode_half(o + 2), d.decode_half(o + 4))
		bn[i] = Vector3(d.decode_s8(o + 6) * sx, d.decode_s8(o + 7), d.decode_s8(o + 8)).normalized()
		bc[i] = Color(float(d.decode_s8(o + 9)), 0, 0, 1)
		bu[i] = Vector2(d.decode_half(o + 10), d.decode_half(o + 12))
		o += 14
	var bi := PackedInt32Array()
	bi.resize(ni)
	for i in ni:
		bi[i] = d.decode_u32(o)
		o += 4
	if sx < 0.0:
		for t in range(0, ni, 3):
			var k := bi[t + 1]
			bi[t + 1] = bi[t + 2]
			bi[t + 2] = k
	out.append_array([bv, bn, bu, bc, bi])
	return o
