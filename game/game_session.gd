class_name GameSession
extends Node
## Uma partida em andamento em UMA fase.
##
## Monta tudo o que a fase precisa para ser jogada: Papai Noel, câmera, neve,
## HUD, pausa e depuração. Aplica as regras (CampaignRules, quando houver):
## presentes, vidas, savepoints, tempo, dano, saída da fase. A mesma sessão
## serve para fases originais, a fase protótipo e o "Testar" do editor.

signal restart_requested
signal quit_requested
## A fase foi concluída; [param level_score] já foi somado em rules.total_score.
signal level_completed(level_score: int)
signal game_over(reason: StringName)

const SANTA_SCENE := preload("res://characters/santa/santa.tscn")
const CAMERA_SCENE := preload("res://systems/camera/camera_rig.tscn")

## Número de cada evento na tabela sfx.txt (o mesmo no SC1 e no SC2; os nomes
## dos arquivos mudam, ex.: present.wav / present_01.wav).
const SFX_IDS := {
	&"click": 0, &"present": 1, &"jumper": 2, &"jump": 3, &"dying": 5, &"score": 6,
	&"savepoint": 13, &"extralife": 14, &"present_b": 16, &"present_c": 17,
}
## Reserva por nome (sfx.txt ausente) e eventos sem id comum.
const SFX := {
	&"jump": "sfx\\jump01.wav", &"jumper": "sfx\\jumper01.wav", &"present": "sfx\\present.wav",
	&"extralife": "sfx\\extralife.wav", &"savepoint": "sfx\\waypoint.wav", &"dying": "sfx\\dying01.wav",
	&"score": "sfx\\score.wav", &"land": "sfx\\snow01.wav",
}

@export var level_scene: PackedScene
## Alternativa a level_scene: uma fase já montada (fases originais, editor).
var level_instance: Level
## Regras da partida (null = jogo livre, sem vidas/tempo).
var rules: CampaignRules

var level: Level
var player: Santa
var camera_rig: CameraRig
var pause_menu: PauseMenu
var hud: GameHud
var finished := false
var _respawning := false
## Queda no vazio em andamento (tempo desde o grito).
var _void_time := -1.0
## Como no original (campo +0x55 do jogador): perde a vida 1,5 s depois do grito.
const VOID_FALL_TIME := 1.5
var _music_player: AudioStreamPlayer
var _music_poll := 0.0


func _ready() -> void:
	assert(level_scene != null or level_instance != null, "GameSession precisa de uma fase.")
	level = level_instance if level_instance else level_scene.instantiate() as Level
	assert(level != null, "A cena da fase precisa ter um nó raiz do tipo Level.")
	add_child(level)

	player = SANTA_SCENE.instantiate()
	if level.movement_profile:
		player.profile = level.movement_profile.duplicate()
		if rules:
			player.profile.air_jumps = rules.air_jumps()
	add_child(player)
	if level.player_visual:
		player.set_visual(level.player_visual)
	camera_rig = CAMERA_SCENE.instantiate()
	add_child(camera_rig)
	player.view_reference = camera_rig.yaw_node

	var snow := Snowfall.new()
	snow.follow_target = camera_rig
	add_child(snow)

	hud = GameHud.new()
	hud.rules = rules
	hud.level_title = level.display_name
	if level.sound_source is OriginalAssets:
		hud.assets = level.sound_source
	add_child(hud)

	pause_menu = PauseMenu.new()
	pause_menu.resume_requested.connect(set_paused.bind(false))
	pause_menu.restart_requested.connect(_on_restart)
	pause_menu.quit_requested.connect(_on_quit)
	add_child(pause_menu)

	var debug := DebugOverlay.new()
	debug.player = player
	add_child(debug)
	var hint := ControlsHint.new()
	hint.classic = player.uses_tank_controls()
	add_child(hint)

	if rules:
		rules.begin_level(int(level.get_meta(&"present_count", 0)), level.get_meta(&"present_tiers", []),
			float(level.get_meta(&"time_limit", -1.0)))
		if rules.snowballs_enabled():
			_enable_snowballs(level)
		# "LEVEL 1" grande no início, como no original.
		var custom := String(level.level_id).begins_with("custom:")
		hud.level_number = rules.current_level_number()
		hud.show_banner(level.display_name.to_upper() if custom else "FASE %d" % rules.current_level_number())
	Events.pickup_touched.connect(_on_pickup_touched)
	Events.player_hurt.connect(_on_player_hurt)
	Events.level_exit_reached.connect(_on_exit_reached)
	player.jumped.connect(_on_player_jumped)
	player.launched.connect(play_sound.bind(&"jumper"))

	_apply_quality()
	Events.settings_changed.connect(_apply_quality)
	Events.settings_changed.connect(_apply_camera_style)

	var spawn := level.get_spawn_transform()
	player.teleport(spawn)
	camera_rig.set_target(player)
	_apply_camera_style()
	camera_rig.snap_to_target(player.facing_yaw)
	_capture_mouse(true)
	Events.player_spawned.emit(player)
	Events.level_started.emit(level)


