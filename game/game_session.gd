class_name GameSession
extends Node
## Uma partida em andamento em UMA fase.
##
## Monta tudo o que a fase precisa para ser jogada: Papai Noel, câmera, neve,
## pausa e depuração. Trata queda no vazio e reaparecimento. A mesma sessão
## servirá para a campanha e para o modo "Testar" do editor de fases.

signal restart_requested
signal quit_requested

const SANTA_SCENE := preload("res://characters/santa/santa.tscn")
const CAMERA_SCENE := preload("res://systems/camera/camera_rig.tscn")

@export var level_scene: PackedScene
## Alternativa a level_scene: uma fase já montada (fases originais, editor).
var level_instance: Level

var level: Level
var player: Santa
var camera_rig: CameraRig
var pause_menu: PauseMenu
var _respawning := false


func _ready() -> void:
	assert(level_scene != null or level_instance != null, "GameSession precisa de uma fase.")
	level = level_instance if level_instance else level_scene.instantiate() as Level
	assert(level != null, "A cena da fase precisa ter um nó raiz do tipo Level.")
	add_child(level)

	player = SANTA_SCENE.instantiate()
	add_child(player)
	camera_rig = CAMERA_SCENE.instantiate()
	add_child(camera_rig)
	player.view_reference = camera_rig.yaw_node

	var snow := Snowfall.new()
	snow.follow_target = camera_rig
	add_child(snow)

	pause_menu = PauseMenu.new()
	pause_menu.resume_requested.connect(set_paused.bind(false))
	pause_menu.restart_requested.connect(_on_restart)
	pause_menu.quit_requested.connect(_on_quit)
	add_child(pause_menu)

	var debug := DebugOverlay.new()
	debug.player = player
	add_child(debug)
	add_child(ControlsHint.new())

	var spawn := level.get_spawn_transform()
	player.teleport(spawn)
	camera_rig.set_target(player)
	camera_rig.snap_to_target(player.facing_yaw)
	_capture_mouse(true)
	Events.player_spawned.emit(player)
	Events.level_started.emit(level)


func _physics_process(_delta: float) -> void:
	if not _respawning and player.global_position.y < level.kill_height:
		_respawn_after_fall()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and not get_tree().paused:
		get_viewport().set_input_as_handled()
		set_paused(true)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and not get_tree().paused:
		_capture_mouse(true)  # recaptura após alt-tab


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not get_tree().paused and not _respawning:
		set_paused(true)


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		pause_menu.open()
	else:
		pause_menu.close()
	_capture_mouse(not paused)
	Events.game_paused.emit(paused)


func _respawn_after_fall() -> void:
	_respawning = true
	Events.player_died.emit(player, &"fall")
	player.input_enabled = false
	await ScreenFader.fade_out(0.3)
	player.teleport(level.get_respawn_transform())
	camera_rig.snap_to_target(player.facing_yaw)
	await ScreenFader.fade_in(0.35)
	player.input_enabled = true
	_respawning = false
	Events.player_respawned.emit(player)


func _on_restart() -> void:
	set_paused(false)
	restart_requested.emit()


func _on_quit() -> void:
	quit_requested.emit()


func _exit_tree() -> void:
	if get_tree().paused:
		get_tree().paused = false


static func _capture_mouse(capture: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
