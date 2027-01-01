extends SceneTree

const PLAYER = preload("res://pip/Pip.tscn")
const SOURCE = preload("res://tests/poses.json")
const TICKS := {"idle":60,"walk":24,"run":16,"crawl":20,"flight":24,"fall":24,"idle_fidget":54,
	"kitsunebi":12,"coat_struggle":42,"coat_release":42,"talisman_dance":75,
	"skid":26,"jump":12,"land":18,"hurt":23,"celebrate":48,"air_kick":16,
	"ground_pound":16,"ground_pound_land":18,"tail_whip":20,"tail_whip_walk":20,"tail_whip_run":20,
	"tail_sweep":20,"tail_sweep_walk":20,"tail_sweep_run":20,"dive":18,"roll":22,
	"crouch_down":9,"crouch":48,
	"somersault":42,"somersault_land":20,"crouch_turn_left":12,"crouch_turn_right":12}
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var p = PLAYER.instantiate()
	if OS.get_cmdline_user_args().size():
		p.tail_count = int(OS.get_cmdline_user_args()[0])
	root.add_child(p)
	var motion = p.motion
	var s: Skeleton3D = motion.skeleton
	var extra: int = p.tail_count - 2
	var surfaces := 0
	var triangles := 0
	var bounds := AABB()
	var uv_faces := 0
	var soles := {}
	var min_shade := 1.0
	check(s.get_bone_count() == 38 + absi(extra)*5 and s.get_bone_name(0) == "Root", "skeleton")
	for m in s.get_children():
		var mesh: Mesh = m.mesh
		surfaces += mesh.get_surface_count()
		bounds = bounds.merge(mesh.get_aabb())
		var arr := mesh.surface_get_arrays(0)
		var n: int = arr[Mesh.ARRAY_VERTEX].size()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		triangles += idx.size()/3
		for a in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
			check(arr[a] != null and arr[a].size() == n, m.name + " attribute")
		for i in n:
			var shade: Color = arr[Mesh.ARRAY_COLOR][i]
			min_shade = minf(min_shade, minf(shade.r, minf(shade.g, shade.b)))
			var v: Vector3 = arr[Mesh.ARRAY_VERTEX][i]
			if absf(v.y) < .0001:
				var foot := "Foot.L" if v.x > 0 else "Foot.R"
				var bind: int = arr[Mesh.ARRAY_BONES][4*i]
				check(m.skin.get_bind_name(bind)==foot and arr[Mesh.ARRAY_WEIGHTS][4*i]==1., "sole skin")
				sole_probe(v, foot)
				soles[v] = true
			var sum := 0.0
			for j in 4:
				sum += arr[Mesh.ARRAY_WEIGHTS][i*4+j]
			check(absf(sum - 1.0) < 0.0001, "weights")
		var uv = arr[Mesh.ARRAY_TEX_UV2]
		check((uv != null) == (m.name == "Head"), "UV2 assignment")
		if uv != null:
			for i in range(0, idx.size(), 3):
				if uv[idx[i]] != Vector2(0,1):
					uv_faces += 1
	print("triangles ", triangles," surfaces ", surfaces," bones ",s.get_bone_count(),
		" UV2 active ",uv_faces," y ",bounds.position.y," to ",bounds.end.y)
	check(soles.size()==14 and absf(min_shade - .625)<.005,"sole pins and PipShade")
	check(triangles == 999 + extra*78 and surfaces == 15 + extra and uv_faces == 80, "topology")
	check(absf(bounds.end.y-1.382)<0.0001 and absf(bounds.position.y)<0.0001, "height")
	check(motion.get_animation_list().size() == TICKS.size(), "clip count")
	for key in TICKS:
		var a: Animation = motion.get_animation(key)
		var loop: bool = key in ["idle", "walk", "run", "fall", "crouch", "crawl", "flight",
				"crouch_turn_left", "crouch_turn_right"]
		check(a.loop_mode == (Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE), key+" loop")
		check(absf(a.length - TICKS[key]/30.0)<0.000001, key + " duration")
		check(a.get_track_count() == s.get_bone_count()*3, key + " TRS")
		for i in a.get_track_count():
			var last := a.track_get_key_count(i) - 1
			check(last == TICKS[key]*2 and absf(a.track_get_key_time(i,last)-a.length)<0.00001, key+" keys")
			if loop:
				check(a.track_get_key_value(i,0).is_equal_approx(a.track_get_key_value(i,last)), key+" seam")
		var worst := 0.0
		var bone := ""
		for t in SOURCE.data.clips[key]:
			motion.seek_clip(key, float(t)/30.0)
			for b in SOURCE.data.clips[key][t]:
				if extra and b.begins_with("Tail") and not key.begins_with("tail_"):
					continue
				var ref: Array = SOURCE.data.clips[key][t][b]
				var id := s.find_bone("Head_2" if b == "Head" else b)
				check(id >= 0, b)
				var transform := s.get_bone_global_pose(id)
				for i in 12:
					var err := absf((transform.origin if i%4 == 3 else transform.basis[i%4])[i/4] - ref[i])
					if err > worst:
						bone = b
						worst = err
		print("%s %.6f s   max pose component error %.8f %s" % [key, a.length, worst, bone])
		check(worst < 0.0001, key + " pose")
		for i in TICKS[key]*2:
			motion.seek_clip(key, i/60.0)
			check(s.get_bone_pose(0).is_equal_approx(s.get_bone_rest(0)), key + " stationary root")
		if loop:
			motion.tick(key, 1./60.,1.,0.,0.)
			check(motion.seconds < 0.00001, key + " wrap")
			motion.tick(key, 1./60.,1.,0.,0.)
			check(absf(motion.seconds-1./60.)<0.00001, key + " no extra tick")
	check(motion.brushes.size() == p.tail_count, "brush count")
	if p.tail_count == 1:
		check(motion.brushes == ["C"], "single center brush")
	else:
		check_flight(p, s)
	var face = motion.face
	motion.seek_clip("crouch_down", motion.duration("crouch_down"))
	var tucked := []
	for i in s.get_bone_count():
		tucked.append(s.get_bone_global_pose(i))
	var gaze: Array = face.channels
	motion.seek_clip("crouch", 0.)
	for i in s.get_bone_count():
		check(s.get_bone_global_pose(i).is_equal_approx(tucked[i]), "crouch seam " + s.get_bone_name(i))
	check(face.channels == gaze, "crouch seam face")
	for time in [0., motion.duration("tail_sweep")]:
		motion.seek_clip("tail_sweep", time)
		for i in s.get_bone_count():
			check(s.get_bone_global_pose(i).is_equal_approx(tucked[i]), "sweep seam " + s.get_bone_name(i))
		check(face.channels == gaze, "sweep seam face")
	# Both active cylinders follow Tail04. Compare every physics sample
	# against the original strike, including the first and last damage ticks.
	var left := s.find_bone("Tail04.L")
	var right := s.find_bone("Tail04.R")
	for variant in motion.MOVING_ATTACKS:
		for tick in range(12, 27):
			motion.seek_clip(motion.MOVING_ATTACKS[variant], tick/60.0)
			var a := s.get_bone_global_pose(left)
			var b := s.get_bone_global_pose(right)
			var expression: Array = face.channels
			motion.seek_clip(variant, tick/60.0)
			check(s.get_bone_global_pose(left).origin.distance_to(a.origin) < .00001 and
					s.get_bone_global_pose(right).origin.distance_to(b.origin) < .00001, variant + " reach")
			check(face.channels == expression, variant + " expression")
	motion.seek_clip("air_kick", 6./30.)
	var shoe := s.find_bone("Foot.L")
	check(s.get_bone_global_pose(shoe).origin.y > 1.25, "kick reaches overhead")
	motion.seek_clip("air_kick", motion.duration("air_kick"))
	var recovery := []
	for i in s.get_bone_count():
		recovery.append(s.get_bone_global_pose(i))
	var recovery_face: Array = face.channels
	motion.seek_clip("fall", 0.)
	for i in s.get_bone_count():
		check(s.get_bone_global_pose(i).is_equal_approx(recovery[i]), "kick to fall " + s.get_bone_name(i))
	check(face.channels == recovery_face, "kick to fall face")
	motion.seek_clip("somersault", motion.duration("somersault"))
	var ready := []
	for i in s.get_bone_count():
		ready.append(s.get_bone_global_pose(i))
	var landing_face: Array = face.channels
	motion.seek_clip("somersault_land", 0.)
	for i in s.get_bone_count():
		check(s.get_bone_global_pose(i).is_equal_approx(ready[i]), "somersault contact " + s.get_bone_name(i))
	check(face.channels == landing_face, "somersault contact face")
	motion.seek_clip("somersault_land", motion.duration("somersault_land"))
	check(face.channels == face.TRACK.data.neutral, "somersault recovery")
	motion.seek_clip("dive", motion.duration("dive"))
	var contact := []
	for i in s.get_bone_count():
		contact.append(s.get_bone_global_pose(i))
	var focus: Array = face.channels
	motion.seek_clip("roll", 0.)
	for i in s.get_bone_count():
		check(s.get_bone_global_pose(i).is_equal_approx(contact[i]), "dive to roll " + s.get_bone_name(i))
	check(face.channels == focus, "dive to roll face")
	motion.seek_clip("roll", motion.duration("roll"))
	check(face.channels == face.TRACK.data.neutral, "roll recovery")
	motion.seek_clip("tail_whip",8./30.)
	check(face.channels.slice(0,5)==[4.,4.,3.,3.,7.], "tail whip glare")
	motion.seek_clip("tail_whip",20./30.)
	check(face.channels==face.TRACK.data.neutral, "tail whip recovery")
	motion.seek_clip("celebrate",29./30.)
	check(face.channels[0]==2 and face.channels[1]==0, "left wink")
	motion.seek_clip("talisman_dance", 52./30.)
	check(face.channels.slice(0, 5) == [2., 0., 5., 2., 1.], "talisman wink")
	motion.seek_clip("talisman_dance", motion.duration("talisman_dance"))
	check(face.channels == face.TRACK.data.neutral, "talisman recovery")
	motion.seek_clip("idle",25.5/30.)
	check(face.channels[0]==1 and absf(face.channels[5]-.07)<0.00001, "step and lerp")
	motion.seek_clip("idle_fidget",27./30.)
	check(face.channels.slice(5)==[.4,.25,.54,.24], "independent gaze")
	motion.tick("run",1./60.,1.,0.,.12)
	check(face.channels==[0.,0.,3.,3.,1.,0.,.16,0.,.16],"incoming face")
	motion.seek_clip("jump",4.)
	check(motion.finished() and face.channels[6]==-.5, "apex hold")
	var other = PLAYER.instantiate()
	root.add_child(other)
	other.motion.seek_clip("idle",26./30.)
	for id in [8,9,10]:
		face.set_dialogue({"Mouth":id})
		check(face.material.get_shader_parameter("mouth")==id and
			other.motion.face.material.get_shader_parameter("mouth")==0, "dialogue")
	check(motion.tree_root.get_node("Live").animation == "jump", "independent graph")
	face.set_dialogue({})
	motion.seek_clip(&"",0.)
	check(face.channels==face.TRACK.data.neutral,"clear face")
	print("Import and face failures ", failures)
	quit(1 if failures else 0)

