extends SceneTree

const COURSE = preload("res://Course.tscn")
const Rat = preload("res://rat/rat.gd")
var level
var pip
var rat: Rat
var home: Vector3
var failures := 0
var hits := []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func step(count := 1) -> void:
	for i in count:
		await process_frame

func start(offset: Vector3) -> void:
	for action in ["attack", "jump", "crouch", "forward"]:
		Input.action_release(action)
	level.restart()
	pip.reset_at(home + offset)
	hits.clear()
	await step(3)

func tap(action: String) -> void:
	Input.action_press(action)
	await step()
	Input.action_release(action)

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	level = COURSE.instantiate()
	if OS.get_cmdline_user_args().size():
		level.get_node("Pip").tail_count = int(OS.get_cmdline_user_args()[0])
	root.add_child(level)
	pip = level.pip
	rat = level.get_node("Rat")
	home = rat.global_position
	pip.attack_hit.connect(func(target, attack, damage):
		check(target == rat, "live rat collider")
		hits.append([attack, damage]))
	var mesh: Mesh = rat.get_node("Model/RatRig/Skeleton3D/Pepper").mesh
	var gait: Animation = rat.get_node("Model/AnimationPlayer").get_animation("scurry")
	check(mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() == 1650, "rat geometry")
	check(gait.loop_mode == Animation.LOOP_LINEAR and absf(gait.length - 16./30.) < .0001, "walk loop")
	var span := AABB(home, Vector3.ZERO)
	for i in 960:
		await step()
		span = span.expand(rat.position)
		check(rat.state == Rat.State.PATROL and absf(rat.position.y) < .005, "safe patrol at spawn")
	check(span.size.x > 2. and span.size.z > 2., "patrol covers both lanes")

	await start(Vector3(0,0,1.8))
	check(rat.state == Rat.State.ALERT, "notice Pip")
	await step(32)
	check(rat.state == Rat.State.CHASE and rat.position.z > home.z + .25, "chase")
	pip.reset_at(Vector3(0,0,2))
	await step(3)
	check(rat.state == Rat.State.PATROL, "leave detection range")
	await start(Vector3(0,0,.58))
	# Face away so a backwards shove would send Pip into Pepper.
	pip.reset_at(home + Vector3(0,0,.58), PI)
	await step(23)
	check(rat.state == Rat.State.WINDUP and pip.motion.clip == "idle", "warn before bite")
	await step(16)
	check(pip.motion.clip == "hurt", "bite triggers recoil")
	await step(24)
	check(rat.state == Rat.State.RECOVER and pip._recoil <= 0., "recovery prevents repeated bites")
	check(pip.position.z > home.z + 1.25, "bite pushes Pip clear of Pepper")

	await start(Vector3(0,0,.76))
	Input.action_press("crouch")
	await step(18)
	await tap("attack")
	await step(26)
	check(hits == [[&"tail_sweep", 1]] and rat.health == 2, "sweep interrupts bite")
	check(rat.position.z < home.z and pip.motion.clip == "tail_sweep", "rat recoils")
	Input.action_release("crouch")
	await step(10)
	var whip_damage: int = pip.tail_whip_damage
	pip.tail_whip_damage = 2
	await tap("attack")
	await step(30)
	check(hits == [[&"tail_sweep", 1], [&"tail_whip", 2]] and rat.health == 0, "whip finishes rat")
	pip.tail_whip_damage = whip_damage
	check(rat.collision_layer == 0, "defeated rat cannot receive further attacks")
	await step(22)
	check(not rat.visible, "defeat animation ends")
	var drop := get_first_node_in_group(&"heart_drops")
	check(drop != null and drop.position.is_equal_approx(rat.position), "drop at end of knockback")
	pip.reset_at(home)
	await step(ceili(rat.respawn_delay * 60.0))
	check(not rat.visible, "do not respawn on Pip")
	pip.reset_at(Vector3.ZERO)
	await step(3)
	check(rat.health == rat.max_health and rat.visible and rat.collision_layer == 8, "respawn")
	check(is_instance_valid(drop) and get_node_count_in_group(&"heart_drops") == 1, "keep one drop across respawn")
	rat.take_damage(10)
	await tap("reset")
	check(rat.state == Rat.State.PATROL and rat.health == rat.max_health and rat.visible, "reset")
	await step()
	check(not is_instance_valid(drop), "restart removes old drops")

	# Keep Pepper still during each approach until Pip comes within biting range.
	rat.patrol = PackedVector3Array()
	rat.detection_radius = .5
	# Only the opening snap of a low kick is close enough to reach Pepper.
	await start(Vector3(.18, 0, .45))
	await tap("jump")
	await tap("attack")
	await step(31)
	check(hits == [[&"air_kick", 1]] and rat.health == 2, "air kick hits Pepper once")

	# Approach at course speed so Pip passes Pepper during the strike.
	for move in [&"tail_sweep", &"tail_whip"]:
		await start(Vector3(0,0,4))
		Input.action_press("forward")
		await step(30)
		if move == &"tail_sweep":
			Input.action_press("crouch")
		await tap("attack")
		Input.action_release("crouch")
		await step(33)
		check(hits == [[move, 1]] and rat.health == 2, move + " hits Pepper once")
		check(pip.position.z < rat.position.z and pip.motion.clip == "run", "keep running past Pepper")

	for roll in [false, true]:
		await start(Vector3(0,0,6.85 if roll else 5.85))
		Input.action_press("forward")
		await step(20)
		Input.action_press("crouch")
		await tap("jump")
		Input.action_release("crouch")
		await step(52)
		print("Dive path ", hits)
		check(hits == ([[&"roll", 1]] if roll else [[&"dive", 2]]), "single dive or roll hit")
		check(rat.health == (2 if roll else 1), "rat health after dive")
		pip.take_damage()
		await step()
		check(pip.motion.clip == "roll", "roll immunity")
	await start(Vector3(0,0,.88))
	await tap("jump")
	await step(20)
	await tap("crouch")
	await step(40)
	check(hits == [[&"ground_pound", 2]] and rat.health == 1, "ground pound reaches rat")

	# Same horizontal distance as a clear approach, but across the solid wall.
	rat.detection_radius = 2.4
	await start(Vector3(0,0,3))
	rat.position = Vector3(1.25, 0, -2)
	rat.reset_physics_interpolation()
	pip.reset_at(Vector3(2.4, -1.08, -2))
	await step(60)
	check(rat.state == Rat.State.PATROL, "wall blocks detection")

	await start(Vector3(0,0,3))
	rat.patrol = PackedVector3Array([Vector3(-2,0,0), Vector3.ZERO])
	await step(180)
	check(rat.position.x > -1.8 and rat.is_on_floor(), "turn at edge")
	print("Rat failures ", failures)
	quit(1 if failures else 0)
