"""Gives the realistic people in long-sleeved shirts a tour player's short
sleeves, in the look pack.

    python3 tools/golfer/short_sleeves.py [--pack game/assets/golfer/free_golfer_parts.olg] [--preview out.png]

Tour players wear short-sleeved polos; two of the Rocketbox people (Man 1,
Man 2) came in long-sleeved office shirts, Man 2's open over a T-shirt, and
read as office clothes on the tee. The Rocketbox adults share one texture
layout, and Man 3 (Male_Adult_11) wears short sleeves: where his arms show
skin, each long-sleeved person's sleeve becomes skin too:

- the texture takes Man 3's forearm, its tone matched to the person's own
  hands, with a soft shadow under the new hem;
- the normal map takes Man 3's there (skin, not sleeve folds);
- the clothing mask leaves it out, so the shirt dye stops at the hem;
- the mesh under it is drawn in to Man 3's arm thickness (scaled to the
  person), so the bare forearm isn't as thick as the sleeve was. The sleeve
  above stays as it was, standing a little off the arm like a real hem.
  Man 2's rolled cuff (layers of cloth over the forearm) is laid flat onto
  one smooth taper (roll_down), and the moved part gets fresh normals.

Man 2's open collar (the T-shirt showing in a V) is closed: the T-shirt's
own texture island is repainted with his shirt cloth, dyed with the shirt.

Needs numpy, Pillow and scipy.

Runs once per pack (info["short_sleeves"]).
"""

import argparse
import io
import os
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

sys.path.insert(0, os.path.dirname(__file__))
from golf_shoes import load, save  # noqa: E402
from rocketbox import ROOT, linear, skin_texels  # noqa: E402
from upgrade_pack import compact  # noqa: E402

DONOR = "Male_Adult_11"
PEOPLE = ["Male_Adult_14", "Male_Adult_08"]
# People whose shirt is open at the neck over another top: closed.
OPEN_COLLAR = ["Male_Adult_08"]
ARM_BONES = ("upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r")
# Texels this far (in the 2048 texture) under the hem are shaded by it.
HEM_SHADE = 10
HEM_DARK = 0.72


HEM_SMOOTH = 6.0  # texels (of 2048): gaussian on the new skin's edge
CAP = 1.08  # a new forearm vertex at most this times the donor's radius
OWN_LIFT = 140  # texels down a person's own bare forearm the cuff's shadow is lifted over
REGIONS_SIZE = 1024  # the clothing mask's size (2048 went over the 1024 MB desktop video budget)
CUFF_GAP = 150  # texels (of 2048) of cuff between the new skin and the hand, at most
SEAM_BAND = 60  # rows at the new skin's lower edge read for its tone
SKIRT = 0.006  # metres a crack-closing skirt hangs inside the forearm
SMOOTH_ITERS = 12  # passes smoothing the moved forearm's radius over the mesh
NORMAL_BROAD = 12.0  # texels: the scale above which the forearm's normal map is flattened
SEAM_PAD = 12  # uncovered texels by the forearm filled with the nearest skin


def span(blob, s):
    return bytes(blob[s[0]:s[0] + s[1]])


def image(info, blob, index):
    off, size = info["images"][index]["data"]
    return Image.open(io.BytesIO(span(blob, (off, size))))


def put_image(info, blob, index, img):
    kind = info["images"][index]["kind"]
    buf = io.BytesIO()
    if kind == "webp":
        lossless = img.mode in ("L",) or index in info.get("_lossless", ())
        img.save(buf, "WEBP", lossless=lossless, quality=100 if lossless else 90, method=6)
    elif kind in ("jpg", "jpeg"):
        img.save(buf, "JPEG", quality=92)
    else:
        img.save(buf, "PNG", optimize=True)
    data = buf.getvalue()
    while len(blob) % 4:
        blob.append(0)
    info["images"][index]["data"] = [len(blob), len(data)]
    blob.extend(data)


def mesh(info, blob, who):
    e = info["parts"]["RB_%s_body" % who]
    pos = np.frombuffer(span(blob, e["positions"]), np.float32).reshape(-1, 3).copy()
    uv = np.frombuffer(span(blob, e["uvs"]), np.float32).reshape(-1, 2)
    idx = np.frombuffer(span(blob, e["indices"]), np.int32).reshape(-1, 3)
    bones = np.frombuffer(span(blob, e["bones"]), np.int32).reshape(len(pos), -1)
    weights = np.frombuffer(span(blob, e["weights"]), np.float32).reshape(len(pos), -1)
    return e, pos, uv, idx, bones, weights


def arm_weight(info, bones, weights):
    """Each vertex's weight on the arm bones (not the hands), per side."""
    names = info["bones"]
    out = {}
    for side in "lr":
        ids = [names.index(b) for b in ("upperarm_" + side, "lowerarm_" + side)]
        out[side] = (np.isin(bones, ids) * weights).sum(1)
        out["hand_" + side] = (np.isin(bones, [names.index("hand_" + side)]) * weights).sum(1)
    return out


