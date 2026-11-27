extends Node
## Ferramenta de desenvolvimento: abre o jogo, faz o Papai Noel correr e pular
## e salva capturas de tela (útil para revisar o visual e comparar versões).
## Uso: godot res://scripts/tools/screenshot_tour.tscn -- --saida=C:/pasta
## Padrão de saída: user://screenshots

func _ready() -> void:
	var out := "user://screenshots"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--saida="):
			out = arg.trim_prefix("--saida=")
	DirAccess.make_dir_recursive_absolute(out)
	var main: Main = load("res://game/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(3.0).timeout
	_save(out, "01_inicio")
	var santa := main.session.player
	var intent := PlayerIntent.new()
	santa.scripted_intent = intent
	intent.move = Vector2(0, -1)
	intent.run_held = true
	await get_tree().create_timer(0.9).timeout
	_save(out, "02_correndo")
	intent.jump_held = true
	await get_tree().create_timer(0.22).timeout
	_save(out, "03_pulando")
	print("Capturas salvas em ", ProjectSettings.globalize_path(out))
	get_tree().quit()


func _save(dir: String, name: String) -> void:
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
