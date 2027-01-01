extends SceneTree

const COURSE = preload("res://Course.tscn")
const SOURCE = preload("res://tests/poses.json")
const PADS = preload("res://gamepads.gd")
var level
var p
var m
var failures := 0
var tick := 0
var states: Array = []
var pins := {}
var depth := {}
var blocked_deck := 0
var blocked_lens := 0
var clearance_samples := 0
var test_pad := 0

func _initialize() -> void:
	call_deferred("run")

func isolate_input() -> void:
	check(not InputMap.has_action("fidget") and not InputMap.has_action("hurt"),
			"glance and damage have no input actions")
	# Keep live stick events from cancelling the scripted action presses.
	for device in Input.get_connected_joypads():
		test_pad = maxi(test_pad, device + 1)
	PADS.bind_buttons({test_pad: PADS.STANDARD})
	for action in InputMap.get_actions():
		for binding in InputMap.action_get_events(action):
			if action == &"celebrate" and binding is InputEventJoypadButton:
				check(binding.device == test_pad and binding.button_index == JOY_BUTTON_DPAD_DOWN,
						"standard emote direction")
			if binding is InputEventJoypadMotion or binding is InputEventJoypadButton:
				binding.device = test_pad

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("tick %d  %s" % [tick,label])
		failures += 1

func trace() -> void:
	if states.is_empty() or states.back() != m.clip:
		states.append(m.clip)
		print("%4d %-12s xyz %s   %.4f m/s" % [tick, m.clip, p.position, p.speed])
	if p.is_on_floor() and m.blend < 1.0:
		var y := minf(sole(0,0).y, sole(1,0).y)
		for j in range(1,7):
			y = minf(y, minf(sole(0,j).y, sole(1,j).y))
		depth[m.clip] = minf(depth.get(m.clip,0.0), (y - p.position.y)*1000.)
	var q := PhysicsRayQueryParameters3D.create(level.camera.position,p.position+Vector3.UP*.16,1)
	if not level.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		blocked_deck += 1
	var near := PhysicsShapeQueryParameters3D.new()
	near.shape = level._probe
	near.collision_mask = 5
	near.transform.origin = level.camera.position
	if not level.get_world_3d().direct_space_state.intersect_shape(near,1).is_empty():
		blocked_lens += 1
	clearance_samples += 1

func step(count := 1) -> void:
	for i in count:
		await process_frame
		tick += 1
		trace()

func tap(action: String) -> void:
	Input.action_press(action)
	await step()
	Input.action_release(action)

func reset(point := Vector3.ZERO) -> void:
	for action in ["forward","back","left","right","walk","pan_right"]:
		Input.action_release(action)
	level.restart()
	p.reset_at(point)
	await step(3)
	states.clear()

func sole(side: int, j: int) -> Vector3:
	var sk: Skeleton3D = m.skeleton
	var id := sk.find_bone("Foot.L" if side == 0 else "Foot.R")
	var v: Array = SOURCE.data.soles[side][j]
	return sk.global_transform * sk.get_bone_global_pose(id) * sk.get_bone_global_rest(id).affine_inverse() * Vector3(v[0],v[1],v[2])

func stride(gait: String, period: int, plant: int, pivot: int, leave: int) -> void:
	await reset(Vector3(0,0,2))
	if gait == "walk":
		Input.action_press("walk")
	Input.action_press("forward")
	await step(24)
	var peak := [0.,0.]
	var floor_error := 0.
	var cycle := 0
	var prev: float = m.seconds
	pins.clear()
	for i in range(period*4+1):
		check(m.clip == gait and m.blend == 1., "steady " + gait)
		if m.seconds < prev:
			cycle += 1
		prev = m.seconds
		for side in 2:
			var t: float = m.seconds*30. + period*(cycle + side*.5)
			var lap := floori((t+.001)/period)
			var phase := t-lap*period
			if phase > leave + .001:
				continue
			for j in 7:
				if (phase < plant-.001 and j != 4) or (phase > pivot+.001 and j != 0):
					continue
				var key := Vector3i(side,lap,j)
				var point := sole(side,j)
				if not pins.has(key):
					pins[key] = point
				peak[side] = maxf(peak[side], point.distance_to(pins[key])*1000.)
				floor_error = maxf(floor_error,absf(point.y-p.position.y)*1000.)
		await step()
	print(gait, " cycles ", cycle," peak pin drift mm L/R ",peak," floor mm ", floor_error)
	check(cycle==2 and pins.size() >= 8 and peak.max() < 1.0 and floor_error < 1.2, gait+" drift")

func cross_gap(bounce: bool) -> void:
	await reset()
	var jump_dust: CPUParticles3D = p.get_node("JumpDust")
	var land_dust: CPUParticles3D = p.get_node("LandDust")
	Input.action_press("forward")
	await step(162)
	var takeoff: Vector3 = p.global_position
	check(not jump_dust.visible and not land_dust.visible, "no bursts before takeoff")
	await tap("jump")
	check(m.clip=="jump" and p.velocity.y>0., "immediate takeoff")
	check(jump_dust.visible and jump_dust.one_shot and not land_dust.visible, "takeoff puff")
	var speeds := []
	var touches := 0
	for i in 125:
		if i < 55:
			for x in [-1.35,1.35]:
				var screen: Vector2 = level.camera.unproject_position(Vector3(x,0,-9.6))
				check(screen.y>0 and screen.y<240 and screen.x>0 and screen.x<320,"lip in view")
		speeds.append(p.speed)
		if m.clip=="land" and m.seconds < .001:
			touches += 1
			var contact: Vector3 = p.global_position
			check(jump_dust.global_position.distance_to(takeoff) < .08, "dust stayed at takeoff")
			check(land_dust.visible and land_dust.one_shot and
					land_dust.global_position.distance_to(contact) < .08, "dust on first contact")
			var burst_position := land_dust.global_position
			var t := tick
			if bounce and touches == 1:
				takeoff = contact
				await tap("jump")
				print("first re-jump T+",tick-t,"  vy ",p.velocity.y)
				check(m.clip=="jump" and p.velocity.y>0 and not p.is_on_floor(),"re-jump")
			else:
				await step()
			check(land_dust.global_position.is_equal_approx(burst_position), "landing dust stays put")
			print("touchdown [T-1, T, T+1] ",[speeds[-2],speeds[-1],p.speed])
			check(minf(speeds[-2],minf(speeds[-1],p.speed))>2.79,"continued travel")
		else:
			await step()
	check(touches==(2 if bounce else 1) and m.clip=="run" and p.position.y > -.01, "cross")
	check("fall" in states, "fall after jump")

func run() -> void:
	isolate_input()
	level = COURSE.instantiate()
	if OS.get_cmdline_user_args().size():
		level.get_node("Pip").tail_count = int(OS.get_cmdline_user_args()[0])
	# Keep the movement course isolated. tests/rat.gd exercises live combat.
	level.get_node("Rat").free()
	root.add_child(level)
	p = level.pip
	m = p.motion
	await process_frame
	# Exercise the slide and repeated dives at course speed before the fixed-distance
	# tests, which use the original stride lengths and dive arc.
	await crouch_slide()
	await baby_crawl()
	await crouch_turns()
	# The measured arc and wall landing use the player's default drift.
	var course_drift: float = p.somersault_speed
	p.somersault_speed = 0.8
	await somersault()
	p.somersault_speed = course_drift
	await moving_attacks(&"tail_sweep")
	await moving_attacks(&"tail_whip")
	await held_dives()
	await roll_steering()
	await tail_flight()
	p.run_speed = 2.8
	p.dive_speed = 4.8
	await stride("walk",24,3,9,14)
	await stride("run",16,2,2,5)
	Input.action_release("forward")
	Input.action_press("back")
	var start := tick
	while tick-start < 30 and p.velocity.z <= 0:
		await step()
	print("reverse in ",tick-start," ticks")
	check("skid" in states and tick-start<20, "early reverse")
	await step(25)
	check(p.model.basis.z.z>.99 and p.velocity.z>2.79, "single yaw")
	await cross_gap(false)
	await cross_gap(true)
	await reset(Vector3(0,0,-6.5))
	Input.action_press("forward")
	await step(78)
	check("jump" not in states and "fall" in states and "land" in states and p.position.y< -1.,"ledge")
	var landing: CPUParticles3D = p.get_node("LandDust")
	check(not p.get_node("JumpDust").visible and landing.visible and landing.global_position.y < -1.,
			"walking off a ledge only kicks up dust on the lower floor")
	Input.action_release("forward")
	await tap("reset")
	await step(3)
	check(p.position.length()<.002,"reset")
	await step(225)
	check(m.clip=="idle" and "idle_fidget" not in states, "wait before glancing")
	await step(60)
	check(m.clip=="idle_fidget" and m.face.channels[4]==1,"automatic glance")
	await step(70)
	check(m.clip=="idle","glance recovery")
	await step(285)
	check(m.clip=="idle_fidget" and m.face.channels[4]==1,"glance repeats while idle")
	Input.action_press("forward")
	await step()
	check(m.clip!="idle_fidget" and m.face.channels[4]!=1, "interrupt")
	await step(20)
	await reset()
	p.take_damage()
	await step(5)
	check(m.clip=="hurt" and p.position.z>.05,"hurt and recoil")
	await step(46)
	check(m.clip=="idle","hurt recovery")
	check(p.position.z > .65, "hit pushes Pip clear of bite range")
	p.take_damage()
	await step()
	check(m.clip == "idle" and p.speed == 0., "invulnerable after recoil ends")
	await step(24)
	p.take_damage()
	await step()
	check(m.clip == "hurt", "damage resumes after invulnerability")
	await reset()
	for button in [JOY_BUTTON_Y, JOY_BUTTON_B]:
		await press_button(button)
		check(m.clip == "idle" and not p.reaction.active, "unused face buttons")
	Input.action_press("crouch")
	await step(20)
	await press_button(JOY_BUTTON_DPAD_DOWN)
	await step(62)
	Input.action_release("crouch")
	check(m.clip=="celebrate" and m.face.channels[0]==2,"crouch + D-pad Down celebrates")
	check(not level.distant, "celebrating keeps the close view")
	await step(40)
	check(m.clip=="idle","celebrate recovery")
	await reset(Vector3(0,0,-1.))
	Input.action_press("right")
	await step(55)
	check(p.is_on_wall() and absf(p.position.x-1.485)<.005 and p.speed<.05,"wall stop")
	Input.action_press("forward")
	await step(38)
	check(p.position.z< -2 and p.is_on_floor(),"diagonal slide")
	Input.action_release("right")
	Input.action_release("forward")
	Input.action_press("pan_right")
	await step(142)
	check(p.position.x<1.49,"wall orbit")
	await reset()
	Input.action_press("forward",.48)
	await step(35)
	check(m.clip=="walk" and p.speed>.5 and p.speed<1.5,"analog")
	await bindings()
	await attack_buttons()
	await corners()
	await skid_dust()
	await crouch_slide()
	await ground_pound()
	await dive_roll()
	await tail_whip()
	await combat()
	await air_kick()
	await aerial_moves()
	await camera_buttons()
	check(depth.values().min() > -.01, "blend floor")
	print("grounded blends, lowest sole vs pivot mm ",depth)
	print("camera samples ",clearance_samples," deck obstructions ",blocked_deck," lens overlaps ",blocked_lens)
	check(blocked_deck == 0 and blocked_lens == 0, "clear camera")
	print("Gameplay failures ",failures)
	quit(1 if failures else 0)