def raster(uv, idx, values, size):
    """Per-texel values interpolated over the triangles (uv space), and a
    mask of the texels any triangle covers."""
    out = np.zeros((size, size, values.shape[1]), np.float32)
    got = np.zeros((size, size), bool)
    for tri in idx:
        q = uv[tri] * size
        x0, y0 = np.maximum(np.floor(q.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int), size)
        if x1 <= x0 or y1 <= y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        pts = np.stack([xs + 0.5, ys + 0.5], -1).reshape(-1, 2)
        a, b, c = q
        v0, v1 = b - a, c - a
        d = v0[0] * v1[1] - v0[1] * v1[0]
        if abs(d) < 1e-12:
            continue
        w1 = ((pts[:, 0] - a[0]) * v1[1] - (pts[:, 1] - a[1]) * v1[0]) / d
        w2 = (v0[0] * (pts[:, 1] - a[1]) - v0[1] * (pts[:, 0] - a[0])) / d
        inside = (w1 >= -0.01) & (w2 >= -0.01) & (w1 + w2 <= 1.02)
        v = values[tri]
        val = (1 - w1 - w2)[inside, None] * v[0] + w1[inside, None] * v[1] + w2[inside, None] * v[2]
        py, px = pts[inside, 1].astype(int), pts[inside, 0].astype(int)
        out[py, px] = val
        got[py, px] = True
    return out, got


def skin_colour(info, blob, who):
    head = info["materials"]["RB_%s_head" % who]
    face = linear(np.asarray(image(info, blob, head["texture"]).convert("RGB").resize((512, 512))) / 255.0)
    return np.median(face[200:300, 200:310].reshape(-1, 3), axis=0)  # the cheeks and nose, as rocketbox.py


def arm_skin(info, blob, who, size):
    """Texels on the arms (not hands), the texels its clothing mask leaves
    undyed (bare skin, on a short-sleeved arm), the skin by colour, and the
    texture (linear)."""
    e, pos, uv, idx, bones, weights = mesh(info, blob, who)
    aw = arm_weight(info, bones, weights)
    arm, got = raster(uv, idx, np.column_stack([aw["l"], aw["r"], aw["l"] + aw["hand_l"], aw["r"] + aw["hand_r"]]), size)
    # The arm with the wrist (a long sleeve's cuff moves with the hand).
    on_arm = got & (arm[..., 2:].max(-1) > 0.5) & (arm[..., :2].max(-1) > 0.05)
    mat = info["materials"]["RB_%s_body" % who]
    tex = linear(np.asarray(image(info, blob, mat["texture"]).convert("RGB").resize((size, size), Image.BILINEAR)) / 255.0)
    reg = np.asarray(image(info, blob, mat["regions"]).convert("RGB").resize((size, size), Image.NEAREST))
    bare = got & (reg.max(-1) < 100)
    return on_arm, bare, skin_texels(tex, skin_colour(info, blob, who)), tex, got


def to_srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def arm_axes(info, pos, bones, weights):
    """Each arm segment's axis (a point and unit direction) from the
    vertices that move mostly with it."""
    names = info["bones"]
    axes = {}
    for b in ARM_BONES:
        i = names.index(b)
        w = (bones == i) * weights
        sel = w.sum(1) > 0.6
        p = pos[sel]
        c = p.mean(0)
        u, s, vt = np.linalg.svd(p - c, full_matrices=False)
        d = vt[0]
        t = (p - c) @ d
        axes[b] = [c, d, t, sel]
    # Each axis pointed down the arm (shoulder to elbow to wrist): the SVD's
    # sign is arbitrary, and a flipped forearm read its taper backwards.
    for side in "lr":
        up, low = axes["upperarm_" + side], axes["lowerarm_" + side]
        down = low[0] - up[0]
        for a in (up, low):
            if a[1] @ down < 0:
                a[1], a[2] = -a[1], -a[2]
    return {b: (c, d, t.min(), t.max(), sel) for b, (c, d, t, sel) in axes.items()}