## Câmera clássica (perseguição do original) quando o Papai Noel usa o
## controle clássico; senão, a câmera moderna.
func _apply_camera_style() -> void:
	if camera_rig and player:
		camera_rig.set_classic(player.uses_tank_controls())


## Aplica a qualidade gráfica ao ambiente da fase (SSAO, brilho, sombras).
func _apply_quality() -> void:
	for we in level.find_children("*", "WorldEnvironment", true, false):
		GameSettings.apply_quality_to_environment((we as WorldEnvironment).environment)
	for light in level.find_children("*", "DirectionalLight3D", true, false):
		(light as DirectionalLight3D).shadow_enabled = GameSettings.quality > 0


func _exit_tree() -> void:
	for sig: Signal in [Events.pickup_touched, Events.player_hurt, Events.level_exit_reached, Events.settings_changed]:
		for c in sig.get_connections():
			if c["callable"].get_object() == self:
				sig.disconnect(c["callable"])
	if get_tree().paused:
		get_tree().paused = false


func _physics_process(delta: float) -> void:
	if finished or _respawning:
		return
	if _void_time < 0.0 and player.global_position.y < level.get_void_height():
		# Caiu abaixo do chão da fase: grito do Papai Noel e animação de queda.
		_void_time = 0.0
		play_sound(&"dying")
		if player.visual.has_method(&"play_void_fall"):
			player.visual.play_void_fall()
	if _void_time >= 0.0:
		_void_time += delta
		if _void_time >= VOID_FALL_TIME or player.global_position.y < level.kill_height:
			_kill_player(&"fall")
			return
	elif player.global_position.y < level.kill_height:
		_kill_player(&"fall")
		return
	var floor := player.get_floor_object()
	if floor and floor.has_method(&"on_player_stand"):
		floor.on_player_stand(player)
	if rules and not rules.tick(delta):
		hud.show_message("O tempo acabou!")
		_kill_player(&"time")


func _process(delta: float) -> void:
	# A música original pode levar alguns segundos para decodificar.
	if _music_player == null and level.music_source:
		_music_poll -= delta
		if _music_poll <= 0.0:
			_music_poll = 0.5
			var stream: AudioStream = level.music_source.get_music()
			if stream:
				_music_player = AudioStreamPlayer.new()
				_music_player.stream = stream
				_music_player.bus = &"Music"
				_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
				add_child(_music_player)
				_music_player.play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and not get_tree().paused:
		get_viewport().set_input_as_handled()
		set_paused(true)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and not get_tree().paused:
		_capture_mouse(true)  # recaptura após alt-tab


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not get_tree().paused and not _respawning and not finished:
		set_paused(true)


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		pause_menu.open()
	else:
		pause_menu.close()
	_capture_mouse(not paused)
	Events.game_paused.emit(paused)


# --- Regras --------------------------------------------------------------------------

