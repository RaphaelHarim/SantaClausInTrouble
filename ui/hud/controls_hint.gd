class_name ControlsHint
extends CanvasLayer
## Dica discreta de controles no início da fase; some sozinha.

@export var display_time := 7.0
## Controle clássico (tanque) das fases originais.
var classic := false

var _label: Label


func _ready() -> void:
	layer = 10
	_label = Label.new()
	_label.theme = UiTheme.get_theme()
	_label.theme_type_variation = &"HintLabel"
	if classic:
		_label.text = "W/S andar  •  A/D ou mouse girar  •  Espaço pular  •  Esc pausa  •  (controle clássico: mude em Configurações)"
	else:
		_label.text = "WASD mover  •  Espaço pular  •  Shift correr  •  Mouse câmera  •  Esc pausa"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.offset_top = -80
	_label.offset_bottom = -40
	add_child(_label)
	var tw := create_tween()
	tw.tween_interval(display_time)
	tw.tween_property(_label, "modulate:a", 0.0, 1.2)
	tw.tween_callback(queue_free)
