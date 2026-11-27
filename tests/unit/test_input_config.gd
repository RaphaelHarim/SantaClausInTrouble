extends TestCase
## Mapa de controles: teclado + controle para cada ação e persistência.

const PATH := "user://test_input.cfg"
const GAMEPLAY_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back", &"jump", &"run", &"interact", &"pause"]


func after_each() -> void:
	InputConfig.register_defaults()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func test_all_actions_registered() -> void:
	for action: StringName in InputConfig.default_bindings():
		assert_true(InputMap.has_action(action), "ação registrada: %s" % action)


func test_gameplay_actions_have_keyboard_and_gamepad() -> void:
	for action in GAMEPLAY_ACTIONS:
		var has_key := false
		var has_pad := false
		for e in InputMap.action_get_events(action):
			has_key = has_key or e is InputEventKey
			has_pad = has_pad or e is InputEventJoypadButton or e is InputEventJoypadMotion
		assert_true(has_key, "%s tem tecla" % action)
		assert_true(has_pad, "%s tem botão/eixo de controle" % action)


func test_event_serialization_roundtrip() -> void:
	for action: StringName in InputConfig.default_bindings():
		for desc: Dictionary in InputConfig.default_bindings()[action]:
			var e := InputConfig.event_from_dict(desc)
			assert_true(e != null, "evento criado para %s" % action)
			assert_eq(InputConfig.dict_from_event(e), desc, "ida e volta (%s)" % action)


func test_rebind_save_and_load() -> void:
	var cfg: Node = load("res://systems/input/input_config.gd").new()
	cfg.file_path = PATH
	var k := InputEventKey.new()
	k.physical_keycode = KEY_J
	cfg.rebind(&"jump", k, 0)
	assert_eq(cfg.save_bindings(), OK, "salvar")
	InputConfig.register_defaults()
	cfg.load_bindings()
	var first := InputMap.action_get_events(&"jump")[0] as InputEventKey
	assert_true(first != null and first.physical_keycode == KEY_J, "tecla remapeada carregada")
	cfg.free()
