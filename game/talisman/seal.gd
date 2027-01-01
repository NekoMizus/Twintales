extends Node3D

const Talismans = preload("res://talisman/talismans.gd")

@export var talismans: Talismans
## The seal checks the shared total without spending any Talismans.
@export_range(1, 999, 1, "or_greater") var required := 1

@onready var _wax: Sprite3D = $Wax
@onready var _charm: Sprite3D = $Charm
var released := false
var _release: Tween

func check_requirement(p: Vector3) -> bool:
	var close := absf(p.x) < 1.5 and absf(p.y) < 2.0 and p.z > 0.0 and p.z < 5.0
	var enough := talismans.total >= required
	$HUD.visible = close and not enough
	if $HUD.visible:
		$HUD/Panel/Progress.text = "Talismans  %d / %d" % [talismans.total, required]
	return enough

func release() -> void:
	$HUD.hide()
	_release = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_release.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_release.tween_property(_wax, "scale", Vector3.ONE * 0.55, 0.2)
	_release.parallel().tween_property(_wax, "modulate", Color(3, 2, 1), 0.2)
	_release.parallel().tween_property(_wax, "position:y", 0.6, 0.2)
	_release.parallel().tween_property(_wax, "rotation:z", PI / 2, 0.2)
	_release.tween_callback(_wax.hide)
	_release.tween_callback(_charm.show)
	_release.tween_property(_charm, "position:y", 0.72, 0.17)
	_release.set_ease(Tween.EASE_IN)
	_release.tween_property(_charm, "scale", Vector3.ONE * 0.01, 0.13)
	_release.tween_callback(_finish)

func _finish() -> void:
	released = true
	hide()

func reset() -> void:
	if _release:
		_release.kill()
	released = false
	_charm.hide()
	_charm.position.y = 0.6
	_charm.scale = Vector3.ONE
	_wax.transform = Transform3D.IDENTITY
	_wax.modulate = Color.WHITE
	_wax.show()
	$HUD.hide()
	show()
