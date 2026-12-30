extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/meadow.gd

const MEADOW = preload("res://meadow/Meadow.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func step(count: int) -> void:
	for i in count:
		await process_frame

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	var level = MEADOW.instantiate()
	root.add_child(level)
	var pip = level.pip
	await step(3)
	check(level.ground != null and not level.has_node("Runway"), "Imported meadow missing")
	check(pip.is_on_floor() and absf(pip.position.y) < .001, "Spawn must be on the grass")

	# Sample between as well as along the radial seams of the Blender mesh.
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for i in 128:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 128.)
		for radius in [4., 12., 23.9, 24.1]:
			var point: Vector3 = direction * radius
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN, 1)
			var hit := space.intersect_ray(ray)
			if radius < 24.:
				check(not hit.is_empty() and absf(hit.position.y) < .001, "Uneven floor at %s" % point)
			else:
				check(hit.is_empty(), "Invisible floor at %s" % point)

	Input.action_press("right")
	await step(36)
	Input.action_press("jump")
	await step(18)
	Input.action_release("jump")
	var below := Vector3(pip.position.x, 0., pip.position.z)
	check(pip.position.y > .5 and level.camera.is_position_in_frustum(below), "Landing out of view")
	await step(65)
	check(pip.is_on_floor() and pip.position.x > 9., "Run and land past the old course wall")
	# Release the stick just after crossing the bank, then let the water reset take effect.
	for i in 220:
		if pip.position.y < -.1:
			break
		await process_frame
	Input.action_release("right")
	check(pip.position.x >= 24. and pip.position.y < -.1, "Run off the bank")
	await step(60)
	check(pip.is_on_floor() and pip.position.length() < .002, "Return to spawn")
	print("Meadow failures ", failures)
	quit(1 if failures else 0)
