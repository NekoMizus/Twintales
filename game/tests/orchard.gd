extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/orchard.gd

const MEADOW = preload("res://meadow/Meadow.tscn")
var level
var mill
var pip
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func step(n: int) -> void:
	for i in n:
		await process_frame

func place(local: Vector3, yaw := 0.) -> void:
	pip.reset_at(mill.to_global(local), mill.rotation.y + yaw)
	level.yaw = mill.rotation.y + yaw
	await step(4)

func tap(action: StringName) -> void:
	Input.action_press(action)
	await step(1)
	Input.action_release(action)
	await step(1)

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	level = MEADOW.instantiate()
	mill = level.get_node("Windmill")
	pip = level.get_node("Pip")
	pip.tail_count = 3
	root.add_child(level)
	await step(3)

	# Follow the path from the actual Meadow spawn, keeping clear of the den.
	for target in [Vector2(-6, -8), Vector2(-7, -14), Vector2(-9.6, -26)]:
		if not await run_to(target):
			break
	check(mill.to_local(pip.global_position).length() < 4.3, "Reach the mill from spawn")
	var rotor: AnimationPlayer = mill.get_node("Model/AnimationPlayer")
	var turn := rotor.get_animation("mill_turn")
	check(turn.loop_mode == Animation.LOOP_LINEAR and turn.get_track_count() == 1,
			"Independent looping sails")
	check(rotor.get_animation("mill_open").get_track_count() == 1, "Independent hinge")
	await place(Vector3(2.49, 0, 2.45), PI)
	check(not mill.prompt.visible, "Facing away")
	await place(Vector3(2.49, 0, 2.45))
	check(mill.prompt.visible and not mill.panel.visible, "Prompt")
	Input.action_press("attack")
	await step(30)
	Input.action_release("attack")
	check(mill.panel.visible and not mill.prompt.visible and
			mill.panel.get_node("Text").text == "Oinker's Orchard\nCatbells: 0", "Read once")
	check(pip.motion.clip == &"idle" and mill.state == mill.State.CLOSED, "Read without attack or entry")
	await tap("tail_whip")
	check(not mill.panel.visible, "Close with keyboard attack")
	await tap("tail_whip")
	check(mill.panel.visible, "Read with keyboard attack")
	Input.action_press("back")
	await step(19)
	Input.action_release("back")
	check(not mill.panel.visible and not mill.prompt.visible, "Dismiss on departure")
	await place(Vector3(1.5, 0, 4.))
	await tap("attack")
	check(pip.motion.clip == &"tail_whip", "Normal combat away from sign")
	await place(Vector3(-3.6, 0, 2.6))
	Input.action_press("right")
	await step(76)
	Input.action_release("right")
	check(mill.state == mill.State.CLOSED and mill.room == null, "Walk past the door")
	await place(Vector3(0, 0, 3.2))
	Input.action_press("forward")
	await step(23)
	check(not mill.gate.disabled, "Block until the door clears")
	Input.action_release("forward")
	Input.action_press("back")
	await step(60)
	Input.action_release("back")
	await step(110)
	check(mill.room == null and mill.state == mill.State.CLOSED, "Approach and retreat")
	await check_doorway_jump()
	var apple = level.get_node("Apples/Trail/Apple01")
	pip.reset_at(apple.position)
	await step(6)
	var apples = level.get_node("Apples")
	var count: int = apples.collected
	check(count > 0, "Collect before departure")
	pip.health = 3
	for walking in [false, true]:
		await place(Vector3(0, 0, 4.6))
		if walking:
			Input.action_press("walk")
		Input.action_press("forward")
		await step(415 if walking else 138)
		Input.action_release("walk")
		Input.action_release("forward")
		if not mill.room:
			check(false, "Enter at a walk and run")
			break
		var entry: Marker3D = mill.room.get_node("Arrival")
		check(pip.global_position.distance_to(entry.global_position) < .01 and pip.is_on_floor()
				and pip.read_input and not apples.get_node("HUD").visible, "Stable arrival")
		if not walking:
			await step(3)
			await check_paths()
			await check_climbs()
			pip.reset_at(entry.global_position + Vector3.DOWN * 5.)
			await step(20)
			check(pip.global_position.distance_to(entry.global_position) < .01, "Fall returns to orchard")
		Input.action_press("back")
		await step(174)
		Input.action_release("back")
		check(not mill.room and pip.global_position.distance_to(mill.get_node("Outside").global_position)
				< .01 and pip.read_input and pip.is_on_floor(), "Safe return")
		check(apples.get_node("HUD").visible and apples.collected == count and pip.health == 3 and
				pip.tail_count == 3, "Restore Meadow state")
	await place(Vector3(0, 0, 4.6))
	Input.action_press("forward")
	await step(115)
	Input.action_release("forward")
	check(mill.room != null, "Reenter before restart")
	await tap("reset")
	await step(5)
	check(not mill.room and pip.read_input and pip.position.length() < .01 and
			apples.get_node("HUD").visible and apples.collected == 0, "Full restart")
	print("Orchard failures ", failures)
	quit(1 if failures else 0)

