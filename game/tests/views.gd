extends SceneTree
## Run with a rendering driver at the native viewport. Optional -- output_directory
const PLAYER = preload("res://pip/Pip.tscn")
var folder := "user://"
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func shot(label: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size()!=Vector2i(320,240) or image.save_png(folder.path_join(label+".png"))!=OK:
		failures += 1
	return image

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size():
		folder = args[0]
	RenderingServer.set_default_clear_color(Color("eae5f2"))
	var camera := Camera3D.new()
	root.add_child(camera)
	var pip = PLAYER.instantiate()
	root.add_child(pip)
	pip.read_input = false
	pip.model.rotation.y = 0.
	var views := [["run",9],["run",3],["celebrate",32],["idle_fidget",31],["run",9]]
	for i in views.size():
		pip.motion.seek_clip(views[i][0],(views[i][1]-1)/30.)
		if i<3:
			camera.set_orthogonal(2.18*.75,.05,50)
			var target := Vector3(0,.75,0)
			camera.position = target + [Vector3(6,.24,0),Vector3(0,.54,-6),Vector3(0,.54,6)][i]
			camera.look_at(target)
		else:
			camera.set_perspective(rad_to_deg(2.*atan(13.5/35.)),.05,50)
			if i==3:
				camera.position = Vector3(0,1.752416,-4.330942)
				camera.look_at(camera.position+Vector3(0,-.207912,.978148))
			else:
				camera.position = Vector3(4.327262,4.366969,-5.822471)
				camera.look_at(camera.position+Vector3(-.5409,-.4384,.7178))
		await shot("godot-%d"%i)
	camera.set_orthogonal(.61,.05,50)
	camera.position = Vector3(0,1.06,5)
	camera.rotation = Vector3.ZERO
	pip.motion.seek_clip("idle", .5)
	var face = pip.motion.face
	for id in [0,1,2,3,4,5,6,7]:
		face.set_dialogue({"Eye.L":id,"Eye.R":id,"Look X.L":-1,"Look Y.L":-1})
		var before := await shot("eye-%d-a"%id)
		face.set_dialogue({"Eye.L":id,"Eye.R":id,"Look X.L":1,"Look Y.L":1})
		var after := await shot("eye-%d-b"%id)
		var count := 0
		for y in 240:
			for x in 320:
				if before.get_pixel(x,y)!=after.get_pixel(x,y):
					count += 1
					if x < 159:
						failures += 1
		print("Eye.L ",id," changed pixels ",count)
		check((count == 0) == (id in [2,3,6,7]),"pupil coverage %d"%id)
	var last := PackedByteArray()
	for id in [8,9,10]:
		face.set_dialogue({"Mouth":id, "Look X.L":1,"Look Y.L":.7,"Look X.R":-.8,"Look Y.R":-.45})
		var lips := await shot("mouth-%d"%id)
		check(last!=lips.get_data(),"viseme")
		last = lips.get_data()
	var twin = PLAYER.instantiate()
	root.add_child(twin)
	twin.read_input = false
	twin.model.rotation.y = 0.
	pip.position.x = -.42
	twin.position.x = .42
	camera.size = 1.48
	camera.position.y = .78
	face.set_dialogue({})
	pip.motion.seek_clip("celebrate",31./30.)
	twin.motion.seek_clip("hurt",7./30.)
	await shot("pair")
	print("Rendered face failures ",failures)
	quit(1 if failures else 0)
