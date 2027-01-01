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

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	level = MEADOW.instantiate()
	root.add_child(level)
	mill = level.get_node("Windmill")
	player = level.pip
	var stars = level.get_node("Talismans")
	var first = stars.get_node("Crossroads")
	var second = stars.get_node("MillPath")
	var counter: Control = stars.get_node("HUD/Counter")
	var count: Label = counter.get_node("Count")
	var seal = mill.seal
	var progress: Label = seal.get_node("HUD/Panel/Progress")
	await step(5)
	check(not counter.visible and not progress.is_visible_in_tree() and stars.total == 0,
			"Start with a clean HUD")
	await approach(125)
	check(not mill.room and not mill.gate.disabled and mill.state == mill.State.CLOSED
			and progress.is_visible_in_tree() and progress.text.ends_with("0 / 2"), "Sealed at zero")
	player.reset_at(first.position)
	await step(24)
	check(counter.visible and count.text == "1" and not first.visible and not first.monitoring
			and not progress.is_visible_in_tree(), "Pip collects the first Talisman")
	player.reset_at(Vector3.DOWN * 3)
	await step(5)
	player.hero = player.Hero.FELIDAY
	await approach(125)
	check(not mill.room and not mill.gate.disabled and seal.visible
			and progress.text.ends_with("1 / 2"), "Keep progress on a fall and a hero switch")
	player.reset_at(second.position)
	await step(25)
	check(stars.total == 2 and counter.visible and count.text == "2", "Feliday adds to the same total")
	await step(195)
	check(not counter.visible and stars.total == 2, "Counter times out")
	await approach(24)
	check(mill.state == mill.State.UNSEALING and not mill.gate.disabled, "Latch during release")
	level.restart()
	await step(45)
	check(stars.total == 0 and seal.visible and not seal.released and mill.state == mill.State.CLOSED
			and first.monitoring and second.monitoring, "Restart cancels a release in progress")
	for pickup in [second, first]:
		player.reset_at(pickup.position)
		await step(5)
	await approach(150)
	check(mill.room != null and seal.released and not seal.visible and stars.total == 2
			and not counter.visible, "Release the seal once without spending Talismans")
	if mill.room:
		var hay = mill.room.get_node("Talismans/Haystack")
		player.reset_at(hay.global_position)
		await step(25)
		check(player.is_on_floor() and stars.total == 3 and count.text == "3" and counter.visible,
				"Share the total with the Orchard")
		mill._swap()
		await step(100)
		check(not counter.visible and not second.visible and seal.released and mill.state == mill.State.CLOSED,
				"Closing the mill does not restore the seal")
		await approach(130)
		check(mill.room != null and not mill.room.has_node("Talismans/Haystack")
				and stars.total == 3, "Re-enter without a duplicate reward")
		level.restart()
		await step(6)
		check(stars.total == 0 and not counter.visible and not mill.room and not seal.released
				and seal.visible and first.monitoring and second.monitoring, "Full restart from Orchard")
	print("Talisman failures ", failures)
	quit(1 if failures else 0)
