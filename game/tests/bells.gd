extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/bells.gd

const MEADOW = preload("res://meadow/Meadow.tscn")
const Bell = preload("res://bell/bell.gd")
const Player = preload("res://pip/player.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func step(count: int) -> void:
	for i in count:
		await process_frame

func gray(bell: Bell) -> bool:
	return bell.card.get_instance_shader_parameter(&"grayed_out") == true

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	var level = MEADOW.instantiate()
	root.add_child(level)
	var player: Player = level.pip
	player.enter_world(Player.FELIDAY_WORLD)
	var mill = level.get_node("Windmill")
	await step(4)
	check(not level.has_node("Bells"), "No hub bells")
	mill._swap()
	await step(4)
	var bells = mill.room.get_node("Bells")
	var silver: Bell = bells.find_child("Silver01")
	var gold: Bell = bells.find_child("Gold01")
	var count: Label = bells.get_node("HUD/Counter/Count")
	var icon: TextureRect = bells.get_node("HUD/Counter/Icon")
	check(not gray(silver) and gray(gold) and count.text == "0" and not count.is_visible_in_tree(), "Start as Pip")
	check(silver.card.material_override.get_shader_parameter("frames") == preload("res://bell/Silver.png")
			and gold.card.material_override.get_shader_parameter("frames") == preload("res://bell/Gold.png"),
			"Distinct metal finishes")
	player.reset_at(gold.global_position)
	await step(6)
	check(gold.visible and gold.monitoring and count.text == "0" and not count.is_visible_in_tree(), "Pip passes through gold")
	player.hero = Player.Hero.FELIDAY
	await step(25)
	check(gray(silver) and not gold.visible and count.text == "1" and count.is_visible_in_tree(), "Switch inside gold")
	check(icon.texture.atlas == preload("res://bell/Gold.png"), "Show gold counter")
	player.reset_at(silver.global_position)
	await step(6)
	check(silver.visible and silver.monitoring, "Feliday passes through silver")
	player.hero = Player.Hero.PIP
	await step(25)
	check(not silver.visible and not silver.monitoring and count.text == "1", "Collect silver once")
	player.reset_at(Vector3.DOWN * 3.0)
	await step(6)
	check(count.text == "1" and not silver.visible, "Keep silver after a fall")
	mill._swap()
	await step(4)
	mill._swap()
	await step(4)
	bells = mill.room.get_node("Bells")
	check(not bells.find_child("Silver01") and not bells.find_child("Gold01")
			and bells.get_node("HUD/Counter/Count").text == "1", "Keep progress on re-entry")
	check(not bells.get_node("HUD/Counter").visible, "Re-entry does not reveal the count")
	level.restart()
	await step(4)
	mill._swap()
	await step(4)
	bells = mill.room.get_node("Bells")
	check(bells.find_child("Silver01") and bells.find_child("Gold01")
			and bells.get_node("HUD/Counter/Count").text == "0", "Rearm on full restart")
	print("Bell failures ", failures)
	quit(1 if failures else 0)
