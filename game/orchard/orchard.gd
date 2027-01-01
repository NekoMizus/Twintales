extends Node3D

const PAINT = [
	preload("res://meadow/grass.tres"),
	preload("res://orchard/harvest.tres"),
	preload("res://orchard/foliage.tres"),
]

func _ready() -> void:
	$Landscape/Downs/StaticBody3D.add_to_group(&"slide_terrain")
	# The invisible fence catches high flights. Leave the camera free to orbit.
	$Landscape/Boundary.collision_layer = 4
	for hedge: StaticBody3D in $Landscape.find_children("Hedge *", "StaticBody3D", false, false):
		hedge.collision_layer = 4
	# One landing uniform update per paint material, shared by all of its meshes.
	var surfaces := {}
	for mesh: MeshInstance3D in $Landscape.find_children("*", "MeshInstance3D", true, false):
		var material := mesh.get_active_material(0) as ShaderMaterial
		if material not in PAINT:
			continue
		if not surfaces.has(material):
			surfaces[material] = material.duplicate()
			mesh.add_to_group(&"landing_surfaces")
		mesh.material_override = surfaces[material]
