class_name OriginalSantaVisual
extends Node3D
## Papai Noel ORIGINAL (gfx\weihnachtsman_000 do jogo do jogador), animado
## com as 9 animações do .ani. Mesmo contrato do SantaVisual provisório:
## animate(), play_jump(), play_land().
##
## Identificação das animações (feita por inspeção visual, ver relatório):
##   0 passada (ciclo 0,4 s)   1 parado   2 impulso do pulo   3 ápice
##   4 aterrissagem   5 parado, olhando em volta   6 queda
##   7 comemoração   8 pulo duplo (braços abertos)

enum Clip { WALK = 0, IDLE = 1, JUMP = 2, APEX = 3, LAND = 4, IDLE_LOOK = 5, FALL = 6, CHEER = 7, AIR_JUMP = 8 }

## Escala do modelo (ReverseSanta: 0,014 → ~1,8 m de altura).
## Escala do modelo no executável original (0x3c75c28f).
const MODEL_SCALE := 0.015
## Velocidade de reprodução usada pelo original para andar, pular, ápice,
## queda e "olhar em volta" (o parado usa 1,0).
const ANIM_SPEED := 0.5
const IDLE_SPEED := 1.0
## Velocidade (m/s) em que a passada original fica natural.
## Velocidade máxima do original (5 m/s): a 5 m/s a caminhada toca a ANIM_SPEED.
const STRIDE_SPEED := 5.0

var model: OriginalModel
var _hold := 0.0          # tempo restante de uma animação curta (pouso, pulo duplo)
var _hold_clip := -1
var _idle_time := 0.0
var _cheering := false


func setup(p_model: OriginalModel) -> void:
	model = p_model
	model.scale = Vector3.ONE * MODEL_SCALE
	model.rotation.y = PI  # o modelo olha para +Z; o personagem usa -Z
	add_child(model)
	model.play(Clip.IDLE, 0.0)


func animate(delta: float, h_speed: float, _max_speed: float, v_speed: float, grounded: bool, skidding: bool) -> void:
	if model == null or _cheering:
		return
	if _hold > 0.0:
		_hold -= delta
		if _hold_clip == Clip.LAND and h_speed > 1.0:
			_hold = 0.0  # correr cancela o agachamento
		else:
			return
	if grounded:
		if h_speed > 0.4 and not skidding:
			_idle_time = 0.0
			model.play(Clip.WALK, 0.1, ANIM_SPEED * clampf(h_speed / STRIDE_SPEED, 0.5, 1.3))
		else:
			_idle_time += delta
			# Depois de um tempo parado, olha em volta de vez em quando.
			var cycle := fmod(_idle_time, 9.0)
			var looking := cycle > 6.0 and cycle < 7.8
			model.play(Clip.IDLE_LOOK if looking else Clip.IDLE, 0.2, ANIM_SPEED if looking else IDLE_SPEED)
	else:
		_idle_time = 0.0
		if v_speed > 2.5:
			model.play(Clip.JUMP, 0.1, ANIM_SPEED)
		elif v_speed > -3.0:
			model.play(Clip.APEX, 0.3, ANIM_SPEED)
		else:
			model.play(Clip.FALL, 0.3, ANIM_SPEED)


func play_jump(is_double: bool = false) -> void:
	if model == null:
		return
	if is_double:
		_hold_clip = Clip.AIR_JUMP
		_hold = 0.35 / ANIM_SPEED
		model.play(Clip.AIR_JUMP, 0.05, ANIM_SPEED)
	else:
		_hold = 0.0
		model.play(Clip.JUMP, 0.05, ANIM_SPEED)


func play_land(strength: float) -> void:
	if model == null or strength < 0.25:
		return
	_hold_clip = Clip.LAND
	_hold = 0.15 / ANIM_SPEED
	model.play(Clip.LAND, 0.05, ANIM_SPEED)


## Comemoração ao concluir a fase (fica até a cena trocar).
func play_cheer() -> void:
	if model:
		_cheering = true
		model.play(Clip.CHEER, 0.1, ANIM_SPEED)
