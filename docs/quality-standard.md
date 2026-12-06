# The quality standard

One hole, finished to the bar, then the same rules rolled out. The bar is
PGA Tour 2K25 for how a scene looks and plays, GSPro for how pretty a
course reads, and real golf photos for what is true. Every graphics, sound
or camera change is checked against this page before it merges.

## The reference hole

Kettle Hollow hole 2 (the built-in course, tools/homecourse), the Mixamo
golfer (Man 1), the Photoreal look on desktop Forward+, afternoon light,
wind seed 20031. Six fixed views, set by the hole's tee and pin so every
machine sees the same frame (`LookCheck.VIEWS`):

| View | What it shows | What to look for at full size |
|---|---|---|
| tee | the Broadcast aim view | tee turf grain and stripes, tee markers, the golfer's clothes, shadow edges, the gallery |
| down | eye height 6 m behind the tee, down the hole | the corridor: tree lines, mid-ground, sky, haze |
| fairway | 150 m out, 1.6 m up, looking down the line | turf at 2 to 30 m: no tiling, no blotches, rough tufts melt in |
| green | 25 m short of the pin | the green, collar and approach, the flag, the crowd round the green |
| trees | the tree line 40 m to the side | leaf size at every level of detail, crown light and shade, trunks, the woodland floor |
| golfer | 3.5 m in front of the golfer at address | face, clothes, hands and grip, club and ball, bag |

How to take them:

- **On a real machine:** Pause > Look check, or F9 in a round, while
  aiming. The desktop saves each view, a sheet of all six and a device note
  (renderer, GPU, look, resolution, frame rate) to the user folder's
  `look_check/`. A browser downloads one sheet. Send the sheet.
- **In the cloud:** `tests/hole_audit.gd` runs the same code:

```
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
  godot --path game --rendering-method forward_plus --rendering-driver vulkan \
  --resolution 1920x1080 -s res://tests/hole_audit.gd -- /tmp/audit 2 photoreal
```

  Lavapipe is a real Vulkan rasteriser running our real shaders, so the
  frames match a desktop GPU's apart from speed (about 2 fps, which is why
  each view waits `LookCheck.SETTLE_FRAMES` frames before it is taken).
  Install `mesa-vulkan-drivers` first, run `tools/fetch_free_assets.py`
  and `godot --headless --path game --import` (again after adding a new
  `class_name`, or every script that uses it fails to load and the ground
  renders black). Use `--rendering-method gl_compatibility` for the
  browser's renderer.

## The reference shots

The 16 official 2K25 Steam screenshots (store API, app 2385530) download
in the container. They are private reference only: never commit them or
put them in a release. Real course photos (Geograph, Wikimedia Commons)
are the ground truth for colour; see colour-grade.md.

## How a change is checked

1. Render the six views before and after (the same build, the same seed).
2. Look at each view at full size, then crop the parts the change touches
   at 1:1 (960x540 crops). Shrunk frames hide seams, stripes, blocks and
   halos; that is how the owner kept finding them first.
3. Lay the after crop beside the matching 2K25 crop and say, in one line
   each, what is still different.
4. Measure where a number exists (below). A change that moves a measured
   value away from its target needs a reason in the PR.
5. Every fix is a rule that holds on every course, never a special case
   for this hole.

## Measured targets

Sunlit turf and sky, mean sRGB of a patch in the Photoreal afternoon:

| Region | 2K25 | Real photos (Lab) | Ours, 2026-12-05 |
|---|---|---|---|
| Tee, sunlit | 137 / 147 / 91 (saturation 0.38) | 56 / -16 / 31 | 135 / 148 / 87 (saturation 0.42; was 126 / 148 / 67, 0.55) |
| Fairway, sunlit | 95 / 111 / 66 | | |
| Sky, upper third | 152 / 179 / 196 | 75 / -2 / -27 | 165 / 200 / 232 |

Our turf was about 45% more saturated and yellower than both 2K25 and real
photos (b* 42 against 30). On 2026-12-05 the owner chose to match them:
`turf_tone.gdshaderinc` keeps 0.45 of the turf's saturation (was 0.62) and
holds its hue. Only the turf changes; the frame's grade stays as it is (he
turned down a whole-frame photo grade on 2026-11-24).

Real albedos (linear, the scans are scaled to these, `albedo_scale` in the
pack manifests):

| Surface | Albedo |
|---|---|
| New asphalt | 0.05 to 0.10 |
| Weathered asphalt | 0.10 to 0.18 |
| Aged concrete path | 0.25 to 0.35 |
| Mown turf | 0.08 to 0.15 |
| Bunker sand | 0.30 to 0.45 |
| White cloth | at most 0.8 (GolferSurface.WHITEST) |

## Art direction: one language

Scans, Rocketbox people, Megascans, Poly Haven and procedural pieces come
from different sources; they look like one place only if they follow the
same rules:

- **Real albedo.** Every scanned surface is brought to the real material's
  brightness (table above), not left as shot. A bright scan reads as a
  white slab in the sun.
- **Real colour counts.** Crowds and anything people wear follow colour
  shares counted off tour photos (`PlayerLook.SPECTATOR_TOPS`,
  `SPECTATOR_BOTTOMS`, `SPECTATOR_CAPS`): white, navy, light blue, grey and
  black first; bright orange, yellow and purple rare. An even draw from a
  palette is a toy box.
- **Clean, pressed clothes.** Light cloth keeps its folds from the normal
  map and the light, not from the scan's baked shade, which reads as dirt
  (`golfer_person.gdshader` dye).
- **Real size at every distance.** A level of detail may drop leaves, not
  magnify them: lite tree cards repeat their leaf cluster so leaves keep
  their size (`ScannedTree.build`, `tree_leaves.gdshader`).
- **Far detail melts in.** Small 3D detail (rough tufts, plants) takes the
  ground's tone and light before it gets small enough to read as a block.
- **One light.** Sun, sky and fill come from Scenery for everything,
  people included; no object gets its own light rig.
- **No haze.** The owner called the volumetric haze cheap (2026-11-24).
- **Long grass keeps its clumps far off.** Uncut grass is tussocks a metre
  or two across and wind-laid swathes, and those stay visible long after
  single blades are gone. The ground under deep rough (and, more calmly,
  plain rough) carries that texture past 40 m, and the far fescue tufts take
  the same tone at their roots, so tufts and ground never part into dots
  (`long_grass.gdshaderinc`, used by `terrain.gdshader` and
  `fescue.gdshader`). Before, a hill of deep rough drew the same with or
  without its fescue: smooth felt.
- **Open ground is never an empty lawn.** Deep rough well clear of play
  grows scrub stands (bramble, broom, bracken: `FescueField` SCRUB_*), as
  real out-of-play hillsides do. Only where the ground is deep rough for
  8 m all round, so they never crowd the edge of play.
- **Every crown has a sunlit and a shaded side at every distance.** A tree
  past its own shadow's reach (the lite level from 35 m) is shaded by how
  much crown lies between each leaf and the sun, with lumps so each lobe
  has its own light (`tree_leaves.gdshader` light(), CROWN_*). Without it
  mid-distance crowns lit as flat green brush strokes. High and Ultra use
  the full-size leaf atlas on the desktop.

## Feel

How a shot sounds and moves is half of what makes it premium:

- **Sound stage** (`CourseAudio`, desktop): strikes, the swish and the
  crowd carry a faint 45 ms outdoor slap; anything heard from far off goes
  through an air low-pass; the mix ends in a limiter. The browser stays dry.
- **The swish** (`tools/audio/synth_swing.py`): the club's rush through the
  air, peaking as it reaches the ball, deeper for the driver and sharper
  for a wedge. Played so its peak lands on the strike (meter swings and
  computer golfers) or as the mouse brings the club down.
- **Sound travels.** Bounces and far strikes arrive late by the speed of
  sound and fainter (`SoundBank.heard_from`).
- **Camera:** see `RoundCamera` and `ShotDirector`; the follow camera
  settles low behind the ball after the first bounce.

## Roll-out

`hole_audit.gd` takes a course path as its fifth argument
(`res://assets/courses/red_spire.olc`), so the same views check every
course. Round 5 (2026-12-06) rendered hole 2 of every built-in course in
Forward+ and Kettle Hollow in Compatibility (the browser's renderer), and
fixed what was wrong everywhere rather than per course:

| Course / renderer | Found | Rule now |
|---|---|---|
| Kettle Hollow, Forward+ | hills as felt in every cloud audit | Look check waits for grass and fescue to grow; long grass keeps its clumps |
| Red Spire, Vermilion Ridge | far ranges as smooth painted cones | `landscape.gdshader` ravines and spurs at mountain scale |
| Kettle Hollow, Compatibility | lime crowns, orange fescue blobs | leaf and fescue saturation lowered for Compatibility |
| Glacier Crown, Ember Coast | nothing new at this level | |

Real-course builder courses follow the same shaders (DesignedTerrain);
the builder threads check them against photos of the real course.

## Device test plan

The cloud cannot see an iPhone's Safari or an Intel laptop's driver.
When a change touches looks on a renderer or tier the cloud can't run:

1. The thread says which device and which view it needs.
2. The owner opens the live build (or the desktop app), starts Kettle
   Hollow hole 2, waits at the tee, and presses Pause > Look check.
3. The sheet goes in the project chat; the thread compares it with its
   own render of the same views and look.

Devices to cover: Mac (desktop app, Forward+), iPad Pro (browser,
Natural), iPhone 16 Pro Max (browser, phone tier), and a Windows laptop
with integrated graphics (browser, Edge).

## Open questions for the owner

- Turf colour: decided 2026-12-05, matched to 2K25 and photos (see Measured targets).