func check_doorway_jump() -> void:
	# Jump just off center so Pip slips between the closed gate and the tower.
	await place(Vector3(.24, 1.96, .08))
	check(pip.is_on_floor() and pip.read_input, "Stand on the closed door")
	Input.action_press("forward")
	await tap("jump")
	await step(58)
	Input.action_release("forward")
	check(not pip.is_on_floor() and pip.read_input, "Fall inside without traveling")
	for i in 30:
		if not pip.read_input:
			break
		await process_frame
	var p: Vector3 = mill.to_local(pip.global_position)
	check(not pip.read_input and pip.is_on_floor() and absf(p.y) < .01
			and p.z > mill.threshold.position.z and p.z < 0., "Start travel on the floor short of the threshold")
	await step(30)
	check(mill.room != null and mill.state == mill.State.CLOSED and pip.read_input,
			"Landing inside enters the Orchard through the closed door")
	if mill.room:
		check(pip.global_position.distance_to(mill.room.get_node("Arrival").global_position) < .01,
				"Use the normal Orchard arrival")
		Input.action_press("back")
		await step(174)
		Input.action_release("back")
		check(not mill.room and pip.global_position.distance_to(mill.get_node("Outside").global_position)
				< .01, "Return outside after the doorway jump")

func check_paths() -> void:
	var circuit := [Vector2(0, 38), Vector2(-19, 35), Vector2(-38, 25), Vector2(-57, 12),
			Vector2(-62, -6), Vector2(-53, -23), Vector2(-32, -33), Vector2(-15, -36),
			Vector2(0, -30), Vector2(20, -32), Vector2(45, -28), Vector2(58, -18),
			Vector2(58, 3), Vector2(49, 17), Vector2(28, 30), Vector2(0, 38)]
	var reverse := circuit.duplicate()
	reverse.reverse()
	for target in circuit + reverse.slice(1):
		if not await run_to(target):
			break
	for target in [Vector2(39, 20), Vector2(39, -20), Vector2(45, -28)]:
		if not await run_to(target):
			break

func run_to(target: Vector2) -> bool:
	var t := 0
	var distance := 0.
	while true:
		var p: Vector3 = mill.room.to_local(pip.global_position) if mill.room else pip.global_position
		var delta := target - Vector2(p.x, p.z)
		if t == 0:
			distance = delta.length()
		if delta.length() < .42:
			Input.action_release("forward")
			return true
		if t > distance * 16 + 30:
			check(false, "Blocked at %s en route to %s" % [p, target])
			Input.action_release("forward")
			return false
		level.yaw = atan2(-delta.x, -delta.y)
		Input.action_press("forward")
		t += 1
		await process_frame
		# The spawn-to-mill route crosses the Fire talisman. Hold forward
		# through the one-shot without counting it against travel time.
		if pip.motion.clip == &"talisman_dance":
			await step(roundi(pip.motion.duration(&"talisman_dance") * Engine.physics_ticks_per_second) + 1)
			check(pip.motion.clip != &"talisman_dance", "Resume the route after one dance")
	return false

