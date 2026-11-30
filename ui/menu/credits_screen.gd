class_name CreditsScreen
extends Control
## Créditos e avisos legais (rolagem automática).

signal closed

const TEXT := """[center][font_size=48][color=#fbcd73]Santa Claus in Trouble — Reimagined[/color][/font_size]

Projeto de fã sem fins lucrativos que reúne as aventuras clássicas
e um editor de fases 3D.

[color=#fbcd73]Jogos originais[/color]
Santa Claus in Trouble (2002) e Santa Claus in Trouble... again! (2004)
Joymania Development — publicados pela CDV Software Entertainment AG
Modelos, texturas, fases, sons e música originais pertencem aos seus
detentores e são lidos da cópia do próprio jogador. Este projeto não
distribui nenhum arquivo dos jogos originais.

[color=#fbcd73]Preservação e engenharia reversa da comunidade[/color]
ReverseSanta — igor725 (licença MIT): formatos de fase e elementos,
regras de jogo, elevadores e patrulha dos inimigos
Joymania (AstralKitsune), XPK Tool (Meth0d) e SCIT.XPKTool (ermaccer):
documentação do formato XPK

[color=#fbcd73]Desenvolvido com[/color]
Godot Engine 4.5 (licença MIT) · física Jolt

[color=#fbcd73]Formatos decifrados neste projeto[/color]
Animações .ani da Joymania · decodificadores MSZIP, DDS paletizado
e Microsoft ADPCM em GDScript

[color=#fbcd73]Feliz Natal![/color][/center]"""

var _label: RichTextLabel


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.text = TEXT
	_label.fit_content = true
	_label.scroll_active = false
	_label.add_theme_font_size_override("normal_font_size", 26)
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_label.custom_minimum_size = Vector2(1200, 0)
	_label.offset_left = -600
	_label.offset_right = 600
	_label.position.y = 900
	add_child(_label)
	var back := Button.new()
	back.text = "Voltar"
	back.pressed.connect(close)
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	back.position += Vector2(-40, -40)
	back.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	back.call_deferred(&"grab_focus")


func _process(delta: float) -> void:
	_label.position.y -= delta * 55.0
	if _label.position.y + _label.size.y < 0:
		_label.position.y = get_viewport_rect().size.y


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()
