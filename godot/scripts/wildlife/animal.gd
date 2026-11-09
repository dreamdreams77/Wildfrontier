class_name Animal
extends Node3D
# STUB base (wildlife agent replaces). Mood: idle|walk|run|graze|rest|injured|alert|eat
var kind := "fawn"
var mood := "idle"
var speed := 0.0
func set_speed(v: float) -> void: speed = v
func face(dir: Vector3) -> void:
	if dir.length() > 0.01: rotation.y = atan2(dir.x, dir.z)
func process_anim(_d: float) -> void: pass
func eye_height() -> float: return 0.6
func bounds_radius() -> float: return 0.5
