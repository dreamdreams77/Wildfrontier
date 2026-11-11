class_name CameraRig
extends Node3D
# Third-person 3/4 camera: smooth follow, orbit (yaw/pitch), zoom, terrain clearance.

var cam: Camera3D
var world: ReserveWorld
var target: Node3D
var yaw := 0.0
var pitch := 0.55
var dist := 9.5
var dist_now := 9.5
var focus := Vector3.ZERO

func _init() -> void:
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.near = 0.15
	cam.far = 400.0
	cam.current = true
	add_child(cam)

func snap() -> void:
	focus = target.global_position + Vector3(0, 1.3, 0)
	dist_now = dist
	_apply(0.0)

func orbit(d: Vector2) -> void:
	yaw -= d.x * 0.006
	pitch = clampf(pitch + d.y * 0.005, 0.2, 1.25)

func zoom_by(a: float) -> void:
	dist = clampf(dist + a, 4.5, 18.0)

func update(dt: float) -> void:
	_apply(dt)

func _apply(dt: float) -> void:
	var goal := target.global_position + Vector3(0, 1.3, 0)
	focus = goal if dt <= 0.0 else focus.lerp(goal, 1.0 - exp(-9.0 * dt))
	dist_now = dist if dt <= 0.0 else lerpf(dist_now, dist, 1.0 - exp(-6.0 * dt))
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(pitch) * cos(yaw)) * dist_now
	var p := focus + off
	# keep the camera and the line to the ranger out of the terrain
	var lift := 0.0
	for t in [1.0, 0.75, 0.5]:
		var q: Vector3 = focus.lerp(p, t)
		var need: float = world.height_at(q.x, q.z) + (0.9 if t == 1.0 else 0.5) - q.y
		if need > 0.0:
			lift = maxf(lift, need / t)
	p.y += lift
	cam.global_position = p
	cam.look_at(focus + Vector3(0, 0.0, 0), Vector3.UP)
