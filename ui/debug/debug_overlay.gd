class_name DebugOverlay
extends CanvasLayer
## Painel de depuração (F3): FPS, estado do personagem, velocidades, timers e
## custo de renderização. Essencial para ajustar a sensação do controle.

var player: Santa
var _label: Label
var _panel: PanelContainer


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.55)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.position = Vector2(16, 16)
	add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	_panel.add_child(_label)
	visible = GameSettings.show_debug


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		visible = not visible
		GameSettings.show_debug = visible
		GameSettings.save_settings()


func _process(_delta: float) -> void:
	if not visible:
		return
	var lines: PackedStringArray = []
	lines.append("FPS %d  |  draw calls %d  |  objetos %d" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	if player and is_instance_valid(player):
		var p := player.global_position
		lines.append("estado: %s%s%s" % [player.state_machine.get_state_name(),
			"  (correndo)" if player.is_running else "", "  (derrapando)" if player.is_skidding else ""])
		lines.append("vel. horizontal %.2f m/s  |  vertical %.2f m/s" % [player.get_horizontal_speed(), player.velocity.y])
		lines.append("no chão: %s  |  coyote %.2f  |  buffer %.2f" % [player.is_on_floor(), player.coyote_timer, player.jump_buffer_timer])
		lines.append("posição (%.1f, %.1f, %.1f)" % [p.x, p.y, p.z])
	_label.text = "\n".join(lines)
