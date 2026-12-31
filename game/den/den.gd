extends "res://doorway.gd"

@onready var sleep_loop: AnimationPlayer = $Model/AnimationPlayer
@onready var ears: AnimationPlayer = $Ears
@onready var scare: AnimationPlayer = $Scare
@onready var mailbox: StaticBody3D = $Mailbox

func _ready() -> void:
	leaf = $"Model/House/Bilberry door"
	open_clip = &"den_door_open"
	close_clip = &"den_door_close"
	var clips := sleep_loop.get_animation_library(&"")
	ears.add_animation_library(&"", clips)
	door.add_animation_library(&"", clips)
	_setup_mailbox(clips.get_animation(&"den_mailbox_scare"))
	if player:
		player.attack_hit.connect(_on_attack_hit)
	sleep_loop.play(&"den_sleep")
	var stone: MeshInstance3D = $"Model/House/Skipping stones entry"
	stone.material_override = stone.get_active_material(0).duplicate()
	stone.material_override.set_shader_parameter("steps", true)
	$"Model/House/Hearthwood threshold and floor".material_override = stone.material_override
	stone.add_to_group(&"landing_surfaces")

func _setup_mailbox(reaction: Animation) -> void:
	# Pin the post at rest when Pip lands on top. Keep frame one so Godot
	# has the housing's original offset while its rotation is animated.
	var pinned: Animation = reaction.duplicate()
	var stretch := pinned.find_track(^"House/Mailbox pivot/Crooked post", Animation.TYPE_SCALE_3D)
	var lift := pinned.find_track(^"House/Mailbox pivot/Nap box housing", Animation.TYPE_POSITION_3D)
	for track in [stretch, lift]:
		for i in range(pinned.track_get_key_count(track) - 1, 0, -1):
			pinned.track_remove_key(track, i)
	var library := AnimationLibrary.new()
	library.add_animation(&"den_mailbox_scare", reaction)
	library.add_animation(&"underfoot", pinned)
	scare.add_animation_library(&"", library)

func _on_attack_hit(target: CollisionObject3D, _attack: StringName, _damage: int) -> void:
	# Pip reports one contact per move. Only damageable targets attract kitsunebi.
	if target == mailbox:
		scare.stop()
		var on_top := player.is_on_floor() and mailbox.to_local(player.global_position).y > 0.
		scare.play(&"underfoot" if on_top else &"den_mailbox_scare")

func _knock() -> void:
	ears.play(&"den_ear_twitch")

func reset() -> void:
	super()
	ears.stop()
	scare.stop()
