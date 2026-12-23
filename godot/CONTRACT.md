# Wild Frontier Godot prototype: module contract (keep these APIs stable)

Godot 4.3, GL Compatibility renderer, GDScript. Run a scene to a PNG: `GODOT=<binary> godot/tools/shot.sh res://scenes/x.tscn out.png 3`
(software GL under xvfb; keep views small, ~1280x720; do not use --headless for screenshots).
Shared helpers (do not rewrite): `Pal` (palette), `Loft` (lofted + blob meshes, vertex colour), `Clay` (materials).

## World (owner: environment)  scripts/world/reserve_world.gd  class_name ReserveWorld (Node3D)
- `build(seed:int=7)`, `height_at(x,z)->float`, `set_time_of_day(hours:float)` (0-24: sun/sky/fog/lanterns), `set_weather(name:String)` ("clear"|"rain")
- `spawn: Dictionary` of Vector3 world positions: `ranger`, `hut`, `pen` (rehab pen centre), `clearing` (injured fawn), `clues` (Array[Vector3], 3, leading from hut area to clearing), `fox`, `rabbit` (wildlife homes), `bounds` (Rect2 of x,z)
- `water_at(x,z)->bool`; `world_ready` signal after build.

## Wildlife (owner: wildlife)  scripts/wildlife/
- `AnimalFactory.create(kind:String, opts:Dictionary={})->Animal` kinds: "fawn", "fox", "rabbit", "owl" (adult "deer" optional). 
- `Animal` (Node3D, class_name Animal): `kind`, `mood` property one of idle|walk|run|graze|rest|injured|alert|eat; `set_speed(v:float)`; `face(dir:Vector3)`; `process_anim(delta)` is called by the owner each frame (or runs itself); `eye_height()->float`; `bounds_radius()->float`. Procedural expressive faces (big glossy eyes, blink, ear flick, tail).
- `RangerModel` (Node3D, class_name RangerModel): `set_speed(v)`, `set_carrying(b)`, `kneel(b)`, `process_anim(delta)`.

## Game (owner: gameplay)  scenes/main.tscn, scripts/game/, scripts/ui/
Main builds ReserveWorld, ranger, animals, camera, HUD, RescueSystem (port of src/rescue.js reduced to: report -> tracking clues -> found -> assess -> stabilise -> transport to pen -> rehab (timer + health) -> release), desktop WASD + mouse orbit, touch joystick + tap, HUD (objective stepper, ranger stats, animal inspect panel with meters/mood/portrait-less text, toasts, context interact button).
