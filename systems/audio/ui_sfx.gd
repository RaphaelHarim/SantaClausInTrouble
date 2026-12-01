extends Node
## Som de clique dos botões (autoload "UiSfx"): o klick.wav dos jogos originais
## (id 0 do sfx.txt), lido da cópia do jogador. Sem os arquivos, fica mudo.
##
## Liga-se sozinho a todo botão que entra na árvore.

var _stream: AudioStream
var _looked_up := false
var _player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.bus = &"UI" if AudioServer.get_bus_index(&"UI") >= 0 else &"Master"
	add_child(_player)
	get_tree().node_added.connect(_on_node_added)
	GameData.data_changed.connect(func(_g: int) -> void: _looked_up = false)


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta(&"no_click_sound"):
		(node as BaseButton).pressed.connect(click)


func click() -> void:
	var s := _get_stream()
	if s:
		_player.stream = s
		_player.play()


func _get_stream() -> AudioStream:
	if _looked_up:
		return _stream
	_looked_up = true
	_stream = null
	for game: int in [GameData.Game.SC1, GameData.Game.SC2]:
		var archive := GameData.get_archive(game)
		if archive == null:
			continue
		var path := "sfx\\klick.wav"
		for line in archive.read_text("sfx.txt").split("\n"):
			var tok := ElementDefinitions.tokenize(line)
			if tok.size() >= 3 and tok[1] == "0":
				path = tok[2]
				break
		var bytes := archive.read_file(path)
		if not bytes.is_empty():
			_stream = AudioStreamWAV.load_from_buffer(bytes)
			if _stream:
				break
	return _stream
