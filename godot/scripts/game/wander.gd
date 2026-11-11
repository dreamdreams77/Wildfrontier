class_name Wander
extends RefCounted
# Simple steering for a wild animal: idle -> wander near home -> flee from a threat -> drift back home.

signal startled(pos: Vector3)

var animal: Animal
var world: ReserveWorld
var home: Vector3
var radius := 7.0
var flee_dist := 6.0
var walk_speed := 1.1
var run_speed := 5.2
var state := "idle"
var timer := 1.0
var target := Vector3.ZERO
var heading := Vector3.FORWARD
var rng := RandomNumberGenerator.new()
var speed_now := 0.0

func _init(p_animal: Animal, p_world: ReserveWorld, p_home: Vector3, seed_v: int) -> void:
	animal = p_animal
	world = p_world
	home = p_home
	rng.seed = seed_v
	animal.position = Vector3(home.x, p_world.height_at(home.x, home.z), home.z)
	target = home

func update(dt: float, threat: Vector3) -> void:
	var pos := animal.position
	var to_threat := Vector3(threat.x - pos.x, 0, threat.z - pos.z)
	var d := to_threat.length()
	if state != "flee" and d < flee_dist:
		state = "flee"
		timer = 1.2
		startled.emit(pos)
	match state:
		"idle":
			timer -= dt
			animal.mood = "graze" if animal.kind == "rabbit" or rng.randf() < 0.002 else "idle"
			speed_now = 0.0
			if timer <= 0.0:
				var a := rng.randf() * TAU
				target = home + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.0, radius)
				state = "walk"
		"walk":
			animal.mood = "walk"
			var to := Vector3(target.x - pos.x, 0, target.z - pos.z)
			if to.length() < 0.6:
				state = "idle"
				timer = rng.randf_range(2.5, 6.0)
				speed_now = 0.0
			else:
				heading = to.normalized()
				speed_now = walk_speed
		"flee":
			animal.mood = "run"
			var away := -to_threat.normalized() if d > 0.05 else heading
			var to_home := Vector3(home.x - pos.x, 0, home.z - pos.z)
			if to_home.length() > radius * 2.0:
				away = (away + to_home.normalized() * 1.2).normalized()
			heading = heading.slerp(away, clampf(dt * 8.0, 0.0, 1.0)) if heading.length() > 0.1 else away
			speed_now = run_speed
			timer -= dt
			if d > flee_dist + 4.0 and timer <= 0.0:
				state = "idle"
				timer = 2.0
				target = home
				speed_now = 0.0
	if speed_now > 0.0:
		var step := heading * speed_now * dt
		var np := pos + step
		if world.water_at(np.x, np.z) or not world.spawn.bounds.grow(-2.0).has_point(Vector2(np.x, np.z)):
			heading = heading.rotated(Vector3.UP, 1.1)
			np = pos
			if state == "walk":
				state = "idle"
				timer = 1.0
		animal.position = Vector3(np.x, world.height_at(np.x, np.z), np.z)
		animal.face(heading)
	else:
		animal.position.y = world.height_at(pos.x, pos.z)
	animal.set_speed(speed_now)
