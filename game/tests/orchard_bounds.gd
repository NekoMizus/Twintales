extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/orchard_bounds.gd
## Exercise the real controller once without the safety fence, then with it.
const MEADOW = preload("res://meadow/Meadow.tscn")
const ORCHARD = preload("res://orchard/Orchard.tscn")
const RADII := Vector2(82.44, 67.44)
enum Timing { LATE, HIGH, SPLIT }
var level
var room
var pip
var space: PhysicsDirectSpaceState3D
var guard: StaticBody3D
var failures := 0
var full := 0
var interrupted := 0
var launches := 0
var ground_runs := 0
var ground_complete := 0
var seen := {}
var label: String

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error("%s %s at %s" % [label, reason, room.to_local(pip.position)])

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	level = MEADOW.instantiate()
	pip = level.get_node("Pip")
	pip.tail_count = 4
	root.add_child(level)
	room = ORCHARD.instantiate()
	room.position.x = 640.
	level.add_child(room)
	guard = room.get_node("Landscape/Boundary")
	space = level.get_world_3d().direct_space_state
	# No fall reset or exit trigger can rescue an escape during this test.
	level.set_physics_process(false)
	await process_frame
	await process_frame
	var starts := platforms()
	check(starts.size() > 100, "launch points missing")
	check_hedge_tops()
	var layer := guard.collision_layer
	for protected in [false, true]:
		guard.collision_layer = layer if protected else 0
		await process_frame
		var before := full
		for name: String in starts:
			if not protected and (name.begins_with("Crown Bramley") or name.begins_with("Bough ")):
				continue
			for spot: Vector3 in starts[name]:
				label = "%s %s guard=%s" % [name, room.to_local(spot), protected]
				var direction := outward(spot)
				var previous := full
				await attempt(spot, direction, Timing.LATE)
				# Split a long drop across both arcs for more forward travel.
				if name.begins_with("Crown") or name.begins_with("Stack"):
					await attempt(spot, direction, Timing.SPLIT)
				# Earlier takeoff maximizes height. Angle across the nearest seam.
				var turn := .24 if launches % 4 < 2 else -.24
				await attempt(spot, direction.rotated(Vector3.UP, turn), Timing.HIGH)
				# A lower branch or an adjacent prop can spoil both takeoffs.
				if previous == full:
					await attempt(spot, direction.rotated(Vector3.UP, -turn*2.), Timing.HIGH)
				if previous < full:
					seen[name] = true
		await perimeter(protected)
		print("Coverage guard=", protected, " complete ledge chains ", full-before)
		check(full > before, "no complete ledge chains")
	print("Coverage ", seen.size(), "/", starts.size(), " objects, ", launches, " ledge attempts, ", full,
			" complete, ", interrupted, " interrupted, ", ground_complete, "/", ground_runs, " ground launches")
	for name: String in starts:
		if not seen.has(name):
			print("Blocked before full sequence from ", name)
	for category in ["Crown ", "Crown Bramley", "Stack ", "Chalk ", "Gourd ", "Sheaf ", "Bough "]:
		check(seen.keys().any(func(key): return key.begins_with(category)), "missing full sequence from " + category)
	check(ground_complete > 0, "missing full ground launch")
	check(full + interrupted == launches, "unaccounted attempts")
	print("Boundary failures ", failures)
	quit(1 if failures else 0)

func outward(spot: Vector3) -> Vector3:
	var p: Vector3 = room.to_local(spot)
	return Vector3(p.x / RADII.x ** 2, 0, p.z / RADII.y ** 2).normalized()

func platforms() -> Dictionary:
	# Sample exposed upward faces, including individual rocks and the lower
	# caps on multi-tier crowns. Group contiguous triangles by landing height.
	var starts := {}
	for body: StaticBody3D in room.get_node("Landscape").find_children("*", "StaticBody3D", true, false):
		var source: Node3D = body.get_parent() if body.get_parent() is MeshInstance3D else body
		var name := String(source.name)
		if name in ["Downs", "Boundary"] or name.begins_with("Hedge ") or name.begins_with("Bole "):
			continue
		var col: CollisionShape3D = body.get_child(0)
		var mesh: ConcavePolygonShape3D = col.shape
		var points := mesh.get_faces()
		var tops := {}
		for i in range(0, points.size(), 3):
			var a := points[i]
			var b := points[i+1]
			var c := points[i+2]
			if (c-a).cross(b-a).normalized().y < .8:
				continue
			var p: Vector3 = col.to_global((a+b+c)/3.)
			var local: Vector3 = room.to_local(p)
			if (Vector2(local.x, local.z) / RADII).length() < .42:
				continue
			var key := roundi(p.y * 100.) if name.begins_with("Crown") or name.begins_with("Chalk") else 0
			if tops.has(key) and tops[key].y >= p.y:
				continue
			# Reject trunk caps inside the giant crown and rails buried in gate posts.
			# Keep the reachable wooden steps underneath the giant tree.
			var exposed := name.begins_with("Crown") or name.begins_with("Crook") or name == "Cider queen"
			var height := 45. if exposed else 1.55
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					p + Vector3.UP * height, p - Vector3.UP * .02, 5))
			if not hit.is_empty() and hit.collider == body and absf(hit.position.y - p.y) < .01:
				tops[key] = p
		if not tops.is_empty():
			starts[name] = tops.values()
	return starts

