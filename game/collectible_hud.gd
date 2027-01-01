extends Control

const HOLD_SECONDS := 3.0
@export var hidden_y := -34.0

var _animation: Tween

func _ready() -> void:
	dismiss()

func dismiss() -> void:
	if _animation:
		_animation.kill()
	hide()
	position.y = hidden_y
	modulate.a = 0.0

func set_count(amount: int, total: int = -1) -> void:
	$Count.text = str(amount)
	$Count.modulate = Color("ffdf4b") if amount == total else Color.WHITE

func reveal() -> void:
	if _animation:
		_animation.kill()
	show()
	_animation = create_tween().set_trans(Tween.TRANS_QUAD)
	# Resume from the current position if a pickup interrupts the exit.
	if modulate.a < 1.0:
		_animation.set_ease(Tween.EASE_OUT)
		_animation.tween_property(self, "position:y", 0.0, 0.2)
		_animation.parallel().tween_property(self, "modulate:a", 1.0, 0.2)
	_animation.tween_interval(HOLD_SECONDS)
	_animation.set_ease(Tween.EASE_IN)
	_animation.tween_property(self, "position:y", hidden_y, 0.25)
	_animation.parallel().tween_property(self, "modulate:a", 0.0, 0.25)
	_animation.tween_callback(hide)
