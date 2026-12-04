# Real-course detection benchmark

Measures how well `CourseDetector` finds greens, bunkers and fairways, on
courses whose OpenStreetMap mapping is complete: the mapped shapes are taken
out, `CourseGuesser.fill` runs, and what it finds is scored against the map.
Dev tool only: the fetched data stays in `/tmp/bench` and is never committed.

```bash
export GODOT=/path/to/godot          # Godot 4.4
tools/realcourse_bench/bench_all.sh  # fetch the courses in bench_list.txt and their close-ups
$GODOT --headless --path game -s $PWD/tools/realcourse_bench/bench_eval.gd            # all
$GODOT --headless --path game -s $PWD/tools/realcourse_bench/bench_eval.gd -- crans   # one
$GODOT --headless --path game -s $PWD/tools/realcourse_bench/bench_view.gd -- crans 0 # picture
```

`bench_eval.gd` prints, per course and in total:

- greens: mapped greens holding a pin, how many were found, how many overlap
  the mapped green by 60% or more ("good"), the mean overlap (intersection
  over union), and "wrong" (overlap under 20%);
- sand: mapped bunkers within 45 m of a pin, bunkers found, found ones on a
  mapped bunker ("hit") or not ("false"), and mapped bunkers found;
- fairways: par 4 and 5 holes, fairways found, the mean share of a found
  fairway on a mapped one, and "bad" (under half).

`bench_lengths.gd -- <slug>` prints each hole's length in yards, to check against the
club's scorecard. `NODETAIL=1` leaves out the close-ups and `NOPHOTO=1` the course photo.
`bench_view.gd` draws six holes: mapped shapes on the left, found ones on
the right (`/tmp/bench/view_<slug>_<first hole>.png`). The fetch scripts
need network access to Nominatim, the OSM API and the photo services.

## End to end

`e2e.sh slug "search words"` builds a course exactly as the game does
(search, map, ground, lidar, photos, land) and audits it with
`e2e_audit.gd`: each hole's tee and pin surfaces, the green's slope at the
pin, par against length, trees on the line of play and the reach check the
built-in courses get in CI (`game/tests/reach_tests.gd`), plus the longest
frame gap during the build. Run it on a spread of clubs (big, small,
several courses, no lidar, coast, mountain) after any builder change; see
docs/real-courses.md for the list used in Nov 2026.

`look_export.gd` + `look_check.py` (run by `e2e.sh`, `LOOK=0` skips):
the built course from above against a satellite picture of the real
place, flagging missing water, fescue drawn mown and missing bunkers, with
`/tmp/rc/look_<slug>_look.png` (picture | game | flags). The picture is
fetched for the check only and cached in /tmp/rc/esri_cache.

Per-hole checks (dev only, read a built `.olc`):

- `hole_check.gd -- <file.olc>`: yards per tee against par, green size,
  fairway width at the landing area, landing slope and blindness, water
  carries from the forward tee, par 3 sight to the pin, holes too close,
  long walks. Prints one line per hole and a FLAGS list.
- `hole_map.gd -- <file.olc> <out.png> [holes]`: top-down map (surfaces,
  hillshade, trees, hole lines) with its corners in `<out>.png.json`.
- `photo_compare.py <out.png>`: that map beside a satellite picture of
  the same box, north up (cached in /tmp/rc/esri_cache, never shipped).