func place(pos: Vector3, dir: Vector3) -> void:
	for key in ["forward","jump","crouch","attack"]:
		Input.action_release(key)
	pip.camera_yaw = atan2(-dir.x, -dir.z)
	pip.reset_at(pos + Vector3.UP * .01, pip.camera_yaw)
	for i in 6:
		await process_frame
	Input.action_press("forward")

func contained() -> bool:
	var p: Vector3 = room.to_local(pip.position)
	var limit := RADII if guard.collision_layer else RADII + Vector2.ONE*2.
	if p.y < -.01 or (Vector2(p.x, p.z) / limit).length() > 1.:
		check(false, "escaped")
		return false
	if pip.is_on_floor():
		for i in pip.get_slide_collision_count():
			var hit: KinematicCollision3D = pip.get_slide_collision(i)
			if hit.get_normal().y > .7 and hit.get_collider().name.begins_with("Hedge "):
				check(false, "landed on hedge")
				return false
	return true

func attempt(pos: Vector3, dir: Vector3, timing: Timing, ground := false) -> void:
	await place(pos, dir)
	var air := 0
	var dive := 0
	var flight := 0
	var kicked := false
	var jumped := false
	var leapt := false
	if ground:
		ground_runs += 1
	else:
		launches += 1
	for frame in 600:
		await process_frame
		if not contained():
			break
		var clip: StringName = pip.motion.clip
		if pip.is_on_floor() and leapt:
			break
		if not leapt:
			air = air + 1 if clip == &"fall" else 0
			var launch := air > 0 and (timing == Timing.HIGH or
					(timing == Timing.SPLIT and air >= 40) or about_to_land())
			if (ground and frame >= 18 and clip == &"run") or launch:
				Input.action_press("crouch")
				Input.action_press("jump")
				leapt = true
			elif frame >= 180:
				break
		elif not jumped:
			Input.action_release("crouch")
			Input.action_release("jump")
			if clip != &"dive":
				break
			dive += 1
			if (timing == Timing.HIGH and dive >= 18) or (timing == Timing.SPLIT and dive >= 49) or (
					dive > 1 and about_to_land()):
				Input.action_press("jump")
				jumped = true
		elif clip == &"flight":
			flight += 1
		elif not kicked and flight >= roundi(pip.flight_duration*60.) and clip == &"fall":
			if timing == Timing.HIGH or pip.velocity.y < -4.5 or about_to_land():
				Input.action_press("attack")
		elif clip == &"air_kick":
			kicked = true
			Input.action_release("attack")
	if kicked:
		check(pip.is_on_floor(), "no landing after kick")
	if ground:
		ground_complete += int(kicked)
	elif kicked:
		full += 1
	else:
		interrupted += 1

func about_to_land() -> bool:
	return pip.velocity.y < 0. and pip.test_move(pip.global_transform,
			(pip.velocity + Vector3.DOWN * pip.gravity/60.) / 60.)

func check_hedge_tops() -> void:
	var hedges: Array[Node] = room.get_node("Landscape").find_children("Hedge *", "StaticBody3D", false, false)
	check(hedges.size() == 28, "missing hedge sections")
	for body: StaticBody3D in hedges:
		label = body.name
		var col: CollisionShape3D = body.get_child(0)
		var faces: PackedVector3Array = col.shape.get_faces()
		var peak := -INF
		var cap := Vector3.ZERO
		for i in range(0, faces.size(), 3):
			var p := (faces[i] + faces[i+1] + faces[i+2])/3.
			if p.y > peak:
				peak = p.y
				cap = col.to_global(p)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				cap + Vector3.UP*.1, cap - Vector3.UP*.1, 4))
		check(not hit.is_empty() and hit.collider == body and hit.normal.y > .99, "missing solid crest")

func perimeter(protected: bool) -> void:
	for i in 392:
		var a := TAU*i/392.
		var dir := Vector3(cos(a),0,sin(a))
		var wall: Vector3 = room.to_global(Vector3(dir.x*RADII.x,0,dir.z*RADII.y))
		label = "hedge %d guard=%s" % [i,protected]
		var p := wall - dir*2.
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*32., p+Vector3.DOWN,1))
		check(not floor_hit.is_empty(), "missing approach")
		if floor_hit.is_empty():
			continue
		var feet: Vector3 = floor_hit.position
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.6, feet+dir*6.+Vector3.UP*.6,4))
		check(not hit.is_empty(), "gap at ground level")
		if protected:
			var high := wall+Vector3.UP*48.
			hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(high-dir, high+dir,4))
			check(not hit.is_empty() and hit.collider == guard, "high seam open")
		if i%14 == 0:
			p = wall - dir*9.
			var launch := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*35.,p+Vector3.DOWN,1))
			await attempt(launch.position,dir,Timing.HIGH,true)
