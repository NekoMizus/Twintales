extends Node

# Godot names the face positions after Xbox buttons. Follow the printed A/B
# labels on Nintendo pads and keep Cross/Square on PlayStation.
# Triangle and SDL's native Nintendo N64 C-Left both report the north button.
const STANDARD := {&"jump": JOY_BUTTON_A, &"attack": JOY_BUTTON_X, &"transform_coat": JOY_BUTTON_Y}
const SWITCH := {&"jump": JOY_BUTTON_B, &"attack": JOY_BUTTON_A}
const N64 := {&"jump": JOY_BUTTON_A, &"attack": JOY_BUTTON_B, &"transform_coat": JOY_BUTTON_Y}
const WII := {&"jump": JOY_BUTTON_A, &"attack": JOY_BUTTON_B}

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
			if event is InputEventJoypadButton:
				InputMap.action_erase_event(action, event)
		for device in pads:
			if not pads[device].has(action):
				continue
			var button := InputEventJoypadButton.new()
			button.device = device
			button.button_index = pads[device][action]
			InputMap.action_add_event(action, button)
	# Godot's controller database also maps N64 C-Left to negative right X.
	# Route just that direction to the coat on N64 pads, leaving Q and
	# other controllers' right sticks free to orbit the camera.
	for action in [&"pan_left", &"transform_coat"]:
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion and event.axis == JOY_AXIS_RIGHT_X and event.axis_value < 0:
				InputMap.action_erase_event(action, event)
	for device in pads:
		var left := InputEventJoypadMotion.new()
		left.device = device
		left.axis = JOY_AXIS_RIGHT_X
		left.axis_value = -1.0
		InputMap.action_add_event(&"transform_coat" if pads[device] == N64 else &"pan_left", left)