func event(ev: InputEvent) -> void:
	if ev is InputEventJoypadMotion or ev is InputEventJoypadButton:
		ev.device = test_pad
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func press_button(button: JoyButton, hold := 1) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	event(ev)
	await step(hold)
	ev.pressed = false
	event(ev)

func camera_buttons() -> void:
	for layout in [PADS.STANDARD, PADS.SWITCH, PADS.N64]:
		PADS.bind_buttons({test_pad: layout})
		await reset()
		var close: Vector3 = level.camera.position
		await press_button(JOY_BUTTON_DPAD_DOWN, 35)
		check(level.distant and level.camera.position.z > close.z + 2.0 and m.clip == "idle",
				"holding Down pulls back once")
		await step()
		await press_button(JOY_BUTTON_DPAD_DOWN)
		await step(25)
		check(not level.distant and level.camera.position.is_equal_approx(close), "Down restores close view")
		var left := JOY_BUTTON_X if layout == PADS.N64 else JOY_BUTTON_DPAD_LEFT
		var right := JOY_BUTTON_BACK if layout == PADS.N64 else JOY_BUTTON_DPAD_RIGHT
		await press_button(left)
		check(level.yaw > 0.0 and level.yaw < PI / 4, "tap starts a smooth orbit")
		await step(15)
		check(is_equal_approx(level.yaw, PI / 4) and m.clip == "idle", "tap completes after release")
		await press_button(right, 45)
		check(is_zero_approx(level.yaw) and m.clip == "idle", "hold turns only once")
		await press_button(left)
		await step(3)
		await press_button(left)
		await step(15)
		check(is_equal_approx(level.yaw, PI / 2), "quick taps make two full turns of 45 degrees")
	PADS.bind_buttons({test_pad: PADS.STANDARD})
	var duration: float = level.recenter_duration
	for button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		await reset()
		var front: bool = button == JOY_BUTTON_LEFT_SHOULDER
		var frames := 6 if front else 12
		level.recenter_duration = frames / 60.0
		p.reset_at(Vector3.ZERO, PI / 2.0 if front else PI)
		level.pitch = 23.0
		var facing: Vector3 = p.model.basis.z
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = true
		event(ev)
		await step(frames / 2)
		var turn := PI / 2.0 if front else PI
		check(is_equal_approx(absf(level.yaw), turn * 0.5) and p.camera_yaw == level.yaw,
				"shoulder turns halfway in half the configured time")
		await step(frames / 2)
		var offset: Vector3 = level.camera.position - p.position
		offset.y = 0.0
		check(offset.normalized().dot(facing if front else -facing) > .9999 and p.model.basis.z.is_equal_approx(facing),
				"shoulder reaches the requested side of Pip without turning her")
		check(p.camera_yaw == level.yaw and level.pitch == 23.0 and not level.distant
				and not Input.is_action_pressed("walk"), "recenter keeps tilt, distance and speed mode")
		Input.action_press("pan_right")
		Input.action_press("walk")
		for action in ["left", "right"]:
			Input.action_press(action)
			var sign_x := 1.0 if action == "right" else -1.0
			var quarter := sign_x * (PI / 2 if front else -PI / 2)
			for n in range(1, 5):
				await step(30)
				var expected := facing.rotated(Vector3.UP, quarter * n)
				check(p.model.basis.z.dot(expected) > .9999 and p.velocity.dot(expected) > .99,
						"%s quarter %d while tracking front=%s" % [action, n, front])
				offset = level.camera.position - p.position
				offset.y = 0.0
				check(offset.normalized().dot(expected if front else -expected) > .9999,
						"held shoulder tracks Pip through a turn despite manual pan")
			Input.action_release(action)
		Input.action_release("walk")
		Input.action_release("pan_right")
		Input.action_press("right")
		Input.action_press("back" if front else "forward")
		await step(15)
		var direction: Vector3 = p.model.basis.z
		var curve := (PI / 4 if front else -PI / 4) / sqrt(2.0)
		check(direction.dot(facing.rotated(Vector3.UP, curve)) > .9999, "gentler diagonal steering")
		ev.pressed = false
		event(ev)
		var released_yaw: float = level.yaw
		await step(5)
		check(p.model.basis.z.is_equal_approx(direction), "release preserves running direction")
		Input.action_release("back" if front else "forward")
		await step(10)
		check(p.model.basis.z.dot(Vector3.RIGHT.rotated(Vector3.UP, released_yaw)) > .999,
				"changing stick direction without centering restores camera control")
		Input.action_release("right")
		await step(8)
		check(is_equal_approx(level.yaw, released_yaw), "release stops tracking")
		Input.action_press("pan_right")
		await step(5)
		check(absf(angle_difference(level.yaw, released_yaw)) > .2, "release restores manual orbit")
	await reset()
	Input.action_press("recenter")
	Input.action_press("forward")
	await step(12)
	check(p.velocity.z < -2.79, "rear up runs straight")
	Input.action_press("camera_front")
	await step()
	check(p.velocity.z > -2.7 and p._braking, "switch to front brakes immediately")
	await step(14)
	check(p.speed < .01 and p.model.basis.z.z < -.999, "front up stops without reversing")
	Input.action_release("forward")
	Input.action_press("back", .59)
	await step(12)
	check(absf(p.speed - p.run_speed * .5) < .01 and p.velocity.z < 0, "front down analog speed")
	Input.action_release("camera_front")
	await step(8)
	check(p.speed < .01 and p.model.basis.z.z < -.999, "remaining rear shoulder brakes on down")
	Input.action_release("back")
	Input.action_press("crouch")
	await step(24)
	Input.action_press("left")
	await step(10)
	check(m.clip == &"crawl" and p.velocity.x < -.25, "rear steering while crawling")
	Input.action_release("left")
	Input.action_release("crouch")
	Input.action_release("recenter")
	await reset()
	level.yaw = TAU - 0.4
	await tap("recenter")
	check(level.yaw > TAU - 0.4 and level.yaw < TAU, "recenter takes the short arc")
	var interrupted: float = level.yaw
	await tap("pan_right")
	await step(12)
	check(is_equal_approx(level.yaw, interrupted - 2.7 / 60.0), "manual pan cancels recenter")
	level.recenter_duration = duration
	await reset(Vector3(0,0,-7.4))
	await tap("distance")
	await tap("jump")
	level.yaw = PI
	await step()
	await press_button(JOY_BUTTON_RIGHT_SHOULDER)
	await step(ceili(duration * 60.0))
	check(level.distant and not p.is_on_floor(), "recenter in Distant during a jump")
	for x in [-1.35, 1.35]:
		check(level.camera.is_position_in_frustum(Vector3(x,0,-9.6)), "landing visible after recenter")

	Input.action_press("recenter")
	Input.action_press("forward")
	Input.action_press("right", .15)
	await step(5)
	check(p.model.basis.z.x > .02 and level.camera.is_position_in_frustum(Vector3(0,0,-9.6)),
			"steering during jump keeps landing visible")
	if p.tail_count > 1:
		await reset()
		Input.action_press("jump")
		Input.action_press("left")
		await step(32)
		check(m.clip == &"flight" and p.velocity.x < 0 and p.model.basis.z.z > 0,
				"steering continues from jump into flight")
		Input.action_release("jump")
	Input.action_release("recenter")
	await reset()

