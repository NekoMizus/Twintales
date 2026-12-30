extends MeshInstance3D

signal hit(target: CollisionObject3D)

const TARGETS := 8

# Keep the shape owner as well as the collider. A moving hurtbox can be
# offset from its body's pivot, even for a stationary enemy.
class Target:
	var body: CollisionObject3D
	var shape_owner: int

	func _init(collider: CollisionObject3D, shape: int) -> void:
		body = collider
		shape_owner = body.shape_find_owner(shape)

	func alive() -> bool:
		if not is_instance_valid(body) or not body.is_inside_tree() or body.is_queued_for_deletion():
			return false
		if (body.collision_layer & TARGETS) == 0 or not body.has_method("take_damage"):
			return false
		return (("health" not in body or body.health > 0)
				and shape_owner in body.get_shape_owners() and not body.is_shape_owner_disabled(shape_owner))

	func center() -> Vector3:
		return body.to_global(body.shape_owner_get_transform(shape_owner).origin)

static func nearest(pip: CharacterBody3D, reach: float) -> Target:
	var space := pip.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = reach
	query.shape = sphere
	query.transform.origin = pip.global_position
	query.collision_mask = TARGETS
	query.collide_with_areas = true
	var best: Target
	var limit := reach * reach
	for contact in space.intersect_shape(query):
		var candidate := Target.new(contact.collider, contact.shape)
		if not candidate.alive():
			continue
		var center := candidate.center()
		var distance := pip.global_position.distance_squared_to(center)
		if distance > limit:
			continue
		var ray := PhysicsRayQueryParameters3D.create(pip.global_position + Vector3.UP * 0.55,
				center, pip.collision_mask, [candidate.body.get_rid()])
		if space.intersect_ray(ray).is_empty():
			best = candidate
			limit = distance
	return best

var target: Target
var direction: Vector3
var speed: float
var turn_rate: float
var lifetime: float
var _age := 0.0
var _ray := PhysicsRayQueryParameters3D.new()

func launch(pip: CharacterBody3D, lock: Target, point: Vector3) -> void:
	target = lock
	speed = pip.kitsunebi_speed
	turn_rate = deg_to_rad(pip.kitsunebi_turn_rate)
	lifetime = pip.kitsunebi_lifetime
	# A little lift clears the paw before the spirit dives or climbs.
	direction = (pip.model.global_basis.z + Vector3.UP * 1.55 - pip.model.global_basis.x * 0.55).normalized()
	global_position = point
	reset_physics_interpolation()
	# The hand itself may have extended through a thin wall.
	_ray.from = pip.global_position + Vector3.UP * 0.68
	_ray.to = point
	_ray.collision_mask = pip.collision_mask
	_ray.hit_from_inside = true
	if not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		queue_free()
		return
	_ray.collision_mask |= TARGETS
	_ray.collide_with_areas = true

func _physics_process(dt: float) -> void:
	if not target.alive():
		queue_free()
		return
	dt = minf(dt, lifetime - _age)
	_age += dt
	set_instance_shader_parameter("age", _age)
	var offset := target.center() - global_position
	var desired := offset.normalized()
	var travel := speed * dt
	var angle := direction.angle_to(desired)
	if angle > turn_rate * dt:
		# Only brake while turning. A straight final approach needs full
		# speed to catch a fleeing rat, even over the last few centimeters.
		travel = minf(travel, turn_rate * offset.length() * 0.55 * dt)
		var axis := direction.cross(desired).normalized()
		if axis.is_zero_approx():
			axis = direction.cross(Vector3.RIGHT if absf(direction.x) < 0.9 else Vector3.UP).normalized()
		direction = direction.rotated(axis, turn_rate * dt)
	else:
		direction = desired
	_ray.from = global_position
	_ray.to = global_position + direction * minf(travel, offset.length())
	var space := get_world_3d().direct_space_state
	var contact := space.intersect_ray(_ray)
	# Sweep the whole step, passing through other enemies without retargeting.
	while not contact.is_empty():
		if contact.collider == target.body:
			queue_free()
			hit.emit(target.body)
			return
		if contact.collider.collision_layer & _ray.collision_mask & ~TARGETS:
			queue_free()
			return
		_ray.exclude = _ray.exclude + [contact.rid]
		contact = space.intersect_ray(_ray)
	global_position = _ray.to
	if _age >= lifetime:
		queue_free()
