extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/talismans.gd

const MEADOW = preload("res://meadow/Meadow.tscn")

var level
var mill
var player
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func step(frames: int) -> void:
	for i in frames:
		await process_frame

func approach(frames: int) -> void:
	player.reset_at(mill.to_global(Vector3(0, 0, 3.3)), mill.rotation.y)
	level.yaw = mill.rotation.y
	await step(4)
	Input.action_press("forward")
	await step(frames)
	Input.action_release("forward")

func gray(paper: Area3D) -> bool:
	return paper.card.get_instance_shader_parameter(&"grayed_out") == true

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	level = MEADOW.instantiate()
	root.add_child(level)
	mill = level.get_node("Windmill")
	player = level.pip
	var papers = level.get_node("Talismans")
	var fire = papers.get_node("Crossroads")
	var water = papers.get_node("MillPath")
	var counter: Control = papers.get_node("HUD/Counter")
	var count: Label = counter.get_node("Count")
	var icon: TextureRect = counter.get_node("Icon")
	await step(5)
	check(not counter.visible and not gray(fire) and gray(water), "Start as Pip")
	check(mill.world_number == 1 and not mill.seal, "No seal on the first world")
	await approach(135)
	check(mill.room != null and not player.feliday_joined and papers.fire == 0 and papers.water == 0,
			"Walk into the Orchard with no Talismans")
	level.restart()
	await step(5)

	# Exercise future entrances on the same real hinge, gate and travel path.
	var seal = preload("res://talisman/Seal.tscn").instantiate()
	seal.talismans = papers
	seal.fire_required = 0
	seal.water_required = 0
	mill.world_number = 2
	mill.add_child(seal)
	mill.seal = seal
	check(not seal.visible and seal.released, "Zero cost skips lock and release")
	seal.fire_required = 1
	seal.water_required = 1
	seal.reset()
	var totals = seal.get_node("HUD/Panel/Totals")
	await approach(115)
	check(not mill.room and not mill.gate.disabled and totals.get_node("Fire").is_visible_in_tree()
			and not totals.get_node("Water").visible, "Pip needs only Fire before recruitment")
	player.reset_at(water.position)
	player.hero = player.Hero.FELIDAY
	await step(15)
	check(player.hero == player.Hero.PIP and water.monitoring and papers.water == 0,
			"No early recruitment or Water award")
	player.reset_at(fire.position + Vector3.UP * 1.6)
	await step(30)
	check(papers.fire == 1 and not player.is_on_floor() and player.motion.clip == &"fall",
			"Credit an airborne pickup without interrupting the fall")
	await step(30)
	check(counter.visible and count.text == "1" and icon.texture.atlas == papers.FIRE
			and not fire.visible and papers.fire == 1 and papers.water == 0, "Pip collects Fire")
	check(player.motion.clip == &"talisman_dance" and player.is_on_floor(), "Dance after landing")
	var spot: Vector3 = player.global_position
	var hp: int = player.health
	player.take_damage()
	Input.action_press("forward")
	await step(80)
	check(player.motion.clip == &"talisman_dance" and player.global_position.is_equal_approx(spot)
			and player.health == hp and absf(angle_difference(player.model.rotation.y, level.yaw)) < .001,
			"Face the camera and hold the collection spot safely through the kicks")
	await step(60)
	Input.action_release("forward")
	check(player.motion.clip in [&"walk", &"run"] and player.global_position.distance_to(spot) > .05
			and papers.fire == 1, "Resume the held direction after one dance")
	player.reset_at(Vector3.DOWN * 3)
	await step(210)
	check(papers.fire == 1 and not counter.visible, "Keep Fire across falls and dismiss the counter")

	mill.world_number = 4
	check(not seal.check_requirement(Vector3.BACK), "An early approach cannot bypass a later Water seal")
	mill.world_number = 3
	await approach(25)
	check(mill.state == mill.State.UNSEALING and not mill.gate.disabled
			and not player.feliday_joined, "Reaching the door alone doesn't recruit Feliday")
	level.restart()
	await step(45)
	check(not seal.released and seal.visible and mill.state == mill.State.CLOSED
			and fire.monitoring and papers.fire == 0, "Reset cancels a release")
	player.reset_at(fire.position)
	await step(10)
	check(player.motion.clip == &"talisman_dance", "Restart permits a fresh dance")
	await approach(150)
	check(mill.room != null and seal.released and player.feliday_joined and papers.fire == 1,
			"Enter World 3 on Fire alone, recruit Feliday and retain the total")
	if not mill.room:
		quit(1)
		return
	var hay = mill.room.get_node("Talismans/Haystack")
	player.hero = player.Hero.FELIDAY
	player.reset_at(hay.global_position)
	await step(18)
	check(gray(hay) and hay.monitoring and not counter.visible, "Feliday cannot take Fire")
	player.hero = player.Hero.PIP
	await step(25)
	check(not hay.visible and papers.fire == 2 and count.text == "2"
			and player.motion.clip == &"talisman_dance", "Switch inside Fire")
	mill._swap()
	await step(100)
	check(player.motion.clip != &"talisman_dance", "Travel clears the dance")
	check(seal.released and not seal.visible and player.feliday_joined, "Returning keeps the party and unlock")

	mill.world_number = 4
	seal.reset()
	await approach(110)
	check(not mill.room and not mill.gate.disabled and totals.get_node("Water").is_visible_in_tree()
			and totals.get_node("Water/Count").text.ends_with("0 / 1"), "Extra Fire cannot replace Water")
	player.reset_at(water.position)
	await step(6)
	player.hero = player.Hero.FELIDAY
	await step(25)
	check(not water.visible and counter.visible and count.text == "1" and icon.texture.atlas == papers.WATER
			and papers.fire == 2 and papers.water == 1 and player.motion.clip != &"talisman_dance",
			"Feliday's Water pickup has its own total and skips Pip's dance")
	seal.fire_required = 3
	check(not seal.check_requirement(Vector3.BACK), "Water cannot make up for missing Fire")
	seal.fire_required = 2
	await approach(150)
	check(mill.room != null and not mill.room.has_node("Talismans/Haystack") and seal.released
			and papers.fire == 2 and papers.water == 1, "Both requirements met, no duplicate or spent papers")
	level.restart()
	await step(6)
	check(not counter.visible and papers.fire == 0 and papers.water == 0 and not player.feliday_joined
			and player.hero == player.Hero.PIP and fire.monitoring and water.monitoring and gray(water),
			"Full restart restores both papers and the starting party")
	print("Talisman failures ", failures)
	quit(1 if failures else 0)
