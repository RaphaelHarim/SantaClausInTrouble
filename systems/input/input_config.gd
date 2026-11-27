extends Node
## Mapa de controles (autoload "InputConfig").
##
## Define todas as ações do jogo para teclado/mouse e controle (Xbox e
## similares, via mapeamento SDL do Godot). Mantém os padrões em código — assim
## não dependem do editor — e permite remapear teclas, salvando apenas as
## ações alteradas em user://input.cfg.

const DEFAULT_PATH := "user://input.cfg"
const STICK_DEADZONE := 0.2
const CAMERA_DEADZONE := 0.15
const TRIGGER_DEADZONE := 0.3

var file_path := DEFAULT_PATH


## Descritores dos eventos padrão de cada ação.
## Tipos: key (tecla física), mouse (botão), joy_button, joy_axis (eixo + sinal).
static func default_bindings() -> Dictionary:
	return {
		# Movimento
		&"move_left": [_k(KEY_A), _k(KEY_LEFT), _ja(JOY_AXIS_LEFT_X, -1.0), _jb(JOY_BUTTON_DPAD_LEFT)],
		&"move_right": [_k(KEY_D), _k(KEY_RIGHT), _ja(JOY_AXIS_LEFT_X, 1.0), _jb(JOY_BUTTON_DPAD_RIGHT)],
		&"move_forward": [_k(KEY_W), _k(KEY_UP), _ja(JOY_AXIS_LEFT_Y, -1.0), _jb(JOY_BUTTON_DPAD_UP)],
		&"move_back": [_k(KEY_S), _k(KEY_DOWN), _ja(JOY_AXIS_LEFT_Y, 1.0), _jb(JOY_BUTTON_DPAD_DOWN)],
		&"jump": [_k(KEY_SPACE), _jb(JOY_BUTTON_A)],
		&"run": [_k(KEY_SHIFT), _jb(JOY_BUTTON_X), _ja(JOY_AXIS_TRIGGER_RIGHT, 1.0)],
		&"interact": [_k(KEY_F), _jb(JOY_BUTTON_Y)],
		# Câmera
		&"camera_left": [_k(KEY_Q), _ja(JOY_AXIS_RIGHT_X, -1.0)],
		&"camera_right": [_k(KEY_E), _ja(JOY_AXIS_RIGHT_X, 1.0)],
		&"camera_up": [_ja(JOY_AXIS_RIGHT_Y, -1.0)],
		&"camera_down": [_ja(JOY_AXIS_RIGHT_Y, 1.0)],
		&"camera_zoom_in": [_m(MOUSE_BUTTON_WHEEL_UP), _jb(JOY_BUTTON_RIGHT_SHOULDER)],
		&"camera_zoom_out": [_m(MOUSE_BUTTON_WHEEL_DOWN), _jb(JOY_BUTTON_LEFT_SHOULDER)],
		&"camera_reset": [_k(KEY_C), _m(MOUSE_BUTTON_MIDDLE), _jb(JOY_BUTTON_RIGHT_STICK)],
		# Sistema
		&"pause": [_k(KEY_ESCAPE), _k(KEY_P), _jb(JOY_BUTTON_START)],
		&"debug_overlay": [_k(KEY_F3)],
	}


static func deadzone_for(action: StringName) -> float:
	if String(action).begins_with("camera_"):
		return CAMERA_DEADZONE
	if action == &"run":
		return TRIGGER_DEADZONE
	return STICK_DEADZONE


func _ready() -> void:
	register_defaults()
	load_bindings()


## (Re)cria todas as ações com os eventos padrão.
func register_defaults() -> void:
	var defaults := default_bindings()
	for action: StringName in defaults:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, deadzone_for(action))
		for desc: Dictionary in defaults[action]:
			InputMap.action_add_event(action, event_from_dict(desc))


func reset_to_defaults() -> void:
	register_defaults()
	if FileAccess.file_exists(file_path):
		DirAccess.remove_absolute(file_path)
	Events.bindings_changed.emit()


## Substitui o evento [param index] da ação (ou adiciona, se index < 0).
func rebind(action: StringName, new_event: InputEvent, index: int = -1) -> void:
	assert(InputMap.has_action(action), "Ação desconhecida: %s" % action)
	var events := InputMap.action_get_events(action)
	if index >= 0 and index < events.size():
		InputMap.action_erase_event(action, events[index])
		events[index] = new_event
		InputMap.action_erase_events(action)
		for e in events:
			InputMap.action_add_event(action, e)
	else:
		InputMap.action_add_event(action, new_event)
	Events.bindings_changed.emit()


## Salva todas as ações conhecidas (formato legível, sem objetos serializados).
func save_bindings() -> Error:
	var cfg := ConfigFile.new()
	for action: StringName in default_bindings():
		var list: Array = []
		for e in InputMap.action_get_events(action):
			var d := dict_from_event(e)
			if not d.is_empty():
				list.append(d)
		cfg.set_value("bindings", String(action), list)
	return cfg.save(file_path)


func load_bindings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(file_path) != OK:
		return
	var defaults := default_bindings()
	for key in cfg.get_section_keys("bindings"):
		var action := StringName(key)
		if not defaults.has(action):
			continue
		var list: Variant = cfg.get_value("bindings", key, [])
		if typeof(list) != TYPE_ARRAY:
			continue
		var parsed: Array[InputEvent] = []
		for d: Variant in list:
			if typeof(d) == TYPE_DICTIONARY:
				var e := event_from_dict(d)
				if e:
					parsed.append(e)
		if parsed.is_empty():
			continue
		InputMap.action_erase_events(action)
		for e in parsed:
			InputMap.action_add_event(action, e)


# --- Serialização de eventos ---------------------------------------------------

static func event_from_dict(d: Dictionary) -> InputEvent:
	match d.get("type", ""):
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = int(d.get("code", 0)) as Key
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(d.get("button", 0)) as MouseButton
			return m
		"joy_button":
			var b := InputEventJoypadButton.new()
			b.button_index = int(d.get("button", 0)) as JoyButton
			b.device = -1
			return b
		"joy_axis":
			var a := InputEventJoypadMotion.new()
			a.axis = int(d.get("axis", 0)) as JoyAxis
			a.axis_value = signf(float(d.get("value", 1.0)))
			a.device = -1
			return a
	return null


static func dict_from_event(e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		var k := e as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return _k(code)
	if e is InputEventMouseButton:
		return _m((e as InputEventMouseButton).button_index)
	if e is InputEventJoypadButton:
		return _jb((e as InputEventJoypadButton).button_index)
	if e is InputEventJoypadMotion:
		var a := e as InputEventJoypadMotion
		return _ja(a.axis, signf(a.axis_value))
	return {}


static func _k(code: int) -> Dictionary:
	return {"type": "key", "code": code}


static func _m(button: int) -> Dictionary:
	return {"type": "mouse", "button": button}


static func _jb(button: int) -> Dictionary:
	return {"type": "joy_button", "button": button}


static func _ja(axis: int, value: float) -> Dictionary:
	return {"type": "joy_axis", "axis": axis, "value": value}
