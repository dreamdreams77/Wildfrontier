class_name AnimalFactory
# STUB (wildlife agent replaces)
static func create(k: String, _opts: Dictionary = {}) -> Animal:
	var a := Animal.new(); a.kind = k
	var m := MeshInstance3D.new(); m.mesh = Loft.blob(.4, .3, .6, Pal.CLAY, Pal.CREAM); m.position.y = .4; m.material_override = Clay.mat(); a.add_child(m)
	return a