func attack_buttons() -> void:
	check(PADS.layout("Wireless Controller", {"vendor_id": "1356", "product_id": "2508"})
			== PADS.STANDARD, "PlayStation decimal USB IDs")
	check(PADS.layout("Pro Controller", {"vendor_id": "1406", "product_id": "8217"})
			== PADS.N64, "N64 decimal USB IDs")
	check(PADS.layout("Pro Controller", {"vendor_id": 0x057e, "product_id": 0x2009})
			== PADS.SWITCH, "Switch integer USB IDs")
	# Keep different layouts connected together so one pad can't steal another's jump.
	var first := test_pad
	var pads := {}
	var cases := [
		["DualSense", JOY_BUTTON_X, JOY_BUTTON_A],
		["Nintendo Switch Pro Controller", JOY_BUTTON_A, JOY_BUTTON_B],
		["Nintendo N64 Controller", JOY_BUTTON_B, JOY_BUTTON_A],
	]
	for i in cases.size():
		pads[first + i] = PADS.layout(cases[i][0], {})
	PADS.bind_buttons(pads)
	for i in cases.size():
		test_pad = first + i
		var pad: String = cases[i][0]
		await reset()
		await press_button(cases[i][1], 48)
		check(m.clip == "idle" and p.position.distance_to(Vector3(0,0,-.5)) < .001,
				pad + " held attack performs one tail whip")
		await press_button(cases[i][2])
		check(m.clip == "jump" and p.velocity.y > 4., pad + " separate jump")
		await step(18)
		await press_button(cases[i][1])
		check(m.clip == "air_kick", pad + " kick on ascent")
		await reset()
		await press_button(cases[i][2])
		await step(32)
		check(m.clip == "fall" and p.velocity.y < 0., pad + " falling")
		await press_button(cases[i][1])
		check(m.clip == "air_kick", pad + " kick on descent")
		await reset()
		Input.action_press("crouch")
		await press_button(cases[i][1])
		check(m.clip == "tail_sweep", pad + " crouch and attack together")
		Input.action_release("crouch")
		await step(42)
		check(m.clip == "idle" and p.position.length() < .001, pad + " sweep release")
	test_pad = first
	PADS.bind_buttons({test_pad: PADS.STANDARD})

func skid_dust() -> void:
	await reset()
	var heel: CPUParticles3D = p.get_node("Model/HeelDust")
	var toe: CPUParticles3D = p.get_node("Model/ToeDust")
	check(not heel.local_coords and not toe.local_coords, "dust stays at the slide")
	Input.action_press("walk")
	Input.action_press("forward")
	await step(12)
	Input.action_release("forward")
	await step()
	check(not heel.emitting and not toe.emitting, "no dust on a walking stop")
	Input.action_release("walk")
	Input.action_press("forward")
	await step(20)
	check(m.clip == "run" and not heel.emitting and not toe.emitting, "clean run")
	Input.action_release("forward")
	await step()
	check(m.clip == "skid" and heel.emitting and toe.emitting, "both shoes kick up dust")
	await step(12)
	check(m.clip == "skid" and p.speed < .04 and not heel.emitting and not toe.emitting,
			"no new dust during skid recovery")
	Input.action_press("forward")
	await step(18)
	Input.action_release("forward")
	Input.action_press("back")
	await step(4)
	check(heel.emitting and toe.emitting, "dust returns on reversal")
	await tap("jump")
	check(m.clip == "jump" and not heel.emitting and not toe.emitting, "jump stops emission")
	check(p.get_node("JumpDust").visible, "jump out of skid kicks up dust")
	await tap("reset")
	check(not heel.visible and not toe.visible, "reset clears lingering clouds")
	check(not p.get_node("JumpDust").visible, "reset clears jump dust")
	await step(16)
	Input.action_release("back")
	await step(3)
	check(heel.visible and toe.visible and heel.emitting and toe.emitting, "dust after reset")

func crouch_slide() -> void:
	check(InputMap.has_action("crouch") and not InputMap.has_action("ground_pound"), "shared input")
	await reset()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Z
	key.pressed = true
	event(key)
	await step(9)
	check(m.clip == "crouch_down" and m.face.channels[0] == 2, "blink at the bottom of the dip")
	await step(11)
	check(m.clip == "crouch" and is_equal_approx(m.seconds, 1./60.), "seam into hold")
	await step(192)
	check(m.clip == "crouch" and p.position.length() < .002, "hold two cycles without drift")
	key.pressed = false
	event(key)
	await step(8)
	check(m.clip == "idle" and m.blend == 1., "stand on release")

	var floor_y: float = level.get_node("Safety").position.y
	for exit in ["hold", "release", "jump", "reset", "high"]:
		# Exercise a drop fast enough to saturate the usual landing impact.
		var extra := 2.8 if exit == "high" else 0.0
		level.get_node("Safety").position.y = floor_y - extra
		await reset(Vector3(0,0,-2.))
		Input.action_press("left")
		for i in 60:
			if p.position.x <= -1.8:
				break
			await step()
		Input.action_press("crouch")
		Input.action_release("left")
		for i in 24:
			await step()
			if not p.is_on_floor():
				break
		check(not p.is_on_floor() and m.clip == "crouch_down", "slide off during dip")
		var holding: bool = exit in ["hold", "high"]
		if not holding:
			Input.action_release("crouch")
		await step(19)
		check(m.clip == "crouch" and p.velocity.y < -1., "stay low in the air")
		if exit == "jump":
			await tap("jump")
			check(m.clip == "jump" and p.velocity.y > 4., "jump available during crouched fall")
			continue
		if exit == "reset":
			await tap("reset")
			await step(3)
			check(m.clip == "idle" and p.position.length() < .002, "reset during crouched fall")
			continue
		var peak := 0.0
		for i in 60:
			if p.is_on_floor():
				break
			peak = maxf(peak, -p.velocity.y)
			await step()
		if exit == "high":
			check(peak > p.POUND_SPEED, "fast crouch drop")
		check(p.is_on_floor() and absf(p.position.y + 1.08 + extra) < .002 and m.clip == "crouch",
				"safe crouch on lower floor")
		check(not ("hurt" in states or "fall" in states or "land" in states or "ground_pound" in states),
				"no damage, fall, hard landing or pound")
		check(is_equal_approx(p.get_node("LandDust").initial_velocity_max, 3.7), "soft impact")
		await step(60)
		check(m.clip == ("crouch" if holding else "idle"), "release after contact")
		Input.action_release("crouch")
		await tap("jump")
		check(m.clip == "jump", "jump restored on safe landing")
	level.get_node("Safety").position.y = floor_y

func prepare_turn() -> void:
	Input.action_release("crouch")
	await reset()
	# A direction held through the dip keeps the pivot available.
	Input.action_press("forward")
	Input.action_press("crouch")
	await step(24)
	check(m.clip == "crouch" and p.speed < .001, "ready to pivot")
	Input.action_release("forward")

