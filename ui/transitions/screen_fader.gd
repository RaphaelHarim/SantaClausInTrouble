extends CanvasLayer
## Transições de tela (autoload "ScreenFader").
##
## Uso: `await ScreenFader.fade_out()` ... trocar algo ... `await ScreenFader.fade_in()`.
## Funciona mesmo com o jogo pausado.

var _rect: ColorRect
var _tween: Tween


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.name = "Fade"
	_rect.color = Color(0.02, 0.03, 0.08, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


func is_opaque() -> bool:
	return _rect.color.a > 0.99


func fade_out(duration: float = 0.35) -> void:
	await _fade_to(1.0, duration)


func fade_in(duration: float = 0.35) -> void:
	await _fade_to(0.0, duration)


func _fade_to(alpha: float, duration: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP if alpha > 0.0 else Control.MOUSE_FILTER_IGNORE
	if duration <= 0.0:
		_rect.color.a = alpha
		return
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_rect, "color:a", alpha, duration)
	await _tween.finished
