extends Node3D
# placeholder main scene until the gameplay agent replaces scenes/main.tscn
func _ready() -> void:
	var w := ReserveWorld.new(); add_child(w); w.build()
	var c := Camera3D.new(); c.position = Vector3(0, 6, 14); add_child(c); c.look_at(Vector3(0, 0, 0))
	var r := RangerModel.new(); add_child(r)
	add_child(AnimalFactory.create("fawn")); 
