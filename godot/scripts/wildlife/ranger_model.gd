class_name RangerModel
extends Node3D
# STUB (wildlife agent replaces)
func _init() -> void:
	var m := MeshInstance3D.new(); m.mesh = Loft.build([{"p": Vector3(0, 0, 0), "rx": .25, "ry": .2, "c": Pal.BARK}, {"p": Vector3(0, 1.7, 0), "rx": .25, "ry": .2, "c": Pal.CREAM}], 10, Vector3.FORWARD)
	m.material_override = Clay.mat(); add_child(m)
func set_speed(_v: float) -> void: pass
func set_carrying(_b: bool) -> void: pass
func kneel(_b: bool) -> void: pass
func process_anim(_d: float) -> void: pass
