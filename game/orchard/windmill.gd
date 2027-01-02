extends "res://doorway.gd"

signal excursion(spawn: Marker3D)
signal counter_visible(enabled: bool)

var _taken: Dictionary[NodePath, bool]

@onready var plaque: Node3D = $Model/Plaque
@onready var interior: Area3D = $Interior
@onready var prompt: Label = $Curtain/Read
@onready var panel: Control = $Curtain/Panel

func _ready() -> void:
	leaf = $"Model/Mill door"
	open_clip = &"mill_open"
	close_clip = open_clip
	var rotor: AnimationPlayer = $Model/AnimationPlayer
	door.add_animation_library(&"", rotor.get_animation_library(&""))
	rotor.play(&"mill_turn")
	if player:
		player.inspect = _inspect
	arrived.connect(_on_arrival)

func _can_read() -> bool:
	if Input.is_action_pressed("crouch"):
		return false
	if not player or not player.read_input or not player.is_on_floor() or player.speed >= .04:
		return false
	var p := plaque.to_local(player.global_position)
	return absf(p.x) < .85 and absf(p.y) < .3 and p.z > .15 and p.z < 1.85 \
			and player.model.global_basis.z.dot(-plaque.global_basis.z) > .68

func _inspect() -> bool:
	if not _can_read():
		return false
	$Curtain/Panel/Text.text = "Oinker's Orchard\nCatbells: %d" % _taken.size()
	panel.visible = not panel.visible
	return true

func _physics_process(dt: float) -> void:
	super(dt)
	# A jump over the closed gate can land short of the normal threshold.
	if player and not room and not _transition and not gate.disabled \
			and player.is_on_floor() and interior.overlaps_body(player):
		_travel()
	var ready_to_read := _can_read()
	if not ready_to_read:
		panel.hide()
	prompt.visible = ready_to_read and not panel.visible

func _place_destination() -> void:
	# Keep both skylines outside one another's view, independent of mill yaw.
	room.top_level = true
	room.position = Vector3(640, 0, 0)

func _on_arrival(marker: Marker3D) -> void:
	if room:
		room.get_node("Bells").start(player, _taken)
	excursion.emit(marker if room else null)
	counter_visible.emit(room == null)

func reset() -> void:
	_taken.clear()
	super()
	panel.hide()
	prompt.hide()
	_on_arrival($Outside)
