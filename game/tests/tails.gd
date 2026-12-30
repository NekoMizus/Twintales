extends SceneTree
## Capture all four runs at 60 Hz. Pass an existing output folder after --.
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	for count in [1, 2, 3, 4]:
		var level = load("res://Course.tscn").instantiate()
		level.get_node("Pip").tail_count = count
		level.get_node("Rat").free()
		root.add_child(level)
		level.restart()
		var p = level.pip
		p.reset_at(Vector3(0, 0, 2.7))
		await process_frame
		var last := ""
		for frame in 330:
			match frame:
				30: Input.action_press("forward")
				110: Input.action_press("jump")
				176:
					if count == 1:
						Input.action_release("forward") # The unpowered jump lands earlier.
				197: Input.action_release("jump")
				216: Input.action_release("forward")
				268: Input.action_press("attack")
				269: Input.action_release("attack")
			await process_frame
			if last != p.motion.clip:
				last = p.motion.clip
				print(count, " ", frame, " ", last, " ", p.position)
			await RenderingServer.frame_post_draw
			var path := folder.path_join("%d-%03d.png" % [count,frame])
			if root.get_texture().get_image().save_png(path) != OK:
				quit(1)
				return
		level.free()
	quit()
