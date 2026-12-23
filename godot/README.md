# Wild Frontier: Godot visual prototype

A separate prototype of the woodland rescue slice in Godot 4.3 (GL Compatibility renderer). The Three.js game in the repo root is untouched.
Everything is generated in code (no external art assets, so no third-party licences; see `assets/CREDITS.md`).

## Run
1. Install Godot **4.3-stable** (standard build).
2. `godot --path godot` (WASD move, mouse-drag orbit, scroll zoom, E interact, F secondary). Touch: left stick, right action button, drag to orbit, pinch to zoom (`-- --mobile` forces the touch layout).
3. Tests: `godot --headless --path godot -s tests/rescue_test.gd`.
4. Screenshots under xvfb: `GODOT=<binary> godot/tests/shoot.sh out.png 60 1280x720 --autoplay --phase=found` (phases: start tracking found carry rehab release summary). Software GL is slow; autoplay runs extra simulation steps per frame.

## Slice
One explorable reserve (terrain, three tree species, wind grass, creek with bridge, pond, sky and time of day, ranger hut, rehab pen), a modelled ranger, fawn / fox / rabbit / owl with procedural animation and expressive faces, and the full rescue loop: radio call, clue trail, find, assess, stabilise, carry, rehab, release, summary.

## Compared with the Three.js version
Better: sculpted animals with real faces, richer vegetation, water, lighting and sky, a themed HUD and a smoother touch layout. Missing: sanctuary management, breeding, staff, events, saves, audio, other species. Frame cost is high on software GL (about 400k triangles); real GPU performance is unmeasured.
