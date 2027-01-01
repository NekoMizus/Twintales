extends SceneTree
## Use --fixed-fps 60 and pass a fresh output directory after --.
## Playback goes through the same InputMap, physics and animation graph as Play.
const SHOTS := [
	["A knowing look", "Portrait", 115],
	["Over the shoulder", "Chase", 148],
	["Walk, run and brake", "Profile", 270],
	["Interrupt and reverse", "Chase", 237],
	["Carry speed across the gap", "Chase", 223],
	["Walk off the side", "Distant", 165],
	["Jump again on the next tick", "Three-quarter", 219],
	["Wall contact and clearance", "Chase", 192],
	["Recoil and celebration", "Front", 196],
	["A wink for the camera", "Portrait", 132],
]
var folder: String
var level
var p
var camera: Camera3D
var bounce := false
var index := 0
var edit := []

func _initialize() -> void:
	call_deferred("capture")

func prepare(shot: int) -> void:
	for action in ["forward","back","left","right","walk","pan_left","pan_right"]:
		Input.action_release(action)
	level.restart()
	camera.set_perspective(rad_to_deg(2.*atan(13.5/35.)),.05,50.)
	match shot:
		0,8,9:
			p.reset_at(Vector3(0,0,-12), PI)
		2:
			p.reset_at(Vector3(0,0,-10.05))
		4,6:
			p.reset_at(Vector3(0,0,-2.8))
		5:
			level.distant = true
			p.reset_at(Vector3(-.78,0,-5.75), PI*.5)
		7:
			p.reset_at(Vector3(0,0,-1.35), -PI*.5)

func drive(shot: int, frame: int) -> void:
	for action in ["jump","crouch","celebrate"]:
		Input.action_release(action)
	match shot:
		1:
			# Skip the idle wait so the glance fits in the shot.
			if frame==17: p._idle = p.GLANCE_DELAY
		2:
			if frame==4:
				Input.action_press("forward")
				Input.action_press("walk")
			if frame==113: Input.action_release("walk")
			if frame==213: Input.action_release("forward")
		3:
			if frame==3: p._idle = p.GLANCE_DELAY
			if frame==52: Input.action_press("forward")
			if frame==134:
				Input.action_release("forward")
				Input.action_press("back")
			if frame==216: Input.action_release("back")
		4,6:
			if frame==0: Input.action_press("forward")
			if frame==102: Input.action_press("jump")
			if shot==6 and not bounce and p.motion.clip=="land":
				Input.action_press("jump")
				bounce = true
		5:
			if frame==0:
				Input.action_press("left")
				Input.action_press("walk")
			if frame==118: Input.action_release("left")
		7:
			if frame==0: Input.action_press("right")
			if frame==50: Input.action_press("forward")
			if frame==91:
				Input.action_release("right")
				Input.action_release("forward")
				Input.action_press("pan_left")
			if frame==162: Input.action_release("pan_left")
		8:
			if frame==23: p.take_damage()
			if frame==81:
				Input.action_press("crouch")
				Input.action_press("celebrate")
		9:
			if frame==1:
				Input.action_press("crouch")
				Input.action_press("celebrate")

func frame_subject(shot: int) -> void:
	var target: Vector3 = p.position
	match shot:
		0,9:
			camera.set_orthogonal(.91,.05,50)
			var bone: int = p.motion.skeleton.find_bone("Head_2")
			var head: Transform3D = p.motion.skeleton.get_bone_global_pose(bone)
			target += head.origin + Vector3(0,.136,0)
			camera.position = target + Vector3(0,.18,4)
		2:
			camera.set_orthogonal(1.97,.05,50)
			target.y += .76
			camera.position = target + Vector3(-4,.32,0)
		6:
			target.y = .98 + .38 * target.y
			camera.position = target + Vector3(-3.22,1.31,2.85)
		8:
			camera.set_orthogonal(2.04,.05,50)
			target.y += .84
			camera.position = target + Vector3(.32,.56,3.)
		_:
			return
	camera.look_at(target)

func capture() -> void:
	# Clear live inputs after the gamepad bindings have been installed.
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	if OS.get_cmdline_user_args().size()!=1:
		push_error("Provide an empty frame directory")
		quit(1)
		return
	folder = OS.get_cmdline_user_args()[0]
	level = load("res://Course.tscn").instantiate()
	# Keep the movement course isolated. tests/rat.gd exercises live combat.
	level.get_node("Rat").free()
	root.add_child(level)
	p = level.pip
	camera = level.camera
	await process_frame
	for shot in SHOTS.size():
		prepare(shot)
		var last := ""
		for frame in SHOTS[shot][2]:
			drive(shot,frame)
			await process_frame
			frame_subject(shot)
			if p.motion.clip != last:
				last = p.motion.clip
				print(index," ",last," ",p.position)
				edit.append([index,shot+1,SHOTS[shot][0],SHOTS[shot][1],last])
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if image.save_png(folder.path_join("%04d.png" % index)) != OK:
				quit(1)
				return
			index += 1
	var f := FileAccess.open(folder.path_join("edit.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(edit))
	f.close()
	print("Frames ",index)
	quit()