func sole_probe(vertex: Vector3, foot: String) -> void:
	for pin in SOURCE.data.soles[0 if foot=="Foot.L" else 1]:
		if vertex.distance_to(Vector3(pin[0],pin[1],pin[2])) < .00001:
			return
	check(false, "unmatched sole vertex")

# Project the tips onto the tilted rotor plane. Count the actual turns through
# a full loop, including the final step back to frame zero.
func check_flight(p, s: Skeleton3D) -> void:
	var sides: Array = p.motion.brushes
	var previous := {}
	var travel := {}
	var worst := 0.0
	for tick in 49:
		p.motion.seek_clip("flight", tick/60.0)
		var hub := (s.get_bone_global_pose(s.find_bone("Tail01.L")).origin +
				s.get_bone_global_pose(s.find_bone("Tail01.R")).origin) * 0.5
		var angles := []
		for side in sides:
			var tip := s.get_bone_global_pose(s.find_bone("Tail05." + side)) * (Vector3.UP * .14)
			var v := tip - hub
			var angle := atan2(v.y * .978 + v.z * .208, v.x)
			angles.append(angle)
			if tick:
				var step := angle_difference(previous[side], angle)
				check(step > 0.0 and step < .4, "flight direction and step")
				travel[side] = travel.get(side, 0.0) + step
			previous[side] = angle
		angles.sort()
		for j in angles.size():
			var gap := fposmod(angles[j] - angles[j-1], TAU)
			worst = maxf(worst, absf(rad_to_deg(gap) - 360.0/sides.size()))
	for angle in travel.values():
		check(absf(angle - 2*TAU) < .001, "two turns per loop")
	print("Flight max spacing error in degrees ", worst)
	check(worst < 10.0, "fan spacing")