func _on_pickup_touched(pickup: Node3D) -> void:
	if finished or _respawning or not (pickup is OriginalPickup):
		return
	var p := pickup as OriginalPickup
	match p.kind:
		OriginalPickup.Kind.PRESENT:
			if rules and rules.collect_present(p.tier):
				hud.show_message("Todos os presentes %s! Vida extra!" % CampaignRules.TIER_NAMES[p.tier])
				play_sound(&"extralife")
			# SC2: um som por tipo (present_01/02/03); sem ele, o som comum.
			if p.tier == 0 or not play_sound([&"present", &"present_b", &"present_c"][p.tier]):
				play_sound(&"present")
			p.consume()
		OriginalPickup.Kind.EXTRA_LIFE:
			if rules and not rules.savepoints_enabled():
				return  # ReverseSanta: vida extra só existe onde há savepoints
			if rules:
				rules.collect_life()
			hud.show_message("Vida extra!")
			play_sound(&"extralife")
			p.consume()
		OriginalPickup.Kind.SAVEPOINT:
			if rules and not rules.savepoints_enabled():
				return
			level.set_checkpoint(Transform3D(Basis(Vector3.UP, player.facing_yaw), p.global_position + Vector3.UP * 0.2))
			hud.show_message("Ponto de salvamento")
			play_sound(&"savepoint")
			p.consume()


func _on_player_jumped(is_double: bool) -> void:
	play_sound(&"jump")
	if is_double and rules:
		rules.on_air_jump()


func _on_player_hurt(cause: StringName) -> void:
	if not finished and not _respawning:
		_kill_player(cause)


func _on_exit_reached() -> void:
	if finished or _respawning:
		return
	if rules and not rules.can_finish():
		hud.show_message("Colete todos os presentes! (%d/%d)" % [rules.presents_collected, rules.presents_total], 1.5)
		return
	finished = true
	player.input_enabled = false
	if player.visual.has_method(&"play_cheer"):
		player.visual.play_cheer()
	play_sound(&"score")
	var score := rules.finish_level() if rules else 0
	level_completed.emit(score)


func _kill_player(cause: StringName) -> void:
	_respawning = true
	Events.player_died.emit(player, cause)
	player.input_enabled = false
	if cause != &"fall":
		play_sound(&"dying")
		if level.sound_source is OriginalAssets:
			var fx := OriginalEffect.create(level.sound_source, "effects\\hurt.txt", 0.6, true)
			if fx:
				add_child(fx)
				fx.global_position = player.global_position + Vector3.UP
				fx.emitting = true
	var over := rules.lose_life() if rules else false
	await ScreenFader.fade_out(0.3)
	if over:
		finished = true
		_respawning = false
		game_over.emit(&"time" if cause == &"time" else &"lives")
		return
	if rules and cause == &"time":
		rules.elapsed = 0.0
	player.teleport(level.get_respawn_transform())
	_void_time = -1.0
	if player.visual.has_method(&"reset_pose"):
		player.visual.reset_pose()
	camera_rig.snap_to_target(player.facing_yaw)
	await ScreenFader.fade_in(0.35)
	player.input_enabled = true
	_respawning = false
	Events.player_respawned.emit(player)


## Dificuldades altas: bonecos de neve arremessam bolas de neve.
static func _enable_snowballs(node: Node) -> void:
	for c in node.get_children():
		if c is OriginalEnemy and (c as OriginalEnemy).behavior == OriginalEnemy.Behavior.HOPPER:
			(c as OriginalEnemy).throws_snowballs = true
		_enable_snowballs(c)


func play_sound(id: StringName) -> bool:
	if level.sound_source == null:
		return false
	var path := ""
	if SFX_IDS.has(id) and level.sound_source.has_method(&"get_sound_path"):
		path = level.sound_source.get_sound_path(SFX_IDS[id])
	if path == "":
		path = SFX.get(id, "")
	if path == "":
		return false
	var stream: AudioStream = level.sound_source.get_sound(path)
	if stream == null:
		return false
	if stream:
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.bus = &"SFX"
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()
	return true


func _on_restart() -> void:
	set_paused(false)
	restart_requested.emit()


func _on_quit() -> void:
	quit_requested.emit()


static func _capture_mouse(capture: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