func crouch_turns() -> void:
	var worst := 0.0
	var skeleton: Skeleton3D = m.skeleton
	var chest := skeleton.find_bone("Chest")
	for direction in ["left", "right"]:
		var lead := 0 if direction == "left" else 1
		# Stop at each physics tick, including the two double contacts.
		for release in range(1, 25):
			await prepare_turn()
			var origin: Vector3 = p.position
			var heading: Vector3
			var plant := ceili(release / 12.0) * 12
			for i in range(1, plant + 7):
				if i <= release:
					# Sweep the stick continuously, without passing through neutral.
					var angle := i * PI / 32.
					Input.action_press(direction, sin(angle))
					Input.action_press("forward", maxf(0., cos(angle)))
					Input.action_press("back", maxf(0., -cos(angle)))
				elif i == release + 1:
					heading = p.model.basis.z
					for action in [direction, "forward", "back"]:
						Input.action_release(action)
				await step()
				if i > release:
					check(p.model.basis.z.is_equal_approx(heading), "heading frozen on release")
				check(p.position.is_equal_approx(origin), "pivot stays in place")
				if i <= plant:
					check(m.clip == "crouch_turn_" + direction, "finish just the current step")
				else:
					check(m.clip == "crouch", "return to hold after plant")
				if i == 6:
					var lean := skeleton.get_bone_global_pose(chest).basis.y.x
					check(lean > .15 if lead == 0 else lean < -.15, "torso leads the turn")
				var swing := lead if i <= 12 else 1 - lead
				for side in 2:
					for j in 7:
						var height := sole(side,j).y - origin.y
						if side != swing or i % 12 == 0 or i > plant:
							worst = maxf(worst, absf(height))
						elif i % 12 == 6:
							check(height > .03, "swing shoe clears deck")
			check(m.blend == 1., "finish crouch blend")
	print("crouch turn support and recovery error mm ", worst * 1000.)
	check(worst < .001, "planted soles through turn and recovery")
	await prepare_turn()
	Input.action_press("left")
	await step(6)
	Input.action_release("left")
	Input.action_press("right")
	await step(6)
	check(m.clip == "crouch_turn_right" and is_equal_approx(m.seconds, .2),
			"reverse the twist without restarting the step")
	await step(13)
	check(m.clip == "crouch" and p.model.basis.z.x > .999, "held target stops stepping")
	Input.action_press("forward")
	await step(6)
	var diagonal: Vector3 = p.model.basis.z
	await step(6)
	check(m.clip == "crouch_turn_left" and p.model.basis.z.is_equal_approx(diagonal),
			"hold a diagonal while the shoe lands")
	await step()
	check(m.clip == "crouch", "no second step on a steady diagonal")
	for interrupt in ["jump", "tail_sweep", "crawl", "idle", "somersault"]:
		await prepare_turn()
		Input.action_press("right")
		await step(5)
		if interrupt != "jump":
			Input.action_release("right")
			await step()
		match interrupt:
			"jump", "somersault": Input.action_press("jump")
			"tail_sweep": Input.action_press("attack")
			"crawl": Input.action_press("forward")
			"idle": Input.action_release("crouch")
		await step()
		check(m.clip == interrupt, "interrupt turn with " + interrupt)
		for action in ["crouch", "attack", "jump", "right", "forward"]:
			Input.action_release(action)

func baby_crawl() -> void:
	await reset()
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -1.
	event(stick)
	await step(24)
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.
	event(trigger)
	var start: Vector3 = p.position
	await step(5)
	check(m.clip == "crouch_down" and p.speed > 0. and p.speed < p.run_speed,
			"crouch after movement coasts without drive")
	await step(50)
	var stop: Vector3 = p.position
	check(stop.z < start.z - 1. and p.speed < .001 and m.clip == "crouch", "slide to rest")
	stick.axis_value = 1.
	event(stick)
	await step(24)
	check(p.position.is_equal_approx(stop) and p.model.basis.z.z > .99 and "crawl" not in states,
			"turn in place without crossing neutral")
	stick.axis_value = .1
	event(stick)
	await step()
	stick.axis_value = .59
	event(stick)
	await step(20)
	check(m.clip == "crawl" and absf(p.speed - p.crawl_speed * .5) < .001,
			"one tick inside deadzone arms analog crawl")
	stick.axis_value = 1.
	event(stick)
	start = p.position
	var phase: float = m.seconds
	await step(80)
	check(absf(p.position.z - start.z - 2. * p.CRAWL_STRIDE) < .001 and
			absf(m.seconds - phase) < .001, "two crawl cycles at full tilt")
	stick.axis_value = 0.
	event(stick)
	await step()
	check(m.clip == "crouch" and p.speed < .001, "center returns to crouch without a fresh dip")
	stick.axis_value = -1.
	event(stick)
	await step()
	check(m.clip == "crawl" and m.blend > .99, "quick reversal keeps the low pose")
	await step(17)
	check(m.clip == "crawl" and p.model.basis.z.z < -.99, "crawl again in the opposite direction")
	trigger.axis_value = 0.
	event(trigger)
	await step(24)
	check(m.clip == "run", "release trigger to run")
	stick.axis_value = 0.
	event(stick)

	await reset()
	Input.action_press("crouch")
	await step()
	Input.action_press("forward")
	await step(12)
	check(m.clip == "crawl" and p.position.z < -.09, "move during the dip")
	var skeleton: Skeleton3D = m.skeleton
	var plant := Vector3.ZERO
	var drift := 0.0
	# Each paw supports half the cycle. Its wrist stays fixed in world space.
	await step(29)
	for i in 80:
		var bone := skeleton.find_bone("Paw.L" if i % 40 < 20 else "Paw.R")
		var wrist := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
		if i % 20 == 0:
			plant = wrist
		drift = maxf(drift, plant.distance_to(wrist))
		await step()
	print("crawl wrist drift mm ", drift * 1000.)
	check(drift < .001, "planted paws stay put for two full cycles")
	await tap("jump")
	check(m.clip == "jump", "ordinary jump from crawl")
	Input.action_release("crouch")

	await reset(Vector3(.9, 0., -3.))
	Input.action_press("crouch")
	await step(25)
	Input.action_press("right")
	await step(55)
	phase = m.seconds
	await step(10)
	check(m.clip == "crawl" and absf(p.position.x - 1.215) < .002 and absf(m.seconds - phase) < .001,
			"nose clears the wall and planted paws stop cycling")
	Input.action_release("crouch")

	await reset(Vector3(0., 0., -7.85))
	Input.action_press("crouch")
	await step(24)
	Input.action_press("forward")
	await step(48)
	stop = p.position
	phase = m.seconds
	await step(45)
	check(p.is_on_floor() and m.clip == "crawl" and stop.z >= -8. and stop.z < -7.99
			and p.position.is_equal_approx(stop) and absf(m.seconds - phase) < .001,
			"crawl stops at the lip with paws planted")
	Input.action_press("right")
	await step(30)
	check(p.is_on_floor() and p.position.x > .18 and p.position.z >= -8.,
			"diagonal crawl follows the edge")
	Input.action_release("right")
	Input.action_release("crouch")
	await step(15)
	check(not p.is_on_floor() and m.clip == "fall", "release crouch to run off the lip")

	await reset(Vector3(1.9, 0., -7.9))
	Input.action_press("crouch")
	await step(24)
	Input.action_press("forward")
	Input.action_press("right")
	await step(60)
	check(p.is_on_floor() and p.speed < .001 and p.position.x > 1.99 and p.position.z < -7.99,
			"crawl stops at a corner")
	Input.action_release("forward")
	Input.action_release("right")
	Input.action_press("back")
	Input.action_press("left")
	await step(30)
	check(p.is_on_floor() and p.position.x < 1.85 and p.position.z > -7.85,
			"crawl back from the corner without releasing crouch")
	Input.action_release("crouch")
	await reset()

func ground_pound() -> void:
	await reset()
	await tap("crouch")
	check(m.clip == "crouch_down", "no pound on the ground")
	Input.action_press("forward")
	await step(20)
	await tap("jump")
	await step(24)
	var apex: Vector3 = p.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Z
	key.pressed = true
	event(key)
	await step()
	key.pressed = false
	event(key)
	check(m.clip == "ground_pound" and p.velocity.is_zero_approx(), "Z above the runway")
	await step(10)
	await tap("crouch")
	await step(12)
	check(p.position.is_equal_approx(apex) and m.seconds > .38, "fixed tuck without restart")
	await step()
	check(p.velocity.y < -7. and m.clip == "ground_pound", "drop at frame 13")
	var landing: CPUParticles3D = p.get_node("LandDust")
	check(not landing.visible, "no landing dust on the way down")
	for i in 12:
		if p.is_on_floor():
			break
		await step()
	check(p.is_on_floor() and m.clip == "ground_pound_land" and m.seconds == 0., "impact tick")
	check(landing.visible and landing.global_position.distance_to(p.global_position) < .08,
			"ground pound kicks up dust on impact")
	check(absf(p.position.z - apex.z) < .001 and m.face.channels[0] == 7, "vertical hit and squint")
	await step(14)
	check(m.clip == "ground_pound_land" and p.speed == 0., "plant before running")
	await step(12)
	check(m.clip == "run" and p.speed > 2.79, "resume run")

	await reset(Vector3(-3., 1., -4.))
	check(m.clip == "fall", "fall above safety floor")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.
	event(trigger)
	await step()
	trigger.axis_value = 0.
	event(trigger)
	check(m.clip == "ground_pound", "left trigger while falling")
	await step(34)
	check(m.clip == "ground_pound" and m.finished() and p.velocity.y < -7., "hold on long fall")
	await step(9)
	check(m.clip == "ground_pound_land" and absf(p.position.y + 1.08) < .002, "lower floor hit")
	await step(36)
	check(m.clip == "idle", "pound recovery")
	await tap("jump")
	await tap("crouch")
	await step(24)
	check(m.clip == "ground_pound_land" and p.is_on_floor(), "low jump impact")
	await step(11)
	await tap("jump")
	await step(4)
	check(m.clip == "jump" and p.velocity.y > 0., "buffered exit after planting")
	await tap("crouch")
	await step(9)
	await tap("reset")
	await step(3)
	check(p.position.length() < .002 and m.clip == "idle", "reset mid-roll")

func run_off_side() -> void:
	await reset(Vector3(0,0,-2.))
	Input.action_press("left")
	for i in 60:
		await step()
		if not p.is_on_floor():
			break
	check(m.clip == "fall" and "run" in states, "run off runway")

