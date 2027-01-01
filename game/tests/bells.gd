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
	var bells = level.get_node("Bells")
	var trail := bells.get_node("Trail") as Node3D
	var silver: Bell = trail.get_node("Silver01")
	var gold: Bell = trail.get_node("Gold01")
	var count: Label = bells.get_node("HUD/Count")
	var icon: TextureRect = bells.get_node("HUD/Icon")
	await step(4)
	check(not gray(silver) and gray(gold) and count.text == "0/3", "Start as Pip")
	check(silver.card.material_override.get_shader_parameter("frames") == preload("res://bell/Silver.png")
			and gold.card.material_override.get_shader_parameter("frames") == preload("res://bell/Gold.png"),
			"Distinct metal finishes")
	player.reset_at(gold.position)
	await step(6)
	check(gold.visible and gold.monitoring and bells.collected == [0, 0], "Pip passes through gold")
	player.reset_at(silver.position)
	await step(25)
	check(not silver.visible and not silver.monitoring and count.text == "1/3", "Collect silver once")
	player.reset_at(Vector3.DOWN * 3.0)
	await step(6)
	check(bells.collected == [1, 0] and not silver.visible, "Keep silver after a fall")

	player.hero = Player.Hero.FELIDAY
	silver = trail.get_node("Silver02")
	check(gray(silver) and not gray(gold) and count.text == "0/3", "Switch ownership and count")
	check(icon.texture.atlas == preload("res://bell/Gold.png"), "Show gold counter")
	player.reset_at(silver.position)
	await step(6)
	check(silver.visible and silver.monitoring and bells.collected == [1, 0], "Feliday passes through silver")
	player.hero = Player.Hero.PIP
	await step(5)
	check(bells.collected == [2, 0] and count.text == "2/3", "Switch inside a bell")
	player.hero = Player.Hero.FELIDAY
	for bell: Bell in trail.get_children():
		if bell.metal == Bell.Metal.GOLD:
			player.reset_at(bell.position)
			await step(4)
	check(bells.collected == [2, 3] and count.text == "3/3", "Complete gold independently")
	level.restart()
	await step(25)
	check(bells.collected == [0, 0] and count.text == "0/3", "Restart during pickup")
	for bell: Bell in trail.get_children():
		check(bell.visible and bell.monitoring and gray(bell) == (bell.metal == Bell.Metal.SILVER),
				"Rearm %s with the correct finish" % bell.name)
	player.reset_at(gold.position)
	await step(5)
	check(bells.collected == [0, 1], "Collect again after restart")
	print("Bell failures ", failures)
	quit(1 if failures else 0)
