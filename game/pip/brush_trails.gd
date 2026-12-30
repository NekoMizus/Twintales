extends MeshInstance3D

# A short ribbon follows each white tip through the strike. Store world positions
# so the lunge doesn't pull the previous samples along with Pip.
const SAMPLES := 6
var _tips := ["Tail05.L", "Tail05.R"]
var _paths: Array[PackedVector3Array] = []
var _ribbons := ImmediateMesh.new()

func _ready() -> void:
	if get_parent().tail_count == 1:
		_tips = ["Tail05.C"]
	for tip in _tips:
		_paths.append(PackedVector3Array())
	mesh = _ribbons
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	material_override = paint

func clear() -> void:
	_ribbons.clear_surfaces()
	for path in _paths:
		path.clear()

func trace(skeleton: Skeleton3D, strength: float, solid_mask: int) -> void:
	_ribbons.clear_surfaces()
	for i in _tips.size():
		var bone := skeleton.find_bone(_tips[i])
		var tip := skeleton.to_global(skeleton.get_bone_global_pose(bone) * (Vector3.UP * 0.13))
		var path: PackedVector3Array = _paths[i]
		# Break the streak where the tip passes behind a wall.
		var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.55, tip, solid_mask)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			path.clear()
			continue
		path.append(tip)
		if path.size() > SAMPLES:
			path.remove_at(0)
		if path.size() < 3:
			continue
		_ribbons.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in path.size():
			var point := to_local(path[j])
			var width := 0.0 if j == path.size() - 1 else strength * j / (SAMPLES - 2)
			var outward := Vector3(point.x, 0, point.z).normalized()
			var edge := (Vector3.UP * 0.068 + outward * 0.038) * width
			_ribbons.surface_set_color(Color(1.0, 1.0, 0.9, width))
			_ribbons.surface_add_vertex(point + edge)
			_ribbons.surface_set_color(Color(1.0, 0.23, 0.025, width))
			_ribbons.surface_add_vertex(point - edge)
		_ribbons.surface_end()