func air_kick() -> void:
	var defaults := Vector2(p.air_kick_forward_distance, p.air_kick_height)
	var ticks := roundi(m.duration(&"air_kick") * 60.)
	for travel in [defaults, Vector2.ZERO, Vector2(.42, 0), Vector2(0, .36)]:
		await reset(Vector3(0, 0, 1.5))
		p.air_kick_forward_distance = travel.x
		p.air_kick_height = travel.y
		Input.action_press("forward")
		await step(12)
		await tap("jump")
		await step(35 if travel.y == 0.0 else 8)
		var start: Vector3 = p.position
		var facing: Vector3 = p.model.basis.z
		var drift := Vector3(p.velocity.x, 0, p.velocity.z)
		Input.action_release("forward")
		Input.action_press("back")
		for i in ticks:
			if i == 0 or i == 10:
				await tap("attack")
			else:
				await step()
			check(m.clip == "air_kick" and is_equal_approx(m.seconds, (i+1)/60.), "uninterrupted kick")
			check(p.model.basis.z.is_equal_approx(facing), "kick direction locked")
			check(is_equal_approx(p.velocity.z, drift.z), "kick preserves horizontal momentum")
			if travel.x == 0.:
				check(is_equal_approx(p.position.z, start.z + drift.z * m.seconds), "coast through kick")
			if travel.y == 0.:
				check(p.position.y == start.y, "kick holds height on descent")
		var finish: Vector3 = start + drift * m.seconds + facing * travel.x + Vector3.UP * travel.y
		check(p.position.distance_to(finish) < .0001, "kick adds travel to existing momentum")
		Input.action_release("back")
		Input.action_press("forward")
		await tap("attack")
		Input.action_release("forward")
		check(m.clip == "fall" and p.velocity.y < 0., "gravity resumes, no repeated lift")
		check(is_equal_approx(p.velocity.z, drift.z), "keep full speed after kick")
		await step(38)
		await tap("jump")
		await tap("attack")
		check(m.clip == "air_kick", "landing restores kick")
	p.air_kick_forward_distance = defaults.x
	p.air_kick_height = defaults.y

	await reset()
	Input.action_press("jump")
	await step(35)
	await tap("attack")
	check(m.clip == "air_kick" and p._flight_left == 0. and
			p.get_node("BrushTrails").mesh.get_surface_count() == 0, "kick ends tail flight")
	await step(ticks)
	check(m.clip == "fall", "holding jump cannot restart flight")
	Input.action_release("jump")

	await reset()
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(40)
	await tap("attack")
	check(m.clip == "air_kick", "kick at the somersault apex")
	for i in 90:
		if p.is_on_floor():
			break
		if m.clip == "air_kick":
			check(is_equal_approx(p.velocity.z, p.somersault_speed), "kick carries backward momentum")
		var landing := Vector3(p.position.x, 0, p.position.z)
		check(level.camera.is_position_in_frustum(landing), "high kick keeps landing in view")
		await step()
	check(p.is_on_floor(), "land after high kick")

	await reset(Vector3(.92, 0, -2))
	Input.action_press("right")
	Input.action_press("forward")
	await step(10)
	await tap("jump")
	var along_wall: float = p.velocity.z
	await tap("attack")
	await step(ticks - 1)
	check(m.clip == "air_kick" and absf(p.position.x - 1.485) < .002, "wall blocks kick travel")
	check(absf(p.velocity.x) < .001 and is_equal_approx(p.velocity.z, along_wall),
			"kick keeps only momentum along the wall")

func aerial_moves() -> void:
	var requests := []
	var record := func(): requests.append(m.clip)
	p.aerial_attack_requested.connect(record)
	await run_off_side()
	await step(18)
	Input.action_release("left")
	await tap("tail_whip")
	check(requests == [&"fall"] and m.clip == "air_kick", "air attack input during free fall")
	await tap("jump")
	check(m.clip == "jump" and is_equal_approx(p.velocity.y, p.launch_speed),
			"unused jump survives a long drop")
	check(not p.get_node("JumpDust").visible, "no takeoff dust in midair")
	await step(34)
	await tap("jump")
	check(m.clip == "fall" and p.velocity.y < 0., "no second jump on descent")
	await step(38)
	check(p.is_on_floor(), "land after recovery jump")
	await tap("jump")
	check(m.clip == "jump", "landing restores jump")

	await reset(Vector3(0,0,3.98))
	p.take_damage()
	await step(7)
	check(m.clip == "fall", "recoil pushed Pip off runway")
	await tap("jump")
	check(m.clip == "jump" and p.velocity.y > 4., "jump after knockback")

	await reset(Vector3(0,0,3.98))
	p.take_damage()
	await step(10)
	Input.action_press("forward")
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(40)
	check("roll" in states and p.is_on_floor() and p.position.z < 3. and absf(p.position.y) < .01,
			"leap back onto the runway after knockback")

	await run_off_side()
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(5)
	await tap("crouch")
	check(m.clip == "ground_pound", "fresh crouch pounds during leap")

	await reset()
	Input.action_press("forward")
	await step(20)
	await tap("jump")
	await step(34)
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	check(m.clip == "ground_pound", "spent jump cannot become a leap on descent")

	for lead in [0, 3]:
		await run_off_side()
		Input.action_press("crouch")
		await step(lead)
		await tap("jump")
		check(m.clip == "dive" and p.velocity.x < -p.run_speed, "leap from a running fall")
		check(not p.get_node("JumpDust").visible, "no dive dust in midair")
		await step(8)
		await tap("jump")
		Input.action_release("crouch")
		check(m.clip == "jump" and p.velocity.y > 4. and p.velocity.x < -p.run_speed,
				"jump out of leap with crouch held and keep momentum")
		await step(4)
		await tap("jump")
		check(p.velocity.y < p.launch_speed - .4, "leap only gives one jump")

	await reset()
	PADS.bind_buttons({test_pad: PADS.N64})
	Input.action_press("forward")
	await step(18)
	Input.action_press("crouch")
	await press_button(JOY_BUTTON_A)
	Input.action_release("crouch")
	await step(22)
	await press_button(JOY_BUTTON_B)
	check(requests == [&"fall", &"dive"] and m.clip == "air_kick", "N64 B during leap")
	await press_button(JOY_BUTTON_A)
	check(m.clip == "jump" and p.velocity.y > 4., "jump out of descending ground leap")
	PADS.bind_buttons({test_pad: PADS.STANDARD})
	await tap("crouch")
	check(m.clip == "ground_pound", "pound after jumping out of leap")
	p.aerial_attack_requested.disconnect(record)

	await run_off_side()
	await tap("crouch")
	check(m.clip == "ground_pound" and p.velocity.is_zero_approx(), "pound from running fall")
	await step(12)
	await tap("jump")
	check(m.clip == "ground_pound", "committed pound cannot be cancelled")

func tail_flight() -> void:
	await reset()
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	event(button)
	await step(27)
	var apex: Vector3 = p.position
	check(m.clip == "jump" and p.velocity.y > 0.0 and p.velocity.y <= p.gravity / 60. + .00001,
			"unmodified rise to the apex")
	if p.tail_count == 1:
		await step(2)
		check(m.clip == "fall" and p.velocity.y < 0., "single tail falls after apex")
		await step(60)
		check(p.is_on_floor() and p._flight_left == 0.0 and "flight" not in states,
				"held jump never starts one-tail flight")
		button.pressed = false
		event(button)
		await step()
		return
	for i in 120:
		await step()
		check(m.clip == "flight", "two full seconds from apex")
		check(level.camera.is_position_in_frustum(p.position + Vector3.UP * 1.43)
				and level.camera.is_position_in_frustum(Vector3.ZERO), "flight camera framing")
		if i == 59:
			check(absf(p.position.y - apex.y - 1.2) < .001, "half hold, half height")
	check(p.position.distance_to(apex + Vector3.UP * 2.4) < .001, "vertical flight")
	check(p.get_node("BrushTrails").mesh.get_surface_count() == 2, "both brushes spinning")
	await step()
	check(m.clip == "fall" and p.velocity.y < 0., "drop immediately on timeout")
	await step(60)
	check(p.is_on_floor() and states.count(&"flight") == 1, "held jump cannot repeat")
	button.pressed = false
	event(button)
	await step()
	Input.action_press("jump")
	await step(27)
	check(m.clip == "jump", "new jump after landing")
	Input.action_press("forward")
	var origin: Vector3 = p.position
	await step(120)
	check(p.position.distance_to(origin + Vector3(0.,2.4,-8.)) < .001, "full stick range and rise")
	Input.action_release("forward")
	Input.action_release("jump")
	await step()
	check(p.speed < .001 and m.clip == "fall", "no powered drift after release")

	await reset()
	Input.action_press("jump")
	await step(12)
	Input.action_release("jump")
	await step()
	Input.action_press("jump")
	await step(22)
	check(m.clip == "fall" and "flight" not in states, "re-press during ascent cannot arm flight")
	Input.action_release("jump")

	await reset()
	Input.action_press("jump")
	await step(37)
	var height: float = p.position.y
	Input.action_release("jump")
	await step()
	check(m.clip == "fall" and p.position.y < height, "release cancels on next physics step")
	check(p.get_node("BrushTrails").mesh.get_surface_count() == 0, "release clears trails")
	Input.action_press("jump")
	await step(12)
	check(m.clip == "fall" and states.count(&"flight") == 1, "no restart in air")
	Input.action_release("jump")

	await reset()
	p.flight_duration = .425
	p.flight_height = .85
	p.flight_distance = 3.4
	p.launch_speed = 3.0
	level.yaw = PI * .5
	Input.action_press("jump")
	await step(20)
	check(m.clip == "jump", "custom launch rise")
	origin = p.position
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -.59 # Half travel after the 0.18 dead zone.
	event(stick)
	await step(12)
	check(m.clip == "flight" and p.position.distance_to(origin + Vector3(-.8,.4,0.)) < .001,
			"camera-relative half stick")
	stick.axis_value = 0.
	event(stick)
	await step(14)
	check(m.clip == "flight" and p.position.distance_to(origin + Vector3(-.8,.85,0.)) < .001,
			"neutral stick stops travel, partial last tick preserves height")
	await step()
	check(m.clip == "fall", "custom duration")
	Input.action_release("jump")
	p.flight_duration = 2.
	p.flight_height = 2.4
	p.flight_distance = 8.
	p.launch_speed = 4.05

	await reset()
	Input.action_press("jump")
	await step(39)
	await tap("crouch")
	check(m.clip == "ground_pound" and p.velocity == Vector3.ZERO, "ground pound interrupts flight")
	Input.action_release("jump")
	await reset()

