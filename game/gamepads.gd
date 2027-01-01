extends Node

# Godot names the face positions after Xbox buttons. Follow the printed A/B
# labels on Nintendo pads and keep Cross/Square on PlayStation.
const STANDARD := {&"jump": JOY_BUTTON_A, &"attack": JOY_BUTTON_X,
		&"transform_coat": JOY_BUTTON_DPAD_UP, &"celebrate": JOY_BUTTON_DPAD_DOWN,
		&"turn_left": JOY_BUTTON_DPAD_LEFT, &"turn_right": JOY_BUTTON_DPAD_RIGHT}
const SWITCH := {&"jump": JOY_BUTTON_B, &"attack": JOY_BUTTON_A,
		&"transform_coat": JOY_BUTTON_DPAD_UP, &"celebrate": JOY_BUTTON_DPAD_DOWN,
		&"turn_left": JOY_BUTTON_DPAD_LEFT, &"turn_right": JOY_BUTTON_DPAD_RIGHT}
# Native SDL reports C-Up as Y, C-Right as Back and C-Down as the right trigger.
const N64 := {&"jump": JOY_BUTTON_A, &"attack": JOY_BUTTON_B, &"transform_coat": JOY_BUTTON_Y,
		&"celebrate": JOY_BUTTON_DPAD_DOWN,
		&"turn_left": JOY_BUTTON_X, &"turn_right": JOY_BUTTON_BACK}
const WII := {&"jump": JOY_BUTTON_A, &"attack": JOY_BUTTON_B,
		&"transform_coat": JOY_BUTTON_DPAD_UP, &"celebrate": JOY_BUTTON_DPAD_DOWN,
		&"turn_left": JOY_BUTTON_DPAD_LEFT, &"turn_right": JOY_BUTTON_DPAD_RIGHT}

func _ready() -> void:
	Input.joy_connection_changed.connect(_refresh.unbind(2))
	_refresh()

func _refresh() -> void:
	var pads := {}
	for device in Input.get_connected_joypads():
		pads[device] = layout(Input.get_joy_name(device), Input.get_joy_info(device))
	bind_buttons(pads)

static func layout(pad_name: String, info: Dictionary) -> Dictionary:
	var label := (pad_name + " " + str(info.get("raw_name", ""))).to_lower()
	# Godot can report both USB IDs as decimal strings.
	var nintendo := int(info.get("vendor_id", 0)) == 0x057e
	var product := int(info.get("product_id", 0))
	if "n64" in label or "nintendo 64" in label or (nintendo and product == 0x2019):
		return N64
	if "wii remote" in label or (nintendo and product in [0x0306, 0x0330]):
		return WII
	if "gamecube" in label or (nintendo and product in [0x0337, 0x2073]):
		return STANDARD
	if nintendo or "nintendo" in label or "switch" in label or "joy-con" in label:
		return SWITCH
	return STANDARD

static func bind_buttons(pads: Dictionary) -> void:
	# The wildcard would also jump on Switch B. Use a separate binding per pad.
	if pads.is_empty():
		pads = {-1: STANDARD}
	for action in STANDARD:
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				InputMap.action_erase_event(action, event)
		for device in pads:
			if not pads[device].has(action):
				continue
			var button := InputEventJoypadButton.new()
			button.device = device
			button.button_index = pads[device][action]
			InputMap.action_add_event(action, button)
	# N64 adapters can expose digital C buttons as the right stick.
	for action in [&"pan_left", &"pan_right"]:
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion:
				InputMap.action_erase_event(action, event)
	for device in pads:
		var n64: bool = pads[device] == N64
		_bind_axis(device, &"turn_left" if n64 else &"pan_left", JOY_AXIS_RIGHT_X, -1.0)
		_bind_axis(device, &"turn_right" if n64 else &"pan_right", JOY_AXIS_RIGHT_X, 1.0)
		if n64:
			_bind_axis(device, &"celebrate", JOY_AXIS_TRIGGER_RIGHT, 1.0)
			# Some adapters expose the C buttons as a right stick.
			_bind_axis(device, &"transform_coat", JOY_AXIS_RIGHT_Y, -1.0)
			_bind_axis(device, &"celebrate", JOY_AXIS_RIGHT_Y, 1.0)

static func _bind_axis(device: int, action: StringName, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	InputMap.action_add_event(action, event)