func check_climbs() -> void:
	var start := Marker3D.new()
	mill.room.add_child(start)
	start.position = Vector3(28, 5.5, 0)
	start.rotation.y = -PI / 2.
	level.arrive_at(start)
	await step(6)
	await run_to(Vector2(50, 0))
	check(pip.position.y >= 5.48, "Cross the fallen log above the ravine")

	# A short tap disarms flight. Each jump starts at rest.
	start.position = Vector3(-5, 12, -32)
	start.rotation.y = 0.
	level.arrive_at(start)
	for i in 12:
		var landing: Vector3 = mill.room.get_node("Landscape/Bough %02d" % i).global_position
		var delta: Vector3 = landing - pip.position
		level.yaw = atan2(-delta.x, -delta.z)
		await step(5)
		Input.action_press("forward")
		await tap("jump")
		await step(24)
		check(level.camera.is_position_in_frustum(landing), "Visible landing %d" % i)
		await step(19)
		Input.action_release("forward")
		await step(22)
		check(pip.is_on_floor() and pip.position.distance_to(landing) < .5, "Bough %d" % i)

	start.position = Vector3(-51, 5.4, 7.76)
	level.arrive_at(start)
	for i in 9:
		await step(10)
		Input.action_press("forward")
		await tap("jump")
		await step(23)
		Input.action_release("forward")
		await step(35)
	check(pip.position.y > 10.2 and pip.is_on_floor(), "Climb the hay bales")
	Input.action_press("jump")
	await step(80)
	check(pip.motion.clip == &"flight" and pip.position.y > 12., "Fly from the haystack")
	Input.action_release("jump")
	await check_banks(start)
	await check_camera(start)
	await check_trees(start)
	await check_wheat(start)
	start.queue_free()

func check_banks(start: Marker3D) -> void:
	start.position = Vector3(39, .25, 6)
	for side in [-1, 1]:
		start.rotation.y = -side * PI / 2.
		for style in ["walk", "run", "scramble"]:
			level.arrive_at(start)
			await step(5)
			Input.action_press("forward")
			if style == "walk":
				Input.action_press("walk")
			var peak := .25
			var slid := false
			var kicked := false
			for i in 320:
				await process_frame
				peak = maxf(peak, pip.position.y)
				slid = slid or pip.motion.clip == &"skid"
				if style != "scramble":
					if slid and pip.position.y < .5:
						break
					continue
				# Tap at the reversal and kick near the apex. Never hold for flight.
				Input.action_release("jump")
				Input.action_release("attack")
				if pip.is_on_floor() and pip.motion.clip == &"skid":
					Input.action_press("jump")
				if pip.motion.clip == &"jump" and pip.velocity.y < 2.:
					Input.action_press("attack")
				kicked = kicked or pip.motion.clip == &"air_kick"
				check(pip.motion.clip != &"flight", "Unpowered bank climb")
				if pip.is_on_floor() and pip.position.y >= 5.49:
					break
			for action in ["forward", "walk", "jump", "attack"]:
				Input.action_release(action)
			check(slid, "Lose traction on bank %d" % side)
			print("Bank %d %s climbed %.2f m" % [side, style, peak - .25])
			match style:
				"walk": check(peak > .5 and peak < 1.5, "Short walk up bank")
				"run": check(absf((peak - .25) / 5.25 - .5) < .1, "Run halfway up bank")
				"scramble": check(kicked and pip.position.y >= 5.49 and pip.is_on_floor(), "Reach rim")
			if style != "scramble":
				check(pip.position.y < .5, "Slide back despite held input")