func held_dives() -> void:
	# The safety floor has room for three full dives at course speed.
	await reset(Vector3(-4,-1.08,6))
	PADS.bind_buttons({test_pad: PADS.N64})
	Input.action_press("forward")
	await step(20)
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.
	event(trigger)
	states.clear()
	# Hold Z + A through two rolls, then release just A during the third dive.
	await press_button(JOY_BUTTON_A, 130)
	check(states == [&"dive", &"roll", &"dive", &"roll", &"dive"],
			"held N64 Z + A chains three dives")
	await step(65)
	check(m.clip == "run" and states.count(&"dive") == 3, "release jump to run out of roll")
	trigger.axis_value = 0.
	event(trigger)
	PADS.bind_buttons({test_pad: PADS.STANDARD})

func roll_steering() -> void:
	await reset(Vector3(-4,-1.08,6))
	Input.action_press("forward")
	await step(20)
	Input.action_press("crouch")
	Input.action_press("jump")
	await step()
	Input.action_release("forward")
	Input.action_press("left")
	await step(37)
	check(m.clip == "roll" and m.seconds == 0. and absf(p.position.x + 4.) < .002,
			"side input leaves the airborne dive straight through touchdown")
	var contact: Vector3 = p.position
	await step()
	var first_turn := Vector3.FORWARD.angle_to(p.velocity)
	await step(7)
	var midway := Vector3.FORWARD.angle_to(p.velocity)
	check(first_turn > 0. and first_turn < deg_to_rad(4.) and
			midway > deg_to_rad(35.) and midway < deg_to_rad(65.),
			"ease into a curved roll before facing left")
	await step(8)
	check(m.clip == "roll" and p.position.x < contact.x - 1.
			and p.velocity.is_equal_approx(Vector3.LEFT * p.dive_speed),
			"roll turns with the stick and carries dive speed")
	# Adjust the stick again as Pip slows to a run.
	Input.action_press("forward")
	await step(9)
	var diagonal := (Vector3.LEFT + Vector3.FORWARD).normalized()
	check(m.clip == "dive" and p.velocity.dot(diagonal) > p.dive_speed - .01,
			"chained dive follows the final roll heading")
	Input.action_release("jump")
	Input.action_release("crouch")

	# A light tilt should give a small correction, then coast on release.
	await reset(Vector3(-4,-1.08,6))
	Input.action_press("forward")
	await step(20)
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	Input.action_release("forward")
	await step(37)
	Input.action_press("left", .5)
	await step(8)
	var corrected: Vector3 = p.velocity.normalized()
	var partial := Vector3.FORWARD.angle_to(corrected)
	check(partial > 0. and partial < midway * .7, "light tilt steers a wider arc")
	Input.action_release("left")
	await step(8)
	check(m.clip == "roll" and corrected.dot(p.velocity.normalized()) > .999,
			"centering the stick holds the corrected heading")

func somersault() -> void:
	await reset()
	# Press both together from idle and keep holding through contact.
	var crouch := InputEventKey.new()
	crouch.physical_keycode = KEY_Z
	var jump := InputEventKey.new()
	jump.physical_keycode = KEY_SPACE
	for key in [crouch, jump]:
		key.pressed = true
		event(key)
	await step()
	check(m.clip == "somersault" and p.velocity.y > 6., "stationary Z + Space")
	var peak := 0.
	var lowest := 0.
	for i in 100:
		if p.is_on_floor():
			break
		peak = maxf(peak, p.position.y)
		var screen: Vector2 = level.camera.unproject_position(Vector3(0, 0, 1.15))
		lowest = maxf(lowest, screen.y)
		check(p.velocity.z > 0. and absf(p.velocity.x) < .001, "backward only")
		await step()
	print("somersault peak ",peak," travel ",p.position.z," lowest landing pixel ",lowest)
	check(peak > 2.2 and peak < 2.3 and absf(p.position.z - 1.14) < .03, "high, short arc")
	check(lowest < 240., "landing in chase view")
	check(m.clip == "somersault_land" and m.seconds == 0. and p.velocity.is_zero_approx(), "contact")
	check(p.get_node("JumpDust").visible and p.get_node("LandDust").visible, "both bursts")
	await step(12)
	check(m.clip == "crouch_down" and p.is_on_floor(), "hold returns to crouch without repeating")
	for key in [crouch, jump]:
		key.pressed = false
		event(key)

	for side in [-1., 1.]:
		await reset()
		Input.action_press("crouch")
		await step(25)
		await tap("jump")
		Input.action_release("crouch")
		var action := "right" if side > 0. else "left"
		Input.action_press(action)
		await step(38)
		Input.action_release(action)
		var back: Vector3 = -p.model.basis.z
		check(back.x * side > .5 and back.z > .8, "bounded turn")
		await tap("jump")
		check(m.clip == "somersault" and p.velocity.y < 1., "one jump per flip")
		await step(42)
		check(Vector3(p.velocity.x, 0, p.velocity.z).normalized().is_equal_approx(back), "travel follows back")
		await step(6)
		check(m.clip == "somersault_land" and p.position.x * side > .5 and
				(-p.model.basis.z).is_equal_approx(back), "keep heading through touchdown")
		if side > 0.:
			await step(43)
			check(m.clip == "idle", "settle")
		else:
			await step(6)
			await tap("jump")
			await step(3)
			check(m.clip == "jump" and p.velocity.y > 3., "buffer out of plant")

	# Jump onto the 1.72 m wall while facing across the runway.
	await reset()
	p.reset_at(Vector3(1.0,0,-3), PI/2.)
	await step(3)
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(68)
	check(m.clip == "somersault_land" and absf(p.position.y - 1.72) < .002, "high landing")

	await reset(Vector3(0,0,3.6))
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(88)
	check(m.clip == "somersault" and m.finished() and not p.is_on_floor(), "hold on long drop")
	await step(12)
	check(m.clip == "somersault_land" and absf(p.position.y + 1.08) < .002, "lower landing")

	await reset()
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(38)
	await tap("crouch")
	check(m.clip == "ground_pound" and p.velocity.is_zero_approx(), "fresh crouch cancels into pound")
	await reset()

