extends Node3D

const Talismans = preload("res://talisman/talismans.gd")
const Player = preload("res://pip/player.gd")

@export var talismans: Talismans
## Both totals are thresholds. Opening the door spends neither.
@export_range(0, 999, 1, "or_greater") var fire_required := 1
@export_range(0, 999, 1, "or_greater") var water_required := 1

@onready var _wax: Sprite3D = $Wax
@onready var _papers: Node3D = $Papers
var released := false
var _release: Tween

func _ready() -> void:
	if talismans:
		reset()

func _needs_water() -> bool:
	# World 3 must be reachable with Pip alone. Don't let an early visit
	# bypass the Water cost of a later world.
	return water_required > 0 and (talismans.player.feliday_joined
			or get_parent().world_number > Player.FELIDAY_WORLD)

func check_requirement(p: Vector3) -> bool:
	var close := absf(p.x) < 1.5 and absf(p.y) < 2.0 and p.z > 0.0 and p.z < 5.0
	var needs_water := _needs_water()
	var enough := talismans.fire >= fire_required and (not needs_water or talismans.water >= water_required)
	$HUD.visible = close and not enough
	if $HUD.visible:
		$HUD/Panel/Totals/Fire.visible = fire_required > 0
		$HUD/Panel/Totals/Water.visible = needs_water
		$HUD/Panel/Totals/Fire/Count.text = "Fire  %d / %d" % [talismans.fire, fire_required]
		$HUD/Panel/Totals/Water/Count.text = "Water  %d / %d" % [talismans.water, water_required]
	return enough

func release() -> void:
	$HUD.hide()
	$Papers/Fire.visible = fire_required > 0
	$Papers/Water.visible = _needs_water()
	var spacing := 0.25 if $Papers/Fire.visible and $Papers/Water.visible else 0.0
	$Papers/Fire.position.x = -spacing
	$Papers/Water.position.x = spacing
	_release = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_release.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_release.tween_property(_wax, "scale", Vector3.ONE * 0.55, 0.2)
	_release.parallel().tween_property(_wax, "modulate", Color(3, 2, 1), 0.2)
	_release.parallel().tween_property(_wax, "position:y", 0.6, 0.2)
	_release.parallel().tween_property(_wax, "rotation:z", PI / 2, 0.2)
	_release.tween_callback(_wax.hide)
	_release.tween_callback(_papers.show)
	_release.tween_property(_papers, "position:y", 0.72, 0.17)
	_release.set_ease(Tween.EASE_IN)
	_release.tween_property(_papers, "scale", Vector3.ONE * 0.01, 0.13)
	_release.tween_callback(_finish)

func _finish() -> void:
	released = true
	hide()

func reset() -> void:
	if _release:
		_release.kill()
	_papers.hide()
	_papers.position.y = 0.6
	_papers.scale = Vector3.ONE
	_wax.transform = Transform3D.IDENTITY
	_wax.modulate = Color.WHITE
	_wax.show()
	$HUD.hide()
	released = get_parent().world_number == 1 or (fire_required == 0 and not _needs_water())
	visible = not released
