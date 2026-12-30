extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/health.gd

const MEADOW = preload("res://meadow/Meadow.tscn")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func step(ticks: int) -> void:
	for i in ticks:
		await process_frame

func check_hearts(level, expected: Array) -> void:
	var hearts := []
	for heart in level.get_node("Health/Hearts").get_children():
		hearts.append(heart.get_instance_shader_parameter(&"hp"))
	check(hearts == expected, "HUD shows %s, expected %s" % [hearts, expected])

func check_centered(level) -> void:
	var hud: Control = level.get_node("Health/Hearts")
	check(hud.get_global_rect().get_center().x == hud.get_viewport_rect().get_center().x,
			"Center the health display as hearts unlock")

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	var level = MEADOW.instantiate()
	root.add_child(level)
	var pip = level.pip
	await step(3)
	check(pip.health == 4 and pip.max_health == 4, "Start with one full capsule")
	check_hearts(level, [4])
	check_centered(level)
	pip.take_damage(0)
	pip.take_damage(-1)
	check(pip.health == 4, "Ignore nonpositive damage")

	# A real bite spends one quarter. A second hit during recoil spends nothing.
	pip.reset_at(level.rat.position + Vector3.BACK * 0.58)
	await step(45)
	check(pip.motion.clip == &"hurt" and pip.health == 3, "Bite removes one HP")
	pip.take_damage(2)
	check_hearts(level, [3])
	pip.unlock_heart()
	check(pip.health == 7 and pip.max_health == 8, "Unlock adds four current and maximum HP")
	check_hearts(level, [4, 3])

	pip.reset_at(Vector3.ZERO)
	await step(3)
	check_centered(level)
	pip.take_damage(5)
	check_hearts(level, [2, 0])
	pip.heal(3)
	check_hearts(level, [4, 1])
	pip.heal(99)
	check_hearts(level, [4, 4])

	level.restart()
	await step(3)
	Input.action_press("jump")
	await step(6)
	Input.action_release("jump")
	pip.take_damage()
	check(not pip.is_on_floor() and pip.health == 8, "Ignore airborne hit")
	await step(65)
	pip.take_damage(99)
	check(pip.health == 0, "Overkill stops at zero")
	check_hearts(level, [0, 0])
	await step(24)
	check(pip.position.length() < 0.01 and pip.health == 8, "Respawn refills unlocked hearts")
	check_hearts(level, [4, 4])
	await check_drops(level)
	print("Health failures ", failures)
	quit(1 if failures else 0)

func check_drops(level) -> void:
	var pip = level.pip
	var rat = level.rat
	rat.take_damage(1)
	await step(24)
	check(not has_group(&"heart_drops"), "Nonlethal hit gives no drop")
	rat.take_damage(99)
	await step(23)
	var drop := get_first_node_in_group(&"heart_drops")
	check(drop != null, "Defeat drops a heart")
	if not drop:
		return
	var pickup: Area3D = drop.get_node("Pickup")
	var card: MeshInstance3D = pickup.get_node("Heart/Card")
	await step(16)
	var peak := pickup.position.y
	await step(25)
	var bounce := pickup.position.y
	await step(10)
	check(peak > bounce and absf(bounce - pickup.position.y - card.get_aabb().size.y * 0.25) < 0.01,
			"Launch and rebound a quarter of the card height")
	check(card.get_instance_shader_parameter(&"grayed_out") == true, "Gray at full HP")
	pip.reset_at(drop.position + Vector3.BACK)
	Input.action_press("forward")
	await step(33)
	Input.action_release("forward")
	check(is_instance_valid(drop) and pip.position.z < drop.position.z - 0.6, "Run through at full HP")
	pip.take_damage(2)
	check(card.get_instance_shader_parameter(&"grayed_out") == false, "Color returns after damage")
	pip.reset_at(drop.position)
	await step(4)
	var hud = level.get_node("Health")
	var first: TextureRect = hud.get_node("Hearts/Heart")
	var second: TextureRect = hud.get_node("Hearts").get_child(1)
	check(pip.health == 7 and not pickup.monitoring, "Grant HP immediately and disable pickup")
	check(card.get_instance_shader_parameter(&"progress") > 0.0 and not drop.get_node("Shadow").visible,
			"Fizzle the billboard without a shadow")
	check_hearts(level, [4, 2])
	await step(13)
	check(not is_instance_valid(drop) and pip.health == 7, "Fizzle ends without a second heal")
	check(hud._pieces.size() == 1 and hud._pieces[0].heart == second and hud._pieces[0].progress > 0.5,
			"A single piece flies to the receiving heart")
	check(is_zero_approx(first.rotation) and not is_zero_approx(second.rotation),
			"Only the receiving heart wiggles during flight")
	await step(9)
	check_hearts(level, [4, 3])
	check(first.scale == Vector2.ONE and second.scale.x > 1.0 and not is_zero_approx(second.rotation),
			"Shake only the receiving icon on arrival")
	await step(18)
	check(hud._pieces.is_empty() and second.scale == Vector2.ONE and is_zero_approx(second.rotation),
			"Return to rest after the shake")
	check_centered(level)

	level.restart()
	rat.heart_hp_given = 2
	rat.take_damage(99)
	await step(80)
	drop = get_first_node_in_group(&"heart_drops")
	pip.reset_at(drop.position)
	await step(3)
	pip.take_damage(5)
	await step(3)
	check(pip.health == 5 and hud._pieces.size() == 2, "Custom healing on an existing overlap")
	check_hearts(level, [3, 0])
	await step(26)
	check_hearts(level, [4, 1])
	check(first.scale.x > 1.0 and second.scale.x > 1.0, "Each affected heart reacts")

	level.restart()
	check(first.scale == Vector2.ONE and second.scale == Vector2.ONE, "Restart stops both shakes")
	await step(3)
	pip.take_damage(2)
	pip.reset_at(Vector3.ZERO)
	await step(3)
	pip.collect_heart(1, pip.global_position)
	await step(6)
	pip.take_damage()
	await step(28)
	check_hearts(level, [4, 2])
	check(hud._pieces.is_empty() and second.scale == Vector2.ONE, "Damage cancels a pending refill")

	pip.collect_heart(5, pip.global_position)
	check(hud._pieces.size() == 2, "Only animate HP actually restored")
	level.restart()
	await step(28)
	check_hearts(level, [4, 4])
	check(hud._pieces.is_empty() and second.scale == Vector2.ONE, "No late feedback after restart")
	check(rat.heart_disappearance_duration == 60.0, "One-minute default lifetime")
	rat.heart_disappearance_duration = 1.0
	rat.take_damage(99)
	await step(78)
	check(has_group(&"heart_drops"), "Keep drop until timeout")
	await step(6)
	check(not has_group(&"heart_drops"), "Remove uncollected drop on timeout")
