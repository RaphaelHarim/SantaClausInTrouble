class_name Level
extends Node3D
## Raiz de toda fase jogável (campanha ou criada no editor).
##
## A fase descreve O MUNDO (geometria, ponto inicial, limites); quem coloca o
## jogador, a câmera e a interface é a GameSession. Assim, a mesma sessão roda
## qualquer fase — inclusive as montadas no editor de fases.

@export var level_id: StringName = &""
@export var display_name := ""
## Abaixo desta altura o jogador é considerado caído no vazio.
@export var kill_height := -10.0
## Abaixo desta altura não há mais chão onde pousar: começa a queda no vazio
## (grito e animação de queda; o original perde a vida 1,5 s depois).
## NAN = igual a kill_height (grito e renascimento juntos).
@export var void_height := NAN


func get_void_height() -> float:
	return void_height if not is_nan(void_height) else kill_height
@export var spawn_point: Node3D
## Física do Papai Noel nesta fase (null = perfil padrão do personagem).
@export var movement_profile: MovementProfile
## Fontes de som do jogo original (OriginalAssets), se houver.
var sound_source: Object
## Visual do jogador fornecido pela fase (ex.: Papai Noel original).
var player_visual: Node3D
## Música da fase (pode ficar pronta depois do início: ver GameSession).
var music_source: Object

var _checkpoint_xform: Transform3D
var _has_checkpoint := false


func get_spawn_transform() -> Transform3D:
	if spawn_point:
		return spawn_point.global_transform
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0))


## Ponto de reaparecimento: último checkpoint ativado ou o início da fase.
func get_respawn_transform() -> Transform3D:
	return _checkpoint_xform if _has_checkpoint else get_spawn_transform()


func set_checkpoint(xform: Transform3D) -> void:
	_checkpoint_xform = xform
	_has_checkpoint = true


func clear_checkpoint() -> void:
	_has_checkpoint = false