func dive_roll() -> void:
	await reset()
	Input.action_press("walk")
	Input.action_press("forward")
	await step(20)
	Input.action_press("crouch")
	await tap("jump")
	await step(4)
	Input.action_release("crouch")
	check(m.clip == "jump" and p.velocity.y > 3., "ordinary jump from walk")

	await reset(Vector3(0,0,-6.5))
	Input.action_press("forward")
	await step(18)
	var start: Vector3 = p.position
	var crouch := InputEventKey.new()
	crouch.physical_keycode = KEY_Z
	var jump := InputEventKey.new()
	jump.physical_keycode = KEY_SPACE
	for key in [crouch, jump]:
		key.pressed = true
		event(key)
	await step()
	check(m.clip == "dive" and p.velocity.y > 0. and p.speed > p.run_speed, "running Z + Space")
	check(p.get_node("JumpDust").visible and not p.get_node("LandDust").visible, "dive takeoff")
	for i in 45:
		if p.is_on_floor():
			break
		check(m.clip == "dive", "stay in dive until collision")
		if p.position.z > -9.6:
			for x in [-1.35, 1.35]:
				var lip: Vector2 = level.camera.unproject_position(Vector3(x,0,-9.6))
				check(Rect2(0,0,320,240).has_point(lip), "receiver in view during dive")
		await step()
	check(p.is_on_floor() and m.clip == "roll" and m.seconds == 0., "roll on contact tick")
	var contact: Vector3 = p.position
	print("dive travel ", start.z - contact.z, " touchdown ", contact)
	check(contact.z < -9.6 and absf(contact.y) < .002, "dive across gap")
	var dust: CPUParticles3D = p.get_node("LandDust")
	check(dust.visible and absf(dust.global_position.z - contact.z + .26) < .002, "dust under paws")
	check(p.speed > p.run_speed, "carry through impact")
	await step(24)
	check(m.clip == "roll" and absf(m.seconds - .4) < .001 and p.position.z < contact.z - 1.5,
			"roll through shoe plant")
	await step()
	check(m.clip == "dive" and p.velocity.y > 0., "held Z + Space dives again after the plant")
	crouch.pressed = false
	event(crouch)
	await step(65)
	check(m.clip == "run" and states.count(&"dive") == 2, "release crouch to run out of roll")
	jump.pressed = false
	event(jump)

	for pad in ["DualSense", "Nintendo Switch Pro Controller", "Nintendo N64 Controller"]:
		await reset(Vector3(0,0,-2.))
		PADS.bind_buttons({test_pad: PADS.layout(pad, {})})
		Input.action_press("left")
		await step(18)
		var trigger := InputEventJoypadMotion.new()
		trigger.axis = JOY_AXIS_TRIGGER_LEFT
		trigger.axis_value = 1.
		event(trigger)
		await step(3)
		check(m.clip == "crouch_down" and p.speed > 2., pad + " crouch carries the run")
		await press_button(JOY_BUTTON_B if "Switch" in pad else JOY_BUTTON_A)
		trigger.axis_value = 0.
		event(trigger)
		Input.action_release("left")
		check(m.clip == "dive" and p.velocity.x < -4., pad + " trigger plus jump")
		await step(42)
		check(m.clip == "dive" and m.finished() and p.velocity.y < 0., "hold on a longer drop")
		await step(14)
		check(m.clip == "roll" and p.is_on_floor() and absf(p.position.y + 1.08) < .002,
				"roll on safety floor")
		await step(45)
		check(m.clip == "idle" and p.speed < .01, "roll to rest without stick input")
		await reset()
		trigger.axis_value = 1.
		event(trigger)
		await step(5)
		await press_button(JOY_BUTTON_B if "Switch" in pad else JOY_BUTTON_A)
		trigger.axis_value = 0.
		event(trigger)
		check(m.clip == "somersault" and p.velocity.z > 0., pad + " stationary trigger plus jump")
	PADS.bind_buttons({test_pad: PADS.STANDARD})

	await reset()
	Input.action_press("forward")
	await step(18)
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(57)
	check(m.clip == "roll", "rolling before buffered exit")
	await tap("jump")
	check(m.clip == "roll", "finish tuck before jumping")
	await step(5)
	check(m.clip == "jump" and p.velocity.y > 3., "buffered jump out of roll")

	await reset(Vector3(-1.25,0,-2.))
	Input.action_press("right")
	await step(18)
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	Input.action_release("right")
	await step(36)
	check(absf(p.position.x - 1.08) < .01 and p.speed < .01, "dive leaves room at wall")
	await step(12)
	check(m.clip == "roll" and p.position.x < 1.10, "wall stops roll travel")
	await tap("reset")
	await step(3)
	check(m.clip == "idle" and p.position.length() < .002, "reset during roll")

	await reset(Vector3(0,0,-3.))
	Input.action_press("forward")
	await step(18)
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(62)
	check("roll" in states and m.clip == "fall" and p.velocity.y < 0., "rolling off a ledge")
	await step(24)
	check(m.clip == "land" and p.position.y < -1., "normal landing after leaving the lip")

class DamageTarget extends Area3D:
	var received: Array[int] = []

	func take_damage(amount: int) -> void:
		received.append(amount)

func attack_target(point: Vector3, radius := 0.1) -> DamageTarget:
	var target := DamageTarget.new()
	target.collision_layer = 8
	target.collision_mask = 0
	var collider := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	collider.shape = sphere
	target.add_child(collider)
	target.position = point
	level.add_child(target)
	return target

func moving_attacks(move: StringName) -> void:
	var sweep := move == &"tail_sweep"
	var setting := String(move) + "_damage"
	var damage: int = p.get(setting)
	p.set(setting, 4)
	var hits := []
	var whips := []
	var record_whip := func(target): whips.append(target)
	p.tail_whip_hit.connect(record_whip)
	var record := func(target, attack, amount):
		check(attack == move and amount == 4, move + " damage and event")
		check(m.seconds >= .19999 and m.seconds <= .43334, move + " active window")
		hits.append(target)
	p.attack_hit.connect(record)
	for gait in ["walk", "run"]:
		await reset(Vector3(0,0,2))
		Input.action_press("forward")
		if gait == "walk":
			Input.action_press("walk")
		await step(30)
		var pace: float = p.walk_speed if gait == "walk" else p.run_speed
		var origin: Vector3 = p.position
		var front := origin + Vector3.FORWARD * (pace * 17.0 / 60.0 + .78)
		var low := attack_target(front + Vector3.UP * .05, .04)
		var high := attack_target(front + Vector3.UP * .39, .04)
		var wide := attack_target(front + Vector3(.92,.05,0), .04)
		hits.clear()
		whips.clear()
		if sweep:
			Input.action_press("crouch")
		Input.action_press("attack")
		var clip: String = move + "_" + gait
		for i in 36:
			await step()
			if i == 1 and gait == "walk":
				Input.action_release("crouch")
			check(absf(p.speed - pace) < .001, clip + " carries speed")
			if i <= 30:
				check(m.clip == clip and absf(m.seconds - i/60.) < .00001,
						clip + " clock")
			else:
				check(m.clip == gait, clip + " returns to stride")
		var expected := low if sweep else high
		check(hits == [expected] and expected.received == [4], clip + " hits once at correct height")
		check(whips == ([] if sweep else [high]), clip + " whip signal")
		for target in [low, high, wide]:
			target.queue_free()
		Input.action_release("attack")
		Input.action_release("crouch")
	p.attack_hit.disconnect(record)
	p.tail_whip_hit.disconnect(record_whip)
	p.set(setting, damage)

	await reset(Vector3(0,0,2))
	Input.action_press("forward")
	await step(26)
	if sweep:
		Input.action_press("crouch")
		await step(2)
	await tap("attack")
	Input.action_release("crouch")
	Input.action_press("left")
	await step(16)
	check(m.clip == move + "_run" and p.velocity.x < -1., move + " steering")
	await tap("jump")
	check(m.clip == "jump" and p.get_node("BrushTrails").mesh.get_surface_count() == 0,
			move + " jump cancel")

	await reset(Vector3(0,0,-2))
	Input.action_press("right")
	await step(15)
	if sweep:
		Input.action_press("crouch")
	await tap("attack")
	Input.action_release("crouch")
	await step(21)
	check(m.clip == move + "_run" and p.is_on_wall() and p.speed < .01, move + " respects walls")

	await reset(Vector3(0,0,-5))
	Input.action_press("forward")
	await step(23)
	if sweep:
		Input.action_press("crouch")
	await tap("attack")
	Input.action_release("crouch")
	await step(20)
	check(m.clip == "fall" and p.get_node("BrushTrails").mesh.get_surface_count() == 0,
			move + " off a ledge cancels the strike")

