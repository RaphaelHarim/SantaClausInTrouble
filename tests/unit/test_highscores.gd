extends TestCase
## Recordes: ordenação, limite de 10, qualificação e persistência.

const PATH := "user://test_highscores.cfg"
var _old_path := ""


func before_each() -> void:
	super()
	_old_path = Highscores.file_path
	Highscores.file_path = PATH
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	Highscores.file_path = _old_path
	super()


func test_empty_and_zero_score() -> void:
	assert_eq(Highscores.get_entries("sc1").size(), 0, "sem recordes")
	assert_false(Highscores.qualifies("sc1", 0), "zero não entra")
	assert_true(Highscores.qualifies("sc1", 10), "lista vazia aceita")


func test_sorted_top_ten_per_game() -> void:
	for i in 12:
		Highscores.add("sc1", "J%d" % i, (i + 1) * 100, 1)
	var e := Highscores.get_entries("sc1")
	assert_eq(e.size(), 10, "limite de 10")
	assert_eq(e[0]["score"], 1200, "maior primeiro")
	assert_eq(e[9]["score"], 300, "menores descartados")
	assert_false(Highscores.qualifies("sc1", 250), "abaixo do 10º não entra")
	assert_eq(Highscores.add("sc1", "Novo", 650, 2), 7, "posição retornada")
	assert_eq(Highscores.get_entries("sc2").size(), 0, "campanhas separadas")


func test_name_sanitized() -> void:
	Highscores.add("sc2", "   ", 50, 0)
	Highscores.add("sc2", "Um nome muito comprido demais aqui", 40, 3)
	var e := Highscores.get_entries("sc2")
	assert_eq(e[0]["name"], "Papai Noel", "nome vazio vira padrão")
	assert_eq((e[1]["name"] as String).length(), 20, "nome limitado")
	assert_eq(e[1]["difficulty"], 3, "dificuldade guardada")


func test_corrupt_file_is_ignored() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("[scores]\nsc1=\"lixo\"\n")
	f.close()
	assert_eq(Highscores.get_entries("sc1").size(), 0, "arquivo inválido ignorado")
	assert_eq(Highscores.add("sc1", "A", 10, 1), 1, "grava por cima")
