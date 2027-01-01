extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/coins.gd

const MEADOW = preload("res://meadow/Meadow.tscn")
const Coin = preload("res://coin/coin.gd")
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

func screen_rect(label: Label) -> Rect2:
	return label.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, label.size)

func gray(coin: Coin) -> bool:
	return coin.card.get_instance_shader_parameter(&"grayed_out") == true

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	var level = MEADOW.instantiate()
	root.add_child(level)
	var player: Player = level.pip
	player.enter_world(Player.FELIDAY_WORLD)
	var mill = level.get_node("Windmill")
	var counter: Control = level.get_node("Wallet/HUD/Counter")
	var count: Label = counter.get_node("Count")
	var icon: TextureRect = counter.get_node("Icon")
	var silver: Coin = level.get_node("Coins/Silver01")
	var gold: Coin = level.get_node("Coins/Gold01")
	await step(4)
	check(not counter.visible and not gray(silver) and gray(gold), "Start as Pip with HUD hidden")
	player.reset_at(gold.global_position)
	await step(6)
	check(gold.monitoring and not counter.visible, "Pip passes through gold")
	player.hero = Player.Hero.FELIDAY
	await step(25)
	check(not gold.monitoring and not gold.visible and counter.visible and count.text == "1"
			and icon.texture.atlas == preload("res://coin/Gold.png"), "Switch inside gold")
	player.reset_at(silver.global_position)
	await step(6)
	check(gray(silver) and silver.monitoring and count.text == "1", "Feliday passes through silver")
	player.hero = Player.Hero.PIP
	await step(25)
	check(not silver.visible and count.text == "1" and counter.visible
			and icon.texture.atlas == preload("res://coin/Silver.png"), "Separate silver balance")
	player.reset_at(Vector3.DOWN * 3.0)
	await step(6)
	check(not silver.monitoring and count.text == "1", "Keep silver after falling")
	mill._swap()
	await step(4)
	check(not counter.visible and count.text == "1", "Entry keeps the total hidden")
	var bells = mill.room.get_node("Bells")
	var bell_count: Label = bells.get_node("HUD/Counter/Count")
	player.reset_at(mill.room.get_node("Coins/Silver01").global_position)
	await step(22)
	check(count.text == "2" and counter.visible and not bell_count.is_visible_in_tree(),
			"Count Meadow and Orchard coins together")
	player.reset_at(bells.find_child("Silver01").global_position)
	await step(22)
	check(bell_count.is_visible_in_tree() and bell_count.text == "1" and count.text == "2"
			and not screen_rect(count).intersects(screen_rect(bell_count)),
			"Display level bells and total coins independently")
	player.hero = Player.Hero.FELIDAY
	await step(4)
	check(not counter.visible and count.text == "1", "Switch alone does not reveal gold")
	player.reset_at(mill.room.get_node("Coins/Gold01").global_position)
	await step(220)
	check(not counter.visible and count.text == "2", "Gold total times out")
	mill._swap()
	await step(4)
	check(not silver.visible and not gold.visible, "Meadow coins stay collected")
	mill._swap()
	await step(4)
	check(not mill.room.has_node("Coins/Silver01") and not mill.room.has_node("Coins/Gold01")
			and not counter.visible, "No duplicate awards on re-entry")
	player.reset_at(mill.room.get_node("Coins/Gold02").global_position)
	await step(6)
	check(count.text == "3" and counter.visible, "Continue collecting after re-entry")
	level.restart()
	await step(5)
	check(not counter.visible and count.text == "0" and silver.monitoring and gold.monitoring,
			"Full restart clears the wallet and restores the coins")
	mill._swap()
	await step(4)
	check(mill.room.has_node("Coins/Silver01") and mill.room.has_node("Coins/Gold01"),
			"Full restart restores Orchard coins")
	print("Coin failures ", failures)
	quit(1 if failures else 0)