def radius_profile(info, blob, who, bins=12):
    """Mean radius about each arm segment's axis along its length (0..1),
    for the arm's skin."""
    e, pos, uv, idx, bones, weights = mesh(info, blob, who)
    out = {}
    for b, (c, d, lo, hi, sel) in arm_axes(info, pos, bones, weights).items():
        p = pos[sel]
        t = ((p - c) @ d - lo) / (hi - lo)
        r = np.linalg.norm((p - c) - np.outer((p - c) @ d, d), axis=1)
        prof = np.array([np.median(r[(t >= k / bins) & (t < (k + 1) / bins)]) if np.any((t >= k / bins) & (t < (k + 1) / bins)) else np.nan for k in range(bins)])
        good = ~np.isnan(prof)
        prof = np.interp(np.arange(bins), np.flatnonzero(good), prof[good])
        out[b] = prof
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pack", default=os.path.join(ROOT, "game/assets/golfer/free_golfer_parts.olg"))
    ap.add_argument("--preview")
    args = ap.parse_args()
    info, blob = load(args.pack)
    if info.get("short_sleeves"):
        sys.exit("already done (short_sleeves)")
    donor_mat = info["materials"]["RB_%s_body" % DONOR]
    donor_img = image(info, blob, donor_mat["texture"]).convert("RGB")
    donor_nrm = image(info, blob, donor_mat["normal"]).convert("RGB")
    donor_h = info["people"][DONOR]["height"]
    donor_prof = radius_profile(info, blob, DONOR)
    previews = []
    for who in PEOPLE:
        mat = info["materials"]["RB_%s_body" % who]
        img = image(info, blob, mat["texture"]).convert("RGB")
        size = img.size[0]
        d_arm, d_bare, d_skin, d_tex, d_got = arm_skin(info, blob, DONOR, size)
        t_arm, t_bare, t_skin, t_tex, t_got = arm_skin(info, blob, who, size)
        # The new skin: the donor's bare arm where this person has sleeve.
        new = d_arm & d_bare & t_arm & ~t_bare
        new = np.asarray(Image.fromarray(new.astype(np.uint8) * 255).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))) > 127
        # Close thin gaps (a seam in either mask), still only on his sleeve.
        new = (np.asarray(Image.fromarray(new.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.MinFilter(15))) > 127) & t_arm & ~t_bare
        # And any band of sleeve left between the new skin and the hand (a
        # cuff seam, the cuff itself, the uncovered seam between two forearm
        # islands, which filtering still reads): filled column by column
        # from the new skin down to the hand (the arms run down the texture).
        # The hand: bare texels (skin by colour misses some pale hands) in a
        # run of at least 16 down the arm (a cuff's soft edge reads as bare).
        hand = ndimage.binary_opening(t_bare & (t_skin | ~t_arm), structure=np.ones((16, 1), bool))
        t_reg = np.asarray(image(info, blob, mat["regions"]).convert("RGB").resize((size, size), Image.NEAREST))
        cloth_ok = ~((t_reg[..., 1] > 127) | (t_reg[..., 2] > 127))  # not trousers or shoes
        band = np.zeros_like(new)
        for x in np.nonzero(new.any(0))[0]:
            rows = np.nonzero(new[:, x])[0]
            ny = rows.max()
            below = np.nonzero(hand[ny:, x])[0]
            if len(below) and 0 < below[0] < CUFF_GAP:
                band[rows.min():ny + below[0], x] = True
        band &= cloth_ok & ~hand & ~new
        core = new.copy()
        new |= band
        # A smooth hem: the masks it came from are 512 texels across (steps
        # of 4 here, more through the donor's layout).
        new = (ndimage.gaussian_filter(new.astype(np.float32), HEM_SMOOTH) > 0.5) & ~hand
        core &= new
        band = new & ~core
        # Tone: the donor's skin scaled to this person's, both read off the
        # backs of the hands (bare on everyone), channel by channel in
        # linear light.
        mine = t_tex[hand & ~t_arm]
        theirs = d_tex[d_bare & ~d_arm & (d_tex.sum(-1) > 0.05)]
        # Where this person already shows bare forearm (a wrist), match the
        # new skin to that instead: it meets it.
        own = t_skin & t_bare & t_arm & ~new
        if own.sum() > 2000:
            mine = t_tex[own]
            theirs = d_tex[d_skin & d_bare & d_arm]
        gain = np.median(mine, axis=0) / np.maximum(np.median(theirs, axis=0), 1e-4)
        donor_lin = linear(np.asarray(donor_img.resize((size, size), Image.BILINEAR)) / 255.0)
        skin = donor_lin * gain
        # A soft shadow just under the hem (the sleeve over the arm).
        # (by the cloth only: not along the island's own edge, nor where the
        # new skin meets a person's own bare forearm, which drew a dark line
        # round Man 2's arm)
        cloth = t_got & ~t_bare & ~new
        edge = np.asarray(Image.fromarray(cloth.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(2 * (HEM_SHADE // 2) + 1))) > 127
        near = new & edge
        dist = np.asarray(Image.fromarray(near.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(HEM_SHADE / 2.5))) / 255.0
        skin *= (1.0 - (1.0 - HEM_DARK) * np.clip(dist * 1.6, 0, 1))[..., None]
        out = linear(np.asarray(img) / 255.0)
        out[new] = skin[new]
        # The normal map goes along at full size (the same fills below).
        nrm = image(info, blob, mat["normal"]).convert("RGB")
        ns = nrm.size[0]
        nfull = np.asarray(nrm.resize((size, size), Image.BILINEAR)).astype(np.float32)
        nfull[new] = np.asarray(donor_nrm.resize((size, size), Image.BILINEAR)).astype(np.float32)[new]
        # Texels no triangle covers (seams, padding) take the nearest new
        # skin that one does: the donor's texture there is its own padding.
        # The band below the donor's forearm (the donor's wrist may wear a
        # watch): the forearm skin just above it, mirrored down the arm.
        for x in np.nonzero(band.any(0))[0]:
            rows = np.nonzero(band[:, x])[0]
            above = np.nonzero(core[:, x])[0]
            if not len(above):
                continue
            top = above.max()
            src = 2 * top - rows
            ok = (src >= 0) & core[np.clip(src, 0, size - 1), x]
            out[rows[ok], x] = out[src[ok], x]
            nfull[rows[ok], x] = nfull[src[ok], x]
            band[rows[ok], x] = False
        solid = new & t_got & d_got & ~band
        pad = new & ~solid
        if pad.any() and solid.any():
            _, (iy, ix) = ndimage.distance_transform_edt(~solid, return_indices=True)
            out[pad] = out[iy[pad], ix[pad]]
            nfull[pad] = nfull[iy[pad], ix[pad]]
        # A person's own bare forearm below the new skin (Man 2's, under his
        # rolled cuff) has the cuff's shadow baked in at its top: evened out,
        # ring by ring (texels the same distance down from its top edge in
        # each column) and channel by channel, to the skin below it. Then
        # the new skin takes that skin's tone, so the two meet without a line
        # where their islands join; and the texels between the islands that
        # no triangle covers take the nearest skin, so filtering and mipmaps
        # don't pull the gap's colour into the join.
        own = t_bare & t_arm & ~new
        gap = np.zeros_like(new)
        if own.sum() > 2000:
            # What lay under the roll: his forearm's skin from just below,
            # mirrored up column by column (colour and normal).
            hid = under_roll(info, blob, who, new) & own
            for x in np.nonzero(hid.any(0))[0]:
                rows = np.nonzero(hid[:, x])[0]
                edge = rows.max() + 1
                src = 2 * edge - rows - 1
                ok = (src < size) & own[np.clip(src, 0, size - 1), x] & ~hid[np.clip(src, 0, size - 1), x]
                out[rows[ok], x] = out[src[ok], x]
                nfull[rows[ok], x] = nfull[src[ok], x]
            print("  %s: %d texels that lay under the roll refilled" % (who, hid.sum()))
            depth = np.full(new.shape, -1, int)
            for x in np.nonzero(own.any(0))[0]:
                rows = np.nonzero(own[:, x])[0]
                runs = np.split(rows, np.flatnonzero(np.diff(rows) > 1) + 1)
                top = runs[0]
                depth[top, x] = top - top[0]
            for side in (slice(0, size // 2), slice(size // 2, size)):
                d = np.full(new.shape, -1, int)
                d[:, side] = depth[:, side]
                ref_m = (d >= OWN_LIFT) & (d < OWN_LIFT + 60)
                if ref_m.sum() < 500:
                    continue
                ref = np.median(out[ref_m], axis=0)
                prof = np.ones((OWN_LIFT, 3))
                for k in range(OWN_LIFT):
                    m = d == k
                    if m.sum() > 20:
                        prof[k] = np.clip(ref / np.maximum(np.median(out[m], axis=0), 1e-4), 0.8, 2.0)
                prof = ndimage.gaussian_filter1d(prof, 2.0, axis=0)
                m = (d >= 0) & (d < OWN_LIFT)
                out[m] = np.clip(out[m] * prof[d[m]], 0, 1)
                # The new skin's tone, read near its lower edge (clear of the
                # hem's shadow), matched to that skin.
                low = np.zeros_like(new)
                for x in np.nonzero(core[:, side].any(0))[0] + side.start:
                    rows = np.nonzero(core[:, x])[0]
                    low[rows[rows > rows.max() - SEAM_BAND], x] = True
                if low.sum() > 500:
                    gain2 = ref / np.maximum(np.median(out[low & t_got], axis=0), 1e-4)
                    side_new = np.zeros_like(new)
                    side_new[:, side] = new[:, side]
                    out[side_new] = np.clip(out[side_new] * gain2, 0, 1)
                    print("  %s: new skin toned x%s to meet his own forearm" % (who, np.round(gain2, 3)))
            skin_all = (new | own) & t_got
            gap = ~t_got & (ndimage.distance_transform_edt(~skin_all) < SEAM_PAD)
            gap &= ndimage.binary_dilation(t_arm, iterations=SEAM_PAD)
            if gap.any():
                _, (iy, ix) = ndimage.distance_transform_edt(~skin_all, return_indices=True)
                out[gap] = out[iy[gap], ix[gap]]
                nfull[gap] = nfull[iy[gap], ix[gap]]
        # The donor's normal map carries its own forearm's broad shape, which
        # is not this mesh's (thinned, normals recomputed), and meets this
        # person's map with a step in the shading where the islands join.
        # Only the fine skin detail is kept on the forearm (a high pass,
        # masked so the sleeve doesn't bleed in): the mesh does the shape.
        flat_m = (new | (t_bare & t_arm)) & t_got
        if flat_m.any():
            w = ndimage.gaussian_filter(flat_m.astype(np.float32), NORMAL_BROAD)
            for c in range(3):
                broad = ndimage.gaussian_filter(nfull[..., c] * flat_m, NORMAL_BROAD) / np.maximum(w, 1e-4)
                hp = (128.0, 128.0, 255.0)[c] + nfull[..., c] - broad
                nfull[..., c] = np.where(flat_m, hp, nfull[..., c])
            nfull = np.clip(nfull, 0, 255)
        n_on = new | flat_m | gap
        closed = np.zeros(new.shape, bool)
        if who in OPEN_COLLAR:
            out, closed = close_collar(info, blob, who, out, size)
        img2 = Image.fromarray((to_srgb(out) * 255 + 0.5).astype(np.uint8))
        put_image(info, blob, mat["texture"], img2)
        # Normal map: the donor's skin there.
        new_n = np.asarray(Image.fromarray(n_on.astype(np.uint8) * 255).resize((ns, ns), Image.NEAREST)) > 127
        closed_n = np.asarray(Image.fromarray(closed.astype(np.uint8) * 255).resize((ns, ns), Image.NEAREST)) > 127
        na = np.asarray(nrm).copy()
        nsmall = np.asarray(Image.fromarray((nfull + 0.5).astype(np.uint8)).resize((ns, ns), Image.BOX))
        na[new_n] = nsmall[new_n]
        na[closed_n] = (128, 128, 255)
        put_image(info, blob, mat["normal"], Image.fromarray(na))
        # Clothing mask: no dye on the new skin; the closed collar is shirt.
        # At REGIONS_SIZE (the packs' 512 cut the hem into 4-texel steps).
        reg = image(info, blob, mat["regions"]).convert("RGB")
        rs = max(reg.size[0], REGIONS_SIZE)
        ra = np.asarray(reg.resize((rs, rs), Image.NEAREST)).copy()
        # Only cells wholly skin lose the dye: a cell the hem crosses stays
        # shirt (part-dyed, its undyed cloth showed as a pale fringe; the
        # dye over the hem's shadow reads as the hem's edge instead).
        new_r = np.asarray(Image.fromarray(new.astype(np.uint8) * 255).resize((rs, rs), Image.BOX)) / 255.0
        ra[new_r > 0.97] = 0
        closed_r = np.asarray(Image.fromarray(closed.astype(np.uint8) * 255).resize((rs, rs), Image.BILINEAR)) > 100
        ra[closed_r] = (255, 0, 0)
        # Antialiased: the shader's dye follows the mask's own edge, which
        # at the pack's 512 texels drew the hem as a staircase.
        soft = np.asarray(Image.fromarray(ra).filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32)
        ra = np.clip((soft - 128.0) * 4.0 + 128.0, 0, 255).astype(np.uint8)
        info.setdefault("_lossless", []).append(mat["regions"])
        put_image(info, blob, mat["regions"], Image.fromarray(ra))
        # The mesh under the new skin: drawn in to the donor's arm.
        thin_arms(info, blob, who, new, donor_prof, info["people"][who]["height"] / donor_h)
        print("%s: %d texels of sleeve made skin%s" % (who, int(new.sum()), ", collar closed" if closed.any() else ""))
        previews.append(img2.resize((768, 768)))
    info.pop("_lossless", None)
    info["short_sleeves"] = True
    save(args.pack, info, compact(info, blob))
    if args.preview:
        sheet = Image.new("RGB", (768 * len(previews), 768))
        for i, p in enumerate(previews):
            sheet.paste(p, (768 * i, 0))
        sheet.save(args.preview)


def under_roll(info, blob, who, new):
    """The texels of a person's own bare forearm that a rolled sleeve lay
    over (roll_down's forearm proper, from its top down to where the roll's
    outer layer ended): never seen before, they hold the inside of the cuff,
    and the roll is tucked away now."""
    e, pos, uv, idx, bones, weights = mesh(info, blob, who)
    size = new.shape[0]
    grown = np.asarray(Image.fromarray(new.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(5))) > 127
    px = np.clip((uv * size).astype(int), 0, size - 1)
    on = grown[px[:, 1], px[:, 0]]
    axes = arm_axes(info, pos, bones, weights)
    islands = uv_islands(len(pos), idx)
    out = np.zeros(new.shape, bool)
    for b in ("lowerarm_l", "lowerarm_r"):
        c, d, lo, hi, _sel = axes[b]
        w = ((bones == info["bones"].index(b)) * weights).sum(1)
        arm = w > 0.6
        ft = ((pos - c) @ d - lo) / (hi - lo)
        best = None
        for k in np.unique(islands[arm]):
            m = arm & (islands == k)
            if on[m].mean() < 0.5 and ft[m].max() > 0.45 and (best is None or ft[m].min() < best[0]):
                best = (ft[m].min(), k)
        if best is None:
            continue
        proper = islands == best[1]
        over = arm & ~proper & (ft > best[0] + 0.01) & on
        if not over.any():
            continue
        f_end = ft[over].max()
        tri = idx[proper[idx].all(1)]
        val, got = raster(uv, tri, (ft < f_end).astype(np.float32)[:, None], size)
        out |= got & (val[..., 0] > 0.5)
    return out


def thin_arms(info, blob, who, new, donor_prof, scale):
    """Draws the vertices under the new skin in toward their arm segment's
    axis, to the donor's radius there (scaled), never pushing out."""
    e, pos, uv, idx, bones, weights = mesh(info, blob, who)
    orig = pos.copy()
    size = new.shape[0]
    grown = np.asarray(Image.fromarray(new.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(5))) > 127
    px = np.clip((uv * size).astype(int), 0, size - 1)
    on = grown[px[:, 1], px[:, 0]]
    axes = arm_axes(info, pos, bones, weights)
    names = info["bones"]
    islands = uv_islands(len(pos), idx)
    moved = 0
    roll = np.zeros(len(pos), bool)
    roll_edge = np.zeros(len(pos), bool)
    for b, (c, d, lo, hi, _sel) in axes.items():
        i = names.index(b)
        w = ((bones == i) * weights).sum(1)
        sel = on & (w > 0.3)
        if not np.any(sel):
            continue
        p = pos[sel]
        t = (p - c) @ d
        frac = np.clip((t - lo) / (hi - lo), 0, 0.999)
        radial = (p - c) - np.outer(t, d)
        r = np.linalg.norm(radial, axis=1)
        prof = donor_prof[b]
        k = np.interp(frac * len(prof), np.arange(len(prof)) + 0.5, prof) * scale
        # Ring by ring: this person's median radius against the donor's.
        bins = (frac * len(prof)).astype(int)
        factor = np.ones(len(p))
        for j in range(len(prof)):
            m = bins == j
            if np.any(m):
                factor[m] = min(1.0, float(np.median(k[m]) / max(np.median(r[m]), 1e-4)))
        # No vertex past the donor's radius by more than a little (a rolled
        # cuff's flare is a ring of its own).
        factor = np.minimum(factor, CAP * k / np.maximum(r, 1e-4))
        pos[np.flatnonzero(sel)] = c + np.outer(t, d) + radial * factor[:, None] * w[sel, None] + radial * (1 - w[sel, None])
        # Then no ring standing proud of the rings either side (a rolled
        # cuff), ring by ring along the new skin.
        p = pos[sel]
        t = (p - c) @ d
        frac = np.clip((t - lo) / (hi - lo), 0, 0.999)
        radial = (p - c) - np.outer(t, d)
        r = np.linalg.norm(radial, axis=1)
        nb = 20
        bins = (frac * nb).astype(int)
        med = np.array([np.median(r[bins == j]) if np.any(bins == j) else np.nan for j in range(nb)])
        good = ~np.isnan(med)
        if good.sum() >= 3:
            med = np.interp(np.arange(nb), np.flatnonzero(good), med[good])
            pad = np.concatenate([[med[0]], med, [med[-1]]])
            flat = np.minimum(med, np.maximum(pad[:-2], pad[2:]))
            # (the wider of the two neighbours, so a taper is kept)
            cap = CAP * np.interp(frac * nb, np.arange(nb) + 0.5, flat)
            f2 = np.minimum(1.0, cap / np.maximum(r, 1e-4))
            ww = w[sel, None]
            pos[np.flatnonzero(sel)] = c + np.outer(t, d) + radial * (f2[:, None] * ww + (1 - ww))
        # Where this person's own bare forearm carries on below the new skin
        # (a rolled sleeve, Man 2), the roll's other layers are tucked away
        # and the new skin stretched down to meet the forearm proper.
        own = (~on) & (w > 0.6)
        if b.startswith("lowerarm") and own.any():
            got = roll_down(pos, orig, c, d, lo, hi, w, islands, prof, on)
            if got is not None:
                roll |= got[0]
                roll_edge |= got[1]
        moved += int(sel.sum())
    # Vertices split along a UV seam share a place: keep them together (one
    # moved and its twin left tore a hole round a rolled cuff).
    key = np.round(orig / 1e-5).astype(np.int64)
    _, group = np.unique(key, axis=0, return_inverse=True)
    group = group.reshape(-1)
    # (each group takes its member that moved furthest)
    shift = np.linalg.norm(pos - orig, axis=1)
    order = np.lexsort((shift, group))
    pick = np.zeros(group.max() + 1, int)
    pick[group[order]] = order  # the last write per group is its furthest
    pos = pos[pick[group]]
    # The roll's outer layer goes: tucked in, a strip of it ran from its edge
    # on the forearm (held there by the weld) inward and stood as a band
    # round the arm; folded flat onto the forearm, its triangles tore by the
    # elbow. Its triangles are dropped (those made only of roll vertices and
    # the roll's edge on the forearm); skirts close the join.
    gone = (roll | roll_edge)[idx].all(1) & roll[idx].any(1)
    idx = idx[~gone]
    # Then the moved forearm's radius smoothed over the mesh: vertices
    # weighted to both bones by the elbow were thinned only in part and
    # stood as bumps, and the taper down to a rolled sleeve's forearm came
    # in steps; together they caught the light as a ring round the arm.
    # Each vertex keeps its place along the arm and its angle round it;
    # vertices that didn't move hold the ends.
    used = np.zeros(len(pos), bool)
    used[idx.ravel()] = True
    nbr = [set() for _ in range(group.max() + 1)]
    for tri in group[idx]:
        for a_, b_ in ((0, 1), (1, 2), (2, 0)):
            nbr[tri[a_]].add(tri[b_])
            nbr[tri[b_]].add(tri[a_])
    gpos = np.zeros((group.max() + 1, 3))
    gpos[group] = pos
    gmoved = np.zeros(group.max() + 1, bool)
    gmoved[group[np.linalg.norm(pos - orig, axis=1) > 1e-6]] = True
    for side in "lr":
        b = "lowerarm_" + side
        c, d = axes[b][0], axes[b][1]
        wl = ((bones == names.index(b)) * weights).sum(1)
        gsel = np.zeros(len(gpos), bool)
        gsel[group[(wl > 0.3) & used]] = True
        gsel &= gmoved
        ids = np.flatnonzero(gsel)
        if not len(ids):
            continue
        rad = gpos - c - np.outer((gpos - c) @ d, d)
        r = np.linalg.norm(rad, axis=1)
        r_new = r.copy()
        for _ in range(SMOOTH_ITERS):
            nxt = r_new.copy()
            for g in ids:
                if nbr[g]:
                    nxt[g] = 0.5 * r_new[g] + 0.5 * np.mean([r_new[k] for k in nbr[g]])
            r_new = nxt
        k = ids[r[ids] > 1e-5]
        gpos[k] = c + np.outer((gpos[k] - c) @ d, d) + rad[k] * (r_new[k] / r[k])[:, None]
    pos = gpos[group]
    data = pos.astype(np.float32).tobytes()
    while len(blob) % 4:
        blob.append(0)
    e["positions"] = [len(blob), len(data)]
    blob.extend(data)
    # Fresh normals over the whole of each arm that changed, so moved and
    # unmoved parts of it shade alike.
    arm = np.zeros(len(pos), bool)
    for b in ARM_BONES:
        wb = ((bones == names.index(b)) * weights).sum(1)
        if np.any((wb > 0.3) & (np.linalg.norm(pos - orig, axis=1) > 1e-7)):
            arm |= wb > 0.3
    renormal(blob, e, pos, orig, idx, group, arm)
    if gone.any():
        skirts(info, blob, e, pos, idx, group, axes)
    return moved


def skirts(info, blob, e, pos, idx, group, axes):
    """Where the rolled sleeve's triangles were dropped, the forearm proper's
    top edge and the skin above it don't share every vertex: cracks round
    the arm that open as the elbow bends, dark with the inside of the arm.
    Each open edge on the forearms gets a narrow skirt hanging inward (its
    own vertices again, a few millimetres in, with their UVs, normals and
    skinning), so a crack shows skin."""
    from collections import Counter
    names = info["bones"]
    bones = np.frombuffer(span(blob, e["bones"]), np.int32).reshape(len(pos), -1)
    weights = np.frombuffer(span(blob, e["weights"]), np.float32).reshape(len(pos), -1)
    uv = np.frombuffer(span(blob, e["uvs"]), np.float32).reshape(-1, 2)
    nrm = np.frombuffer(span(blob, e["normals"]), np.float16).reshape(-1, 3)
    tan = np.frombuffer(span(blob, e["tangents"]), np.float16).reshape(-1, 4)
    count = Counter()
    owner = {}
    for tri in idx:
        for a, b in ((tri[0], tri[1]), (tri[1], tri[2]), (tri[2], tri[0])):
            k = (min(group[a], group[b]), max(group[a], group[b]))
            count[k] += 1
            owner[k] = (a, b)
    fore = np.zeros(len(pos), bool)
    centre = {}
    for side in "lr":
        b = "lowerarm_" + side
        wl = ((bones == names.index(b)) * weights).sum(1)
        fore |= wl > 0.3
        centre[side] = (axes[b][0], axes[b][1], wl > 0.3)
    edges = [owner[k] for k, n in count.items() if n == 1 and fore[owner[k][0]] and fore[owner[k][1]]]
    if edges:
        verts = sorted({v for ed in edges for v in ed})
        new_of = {v: len(pos) + i for i, v in enumerate(verts)}
        add = np.array(verts)
        inward = np.zeros((len(add), 3))
        for side, (c, d, m) in centre.items():
            sel = m[add]
            q = pos[add[sel]] - c
            radial = q - np.outer(q @ d, d)
            inward[sel] = -radial / np.maximum(np.linalg.norm(radial, axis=1, keepdims=True), 1e-9)
        tris = []
        for a, b in edges:
            a2, b2 = new_of[a], new_of[b]
            tris += [(a, b, b2), (a, b2, a2), (b, a, a2), (b, a2, b2)]  # (both faces)
        idx = np.vstack([idx, np.array(tris, np.int32)])
        arrays = (("positions", np.vstack([pos, pos[add] + inward * SKIRT]).astype(np.float32)),
                  ("uvs", np.vstack([uv, uv[add]])), ("normals", np.vstack([nrm, nrm[add]])),
                  ("tangents", np.vstack([tan, tan[add]])), ("bones", np.vstack([bones, bones[add]])),
                  ("weights", np.vstack([weights, weights[add]])))
        for key, arr in arrays:
            data = np.ascontiguousarray(arr).tobytes()
            while len(blob) % 4:
                blob.append(0)
            e[key] = [len(blob), len(data)]
            blob.extend(data)
        e["count"] = len(pos) + len(add)
        print("  skirts on %d open edges round the forearms" % len(edges))
    data = idx.astype(np.int32).tobytes()
    while len(blob) % 4:
        blob.append(0)
    e["indices"] = [len(blob), len(data)]
    blob.extend(data)


def uv_islands(n, idx):
    """Each vertex's texture island (triangles sharing vertices)."""
    parent = np.arange(n)

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for tri in idx:
        ra, rb, rc = find(tri[0]), find(tri[1]), find(tri[2])
        parent[rb] = ra
        parent[find(rc)] = ra
    return np.array([find(k) for k in range(n)])


def roll_down(pos, orig, c, d, lo, hi, w, islands, prof, on):
    """A rolled sleeve's forearm. The forearm proper (the texture island that
    runs on to the wrist) starts under the roll; the roll's lower half lies
    over it. That half goes just inside the forearm, and the rest of the
    arm above keeps to one smooth taper down to it, so nothing stands proud
    and the two skins don't cut through each other."""
    ft = ((pos - c) @ d - lo) / (hi - lo)
    rad = lambda q: (q - c) - np.outer((q - c) @ d, d)  # noqa: E731
    arm = w > 0.6
    # The forearm proper: an island this person already had bare (not under
    # the new skin) running down toward the wrist; the one starting highest.
    best = None
    for k in np.unique(islands[arm]):
        m = arm & (islands == k)
        if on[m].mean() < 0.5 and ft[m].max() > 0.45 and (best is None or ft[m].min() < best[0]):
            best = (ft[m].min(), k)
    if best is None:
        return None
    proper = arm & (islands == best[1])
    f_top = ft[proper].min()
    # The roll's vertices on the forearm proper's own seams (twins: the same
    # place, another island) go with it, not tucked in: the weld keeps the
    # twin that moved furthest, which drew the forearm's top in under the
    # roll and left a step round the arm below.
    key = np.round(orig / 1e-5).astype(np.int64)
    kv = key[:, 0] * 73856093 ^ key[:, 1] * 19349663 ^ key[:, 2] * 83492791
    twin = np.isin(kv, kv[proper]) & ~proper
    over = arm & ~proper & ~twin & (ft > f_top + 0.01)
    if not over.any():
        return None
    # Its radius read below the roll (under it, where it was tucked in, it is
    # narrower: read there, the lip was drawn in under the forearm below and
    # stood as a step, a line round the arm).
    near = proper & (ft >= f_top + 0.15) & (ft < f_top + 0.3)
    if near.sum() < 4:
        near = proper & (ft < f_top + 0.15)
    r_top = np.median(np.linalg.norm(rad(pos[near]), axis=1))
    kd = lambda f: np.interp(np.clip(f, 0, 0.999) * len(prof), np.arange(len(prof)) + 0.5, prof)  # noqa: E731
    cap = lambda f: r_top * np.maximum(kd(f) / max(kd(f_top), 1e-4), 1.0)  # noqa: E731
    above = arm & ~proper & ~over
    # The taper: straight from the (thinned) arm just below the elbow down
    # to the forearm proper.
    top_ring = above & (ft < 0.05)
    if top_ring.sum() >= 4:
        r_elb = np.median(np.linalg.norm(rad(pos[top_ring]), axis=1))
        cap = lambda f: r_elb + (r_top - r_elb) * np.clip(f / max(f_top, 1e-3), 0, 1)  # noqa: E731
    # One cross-section for all of it: the forearm proper's own top ring,
    # round the axis (the roll's folds and lips all laid on one surface).
    e1 = np.cross(d, [0.0, 1.0, 0.0] if abs(d[1]) < 0.9 else [1.0, 0.0, 0.0])
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(d, e1)
    ang = lambda q: np.arctan2(rad(q) @ e2, rad(q) @ e1)  # noqa: E731
    na = 16
    ring = proper & (ft < f_top + 0.1)
    ra = np.linalg.norm(rad(pos[ring]), axis=1)
    ab = ((ang(pos[ring]) + np.pi) / (2 * np.pi) * na).astype(int) % na
    shape = np.array([np.median(ra[ab == j]) if np.any(ab == j) else np.nan for j in range(na)])
    good = ~np.isnan(shape)
    shape = np.interp(np.arange(na), np.flatnonzero(good), shape[good], period=na)
    shape /= np.median(shape)
    def shape_at(q):
        x = (ang(q) + np.pi) / (2 * np.pi) * na - 0.5
        return np.interp(x, np.arange(na), shape, period=na)
    # (and the forearm proper's own top, which carried the roll's lip)
    lip = proper & (ft < f_top + 0.12)
    for sel_, scale, fade_in in ((above, 1.0, True), (lip, 1.0, False), (over, 0.85, False)):
        k = np.flatnonzero(sel_)
        if not len(k):
            continue
        radial = rad(pos[k])
        r = np.maximum(np.linalg.norm(radial, axis=1), 1e-4)
        want = scale * cap(ft[k]) * shape_at(pos[k]) / r
        fade = np.clip((ft[k] - 0.0) / 0.06, 0, 1) if fade_in else 1.0
        sc = 1.0 + fade * (want - 1.0)
        pos[k] = c + np.outer((pos[k] - c) @ d, d) + radial * sc[:, None]
    if twin.any():
        src = {int(v): i for i, v in zip(np.flatnonzero(proper), kv[proper])}
        t_idx = np.flatnonzero(twin)
        pos[t_idx] = pos[[src[int(v)] for v in kv[t_idx]]]
    return over, twin


def renormal(blob, e, pos, orig, idx, group, also):
    """Fresh normals (and tangents squared to them) on the vertices that
    moved: a rolled cuff's lip kept its downward normals on the new straight
    forearm and drew as a black band."""
    nrm = np.frombuffer(span(blob, e["normals"]), np.float16).reshape(-1, 3).astype(np.float32)
    tan = np.frombuffer(span(blob, e["tangents"]), np.float16).reshape(-1, 4).astype(np.float32)
    a, b, c = pos[idx[:, 0]], pos[idx[:, 1]], pos[idx[:, 2]]
    fn = np.cross(b - a, c - a)  # area-weighted
    acc = np.zeros((group.max() + 1, 3))
    for k in range(3):
        np.add.at(acc, group[idx[:, k]], fn)
    fresh = acc[group]
    fresh /= np.maximum(np.linalg.norm(fresh, axis=1, keepdims=True), 1e-12)
    # The winding's sense, from the vertices that did not move.
    still = np.linalg.norm(pos - orig, axis=1) < 1e-7
    if np.sum(np.einsum("ij,ij->i", fresh[still], nrm[still])) < 0:
        fresh = -fresh
    moved = ~still
    # And their neighbours (a lip vertex left in place still faced down).
    touch = np.zeros(len(pos), bool)
    hit = moved[idx].any(1)
    touch[idx[hit].reshape(-1)] = True
    moved = touch | also
    nrm[moved] = fresh[moved]
    t = tan[moved, :3]
    t -= nrm[moved] * np.einsum("ij,ij->i", t, nrm[moved])[:, None]
    tan[moved, :3] = t / np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-12)
    for key, arr in (("normals", nrm), ("tangents", tan)):
        data = arr.astype(np.float16).tobytes()
        while len(blob) % 4:
            blob.append(0)
        e[key] = [len(blob), len(data)]
        blob.extend(data)


def close_collar(info, blob, who, out, size):
    """Closes an open collar. The V itself is a hole in the shirt; what shows
    through it is the top underneath (its own island in the texture). That
    island is repainted with plain cloth from the shirt's front panel, so
    the shirt reads as buttoned to the neck."""
    mat = info["materials"]["RB_%s_body" % who]
    reg = np.asarray(image(info, blob, mat["regions"]).convert("RGB").resize((size, size), Image.NEAREST))
    shirt = reg[..., 0] > 127
    e, pos, uv, idx, bones, weights = mesh(info, blob, who)
    names = info["bones"]
    torso = np.isin(bones[:, 0], [names.index(b) for b in ("spine_02", "spine_03", "neck_01")])
    place, got = raster(uv, idx, np.column_stack([pos, torso.astype(np.float32)]), size)
    lab_img, n = ndimage.label(got)
    body = np.argmax(ndimage.sum(got & shirt, lab_img, range(1, n + 1))) + 1
    # The undershirt: a torso island apart from the shirt, mostly not shirt.
    best, under = 0, np.zeros_like(got)
    for k in range(1, n + 1):
        isl = lab_img == k
        cnt = isl.sum()
        if k == body or cnt < size * size * 0.002:
            continue
        if place[..., 3][isl].mean() < 0.5 or shirt[isl].mean() > 0.5:
            continue
        if cnt > best:
            best, under = cnt, isl
    if not under.any():
        return out, np.zeros((size, size), bool)
    under = ndimage.binary_dilation(under, iterations=4)
    ys, xs = np.nonzero(under)
    h, w = ys.max() - ys.min() + 1, xs.max() - xs.min() + 1
    # A plain patch: the shirt's front panel beside the button line.
    bys, bxs = np.nonzero((lab_img == body) & shirt)
    cy = int(np.median(bys))
    cx = int(bxs.min() + 0.3 * (bxs.max() - bxs.min()))
    oy, ox = cy - h // 2 - ys.min(), cx - w // 2 - xs.min()
    res = out.copy()
    res[ys, xs] = out[np.clip(ys + oy, 0, size - 1), np.clip(xs + ox, 0, size - 1)]
    return res, under


if __name__ == "__main__":
    main()
