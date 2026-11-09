class_name ReserveWorld
extends Node3D
# STUB (environment agent replaces this file).
signal world_ready
var spawn := {
	"ranger": Vector3(0, 0, 8), "hut": Vector3(-10, 0, 6), "pen": Vector3(-12, 0, 2), "clearing": Vector3(14, 0, -14),
	"clues": [Vector3(-2, 0, 0), Vector3(5, 0, -7), Vector3(10, 0, -11)], "fox": Vector3(8, 0, 6), "rabbit": Vector3(-4, 0, 12),
	"bounds": Rect2(-40, -40, 80, 80)}
func build(_seed: int = 7) -> void:
	var m := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(120, 120); m.mesh = p
	var mt := StandardMaterial3D.new(); mt.albedo_color = Pal.MOSS; m.material_override = mt; add_child(m)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 45, 0); l.shadow_enabled = true; add_child(l)
	world_ready.emit()
func height_at(_x: float, _z: float) -> float: return 0.0
func water_at(_x: float, _z: float) -> bool: return false
func set_time_of_day(_h: float) -> void: pass
func set_weather(_w: String) -> void: pass
