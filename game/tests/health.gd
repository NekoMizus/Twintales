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

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	var level = MEADOW.instantiate()
	root.add_child(level)
	var pip = level.pip
	await step(3)
	check(pip.health == 4 and pip.max_health == 4, "Start with one full capsule")
	check_hearts(level, [4])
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
	print("Health failures ", failures)
	quit(1 if failures else 0)