func check_camera(start: Marker3D) -> void:
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var hill := Vector3(0, 12, -28)
	var grove := Vector3(6, 2.57, 4)
	var routes := {hill: PI, Vector3(47, 5.5, 6): PI/2., Vector3(39, .25, 8): 0., grove: PI}
	for far in [false, true]:
		level.distant = far
		for route: Vector3 in routes:
			start.position = route
			start.rotation.y = routes[route]
			level.arrive_at(start)
			await step(5)
			var heading: float = level.yaw
			var previous: Vector3 = level.camera.position - pip.position
			var max_tilt := 0.
			Input.action_press("forward")
			for i in 195:
				if route == grove and i == 19:
					Input.action_press("jump")
				await process_frame
				var offset: Vector3 = level.camera.position - pip.position
				var sight := PhysicsRayQueryParameters3D.create(level.camera.position, pip.position + Vector3.UP*.16, 1)
				check(space.intersect_ray(sight).is_empty(), "Clear sightline on %s" % route)
				check(level.camera.is_position_in_frustum(pip.position) and
						level.camera.is_position_in_frustum(pip.position + Vector3.UP*1.43), "Keep Pip in frame")
				if route == hill:
					check(pip.is_on_floor() and previous.distance_to(offset) < .35, "Smooth downhill run")
					max_tilt = maxf(max_tilt, level._terrain_pitch)
				if route == grove and pip.motion.clip == &"flight":
					check(previous.distance_to(offset) < 1.5, "Ease under the canopy")
				previous = offset
			Input.action_release("forward")
			Input.action_release("jump")
			check(is_equal_approx(level.yaw, heading), "Preserve chosen yaw")
			if route == hill:
				check(max_tilt > 6. and pip.position.y < 7., "Look down over hill")
	level.distant = false

func check_trees(start: Marker3D) -> void:
	var model: Node3D = mill.room.get_node("Landscape")
	var space := model.get_world_3d().direct_space_state
	var crowns := model.find_children("Crown *", "StaticBody3D", false, false)
	check(crowns.size() == 56, "All apple trees and six giant crown sections")
	var highest := Vector3.ZERO
	var ordinary := Vector3.ZERO
	for body: StaticBody3D in crowns:
		var id := body.name.trim_prefix("Crown ")
		var mesh: MeshInstance3D = model.get_node(id if id.begins_with("Bramley") else "Boughs " + id)
		var top := mesh.get_aabb().end.y
		var cap := Vector3.ZERO
		var count := 0
		for p in mesh.mesh.get_faces():
			if is_equal_approx(p.y, top):
				cap += p
				count += 1
		cap = mesh.to_global(cap / count)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				cap + Vector3.UP*.02, cap - Vector3.UP*.02, 1))
		check(not hit.is_empty() and hit.collider == body and hit.normal.y > .99, "Flat cap " + id)
		if cap.y > highest.y:
			highest = cap
		if id == "00":
			ordinary = cap
	for cap: Vector3 in [ordinary, highest]:
		start.global_position = cap + Vector3.UP * 2.
		level.arrive_at(start)
		await step(60)
		check(pip.is_on_floor() and pip.position.distance_to(cap) < .015, "Land on the leaves")
	var middle := ordinary - Vector3.UP*2.
	for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle + dir*4., middle, 1))
		check(not hit.is_empty() and hit.collider == model.get_node("Crown 00"), "Solid canopy sides")
	var below := middle + Vector3.RIGHT * .8
	var underside := space.intersect_ray(PhysicsRayQueryParameters3D.create(below + Vector3.DOWN*4., below, 1))
	check(not underside.is_empty() and underside.collider == model.get_node("Crown 00"), "Solid underside")

func check_wheat(start: Marker3D) -> void:
	var model: Node3D = mill.room.get_node("Landscape")
	var fields := model.find_children("Grain *", "MeshInstance3D", false, false)
	check(not fields.is_empty(), "Wheat fields present")
	for field: MeshInstance3D in fields:
		var grain := field.get_active_material(0) as ShaderMaterial
		check(grain.get_shader_parameter("wheat") and not grain.get_shader_parameter("foliage"),
				"Standing wheat without a cutaway")
	start.position = Vector3(-30, 2.75, 17)
	start.rotation.y = PI/2.
	level.arrive_at(start)
	await step(5)
	Input.action_press("forward")
	await step(65)
	Input.action_release("forward")
	check(mill.room.to_local(pip.position).x < -35., "Run through wheat")