func combat() -> void:
	await reset()
	var moves := [&"tail_whip", &"tail_sweep", &"dive", &"roll", &"ground_pound", &"air_kick"]
	var defaults := {}
	for i in moves.size():
		var setting: String = moves[i] + "_damage"
		defaults[setting] = p.get(setting)
		p.set(setting, 3 + i)
	var hits := []
	var record := func(target, attack, damage):
		check(damage == p.get(attack + "_damage"), "configured damage for " + attack)
		hits.append([target, attack])
	p.attack_hit.connect(record)

	var high := attack_target(Vector3(.8, .87, -.1), .04)
	var low := []
	for i in 8:
		low.append(attack_target(Vector3(0, .05, .64).rotated(Vector3.UP, i * PI / 4), .04))
	await tap("tail_whip")
	await step(42)
	check(hits == [[high, &"tail_whip"]] and high.received == [3], "expanded whip stays above floor")
	await reset()
	hits.clear()
	Input.action_press("crouch")
	await step(23)
	Input.action_press("attack")
	await step(12)
	check(m.clip == "tail_sweep" and hits.is_empty(), "low wind-up")
	await step(6)
	check(p.get_node("BrushTrails").mesh.get_surface_count() == mini(p.tail_count, 2), "low trails")
	await step(36)
	Input.action_release("attack")
	check(m.clip == "crouch" and p.position.length() < .001, "pivot and return to crouch")
	check(hits.size() == low.size() and high.received == [3], "only floor targets in sweep")
	for target in low:
		check(target.received == [4] and [target, &"tail_sweep"] in hits, "one hit around low arc")
	hits.clear()
	await tap("attack")
	Input.action_release("crouch")
	await step(6)
	await tap("jump")
	await step(22)
	check(hits.is_empty() and m.clip == "jump", "jump cancels the low strike")
	for target in low + [high]:
		target.queue_free()

	await reset()
	Input.action_press("forward")
	await step(18)
	var start: Vector3 = p.position
	# At the default speed, contact is 38 ticks from launch. The impact
	# target sits just outside the descending face sphere, beside the muzzle.
	var contact: Vector3 = start + Vector3.FORWARD * (38. * p.dive_speed / 60.)
	var ascent := attack_target(start + Vector3(0, 1.18, -1.), .05)
	var face := attack_target(start + Vector3(0, .92, -2.60), .05)
	var landing := attack_target(contact + Vector3(.29, .28, -.38), .02)
	var body := attack_target(contact + Vector3(0, .36, -1.1), .045)
	var outside := attack_target(contact + Vector3(.36, .36, -1.1), .045)
	Input.action_press("crouch")
	await tap("jump")
	Input.action_release("crouch")
	await step(17)
	check(hits.is_empty() and m.clip == "dive", "dive ascent inactive")
	await step(19)
	check(hits == [[face, &"dive"]] and face.received == [5], "face hits on descent")
	await step()
	check(m.clip == "roll" and landing.received == [5], "larger face hit on touchdown")
	for i in 24:
		p.take_damage()
		await step()
		check(m.clip == "roll" and p._recoil == 0., "immune through roll")
	check(hits.size() == 3 and body.received == [6] and [body, &"roll"] in hits,
			"torso hits once, no repeat of dive damage")
	check(outside.received.is_empty() and ascent.received.is_empty(), "roll excludes tails")
	await step()
	p.take_damage()
	await step()
	check(m.clip == "hurt", "damage resumes on roll exit")
	for target in [ascent, face, landing, body, outside]:
		target.queue_free()

	await reset()
	hits.clear()
	var floor_target := attack_target(Vector3(-.85, .13, 0))
	await tap("jump")
	await step(20)
	await tap("crouch")
	await step(25)
	check(hits.is_empty(), "no early ground pound")
	await step(22)
	check(hits == [[floor_target, &"ground_pound"]] and floor_target.received == [7],
			"ground pound impact")
	floor_target.queue_free()

	await reset()
	hits.clear()
	await tap("jump")
	await step(17)
	var front := attack_target(p.position + Vector3(-.18, .72, -.57), .04)
	var above := attack_target(p.position + Vector3(0, 1.55, 0), .05)
	var behind := attack_target(p.position + Vector3(-.18, 1.32, .37), .04)
	var below := attack_target(p.position + Vector3(0, .15, 0), .04)
	await tap("attack")
	await step(3)
	check(hits.is_empty(), "no hit before leg extension")
	await step(28)
	check(hits == [[front, &"air_kick"], [above, &"air_kick"], [behind, &"air_kick"]],
			"shoe strikes front, overhead and behind in order")
	check(above.received == [8] and below.received.is_empty(), "single kick hit, no body damage")
	for target in [front, above, behind, below]:
		target.queue_free()
	p.attack_hit.disconnect(record)
	for setting in defaults:
		p.set(setting, defaults[setting])

func tail_whip() -> void:
	await reset()
	var rear := attack_target(Vector3(0, .49, .5))
	var near := attack_target(Vector3(0, .61, -.76))
	var far := attack_target(Vector3(0, .61, -1.65))
	var hits := []
	var record := func(target):
		check(m.clip == "tail_whip" and m.seconds >= .199 and m.seconds <= .434, "brush timing")
		hits.append(target)
	p.tail_whip_hit.connect(record)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_X
	key.pressed = true
	event(key)
	await step(9)
	check(m.clip == "tail_whip" and p.position.length() < .001 and hits.is_empty(), "X wind-up")
	await step(4)
	check(hits == [rear], "first active tick catches the rear target")
	await step(6)
	check(hits == [rear, near] and m.face.channels[0] == 4, "forward strike")
	check(p.get_node("BrushTrails").mesh.get_surface_count() == mini(p.tail_count, 2), "whip trails")
	await step(30)
	key.pressed = false
	event(key)
	print("tail whip displacement ", p.position, " targets ", hits.size())
	check(m.clip == "idle" and p.position.distance_to(Vector3(0,0,-.5)) < .001, "one lunge per press")
	check(hits == [rear, near] and p.model.basis.z.z < -.999, "single hit and stable heading")
	check(p.get_node("BrushTrails").mesh.get_surface_count() == 0, "trails clear after spin")

	await reset()
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.
	event(trigger)
	await step()
	trigger.axis_value = 0.
	event(trigger)
	check(m.clip == "idle", "right trigger unused")
	await tap("attack")
	await step(10)
	await tap("tail_whip")
	await step(16)
	check(hits == [rear, near, rear, near] and p.position.z < -.49, "new swing hits again, no restart mid-spin")
	await tap("jump")
	check(m.clip == "jump" and is_equal_approx(p.velocity.y, p.launch_speed), "jump immediately at plant")
	await tap("tail_whip")
	check(m.clip == "air_kick", "right trigger action becomes a kick in midair")

	await reset()
	hits.clear()
	await tap("tail_whip")
	await step(4)
	await tap("jump")
	check(m.clip == "jump" and not p.is_on_floor() and p.speed < .001, "cancel before push")
	await step(16)
	check(hits.is_empty() and absf(p.position.z) < .001, "cancelled wind-up never lunges or hits")

	await reset()
	await tap("tail_whip")
	await step(12)
	check(hits == [rear], "cancel between the two brush contacts")
	await tap("jump")
	check(m.clip == "jump" and is_equal_approx(p.velocity.y, p.launch_speed), "jump on the cancel tick")
	check(p.get_node("BrushTrails").mesh.get_surface_count() == 0, "jump clears active trails")
	await step(16)
	check(hits == [rear] and m.clip == "jump", "cancel stops further hits")
	rear.queue_free()
	near.queue_free()
	far.queue_free()
	hits.clear()

	await reset()
	var behind_wall := attack_target(Vector3(2.12,.61,-1.35))
	p.reset_at(Vector3(1.25,0,-1.35), -PI*.5)
	await step(3)
	await tap("tail_whip")
	await step(30)
	check(absf(p.position.x-1.485)<.002 and hits.is_empty(), "wall blocks lunge and hit")
	behind_wall.queue_free()
	p.tail_whip_hit.disconnect(record)

	await reset(Vector3(0,0,-7.94))
	await tap("tail_whip")
	await step(32)
	check(m.clip == "fall" and p.velocity.y < 0., "whip off lip falls")
	await step(35)
	check(p.is_on_floor() and p.position.y < -1., "whip to safety floor")
	await reset()
	Input.action_press("forward")
	await step(18)
	await tap("tail_whip")
	await step(16)
	check(m.clip == "tail_whip_run" and p.speed > 2.79, "keep running through whip")
	await step(25)
	check(m.clip == "run" and p.speed > 2.79, "run out of spin")
	await tap("tail_whip")
	await step(16)
	p.take_damage()
	await step()
	check(m.clip == "hurt" and p.get_node("BrushTrails").mesh.get_surface_count()==0, "hurt cancels sweep")
	await reset()
	await tap("tail_whip")
	await step(16)
	await tap("reset")
	await step(2)
	check(m.clip == "idle" and p.position.length()<.002, "reset mid-spin")

func bindings() -> void:
	await reset()
	var key := InputEventKey.new()
	Input.action_press("crouch")
	key.physical_keycode = KEY_C
	key.pressed = true
	event(key)
	await step()
	check(m.clip == "celebrate", "keyboard Z + C")
	Input.action_release("crouch")
	key.pressed = false
	event(key)
	await step()
	key.physical_keycode = KEY_W
	key.pressed = true
	event(key)
	await step(15)
	check(p.speed > 2.79, "keyboard W")
	key.pressed = false
	event(key)
	await step(30)
	var joy := InputEventJoypadMotion.new()
	joy.axis = JOY_AXIS_LEFT_Y
	joy.axis_value = -.65
	event(joy)
	await step(40)
	check(absf(p.speed-1.605)<.002, "analog axis")
	await press_button(JOY_BUTTON_A)
	check(m.clip=="jump" and p.velocity.y>4., "south button")
	joy.axis_value = 0.
	event(joy)
	await step(60)

func corners() -> void:
	for x in [-1.87,1.87]:
		await reset(Vector3(x,0,-5.65))
		Input.action_press("forward")
		await step(40)
		await tap("jump")
		await step(60)
		check(p.is_on_floor() and p.position.y > -.01 and p.position.z < -9.85, "corner")
	await reset(Vector3(-1.72,0,-3.0))
	Input.action_press("left")
	Input.action_press("walk")
	await step(35)
	check(m.clip == "fall" and "jump" not in states, "walk directly into fall")
	await step(36)
	check(p.is_on_floor() and p.position.y < -1., "side landing")
	await tap("distance")
	Input.action_press("pan_right")
	await step(142)
	check(level.distant, "distant orbit")
