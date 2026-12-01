class_name OriginalCursor
extends RefCounted
## Cursor de mão dos jogos originais (maps\mouse.tga), nos menus.

static var _applied := false


static func apply(assets: OriginalAssets) -> void:
	if _applied or assets == null or DisplayServer.get_name() == "headless":
		return
	var tex := assets.get_texture("mouse")
	if tex == null:
		return
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.resize(48, 48, Image.INTERPOLATE_BILINEAR)
	# Ponta do dedo indicador, no alto à esquerda da imagem.
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_ARROW, Vector2(6, 4))
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_POINTING_HAND, Vector2(6, 4))
	_applied = true
