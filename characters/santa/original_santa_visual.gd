class_name OriginalSantaVisual
extends Node3D
## Papai Noel ORIGINAL (gfx\weihnachtsman_000 do jogo do jogador), animado
## com as animações do .ani. Mesmo contrato do SantaVisual provisório:
## animate(), play_jump(), play_land().
##
## Uso das animações conferido no executável do SC1 (função 0x404850, tabela
## de estados em 0x404908):
##   chão parado ........ 1 (1,0×) e, de tempos em tempos, 5 ou 7 (0,5×)
##   andando / de costas  0 (0,5×)        girando no lugar ... 1 (1,0×)
##   subindo (vy > 0) ... 2 (0,5×)        descendo (vy < 0) .. 3 (0,5×)
##   caindo no vazio .... 8 (0,5×, junto do grito dying01.wav)
## As animações 4 e 6 não são usadas pelo original; o pulo duplo não tem
## animação própria (continua a de subida).

enum Clip { WALK = 0, IDLE = 1, JUMP = 2, FALL = 3, IDLE_LOOK = 5, IDLE_LOOK_2 = 7, VOID_FALL = 8 }
## Comemoração ao concluir a fase (o original não tem uma; usa a variação 7).
const CHEER := Clip.IDLE_LOOK_2

## Escala do modelo no executável original (0x3c75c28f).
const MODEL_SCALE := 0.015
## Velocidade de reprodução do original para andar, pular, cair e as variações
## do parado; o parado comum usa 1,0.
const ANIM_SPEED := 0.5
const IDLE_SPEED := 1.0
## Velocidade máxima do original (5 m/s): a 5 m/s a caminhada toca a ANIM_SPEED.
const STRIDE_SPEED := 5.0
## Intervalo entre as "olhadas em volta" quando parado.
const IDLE_LOOK_EVERY := 6.0

var model: OriginalModel
var _idle_time := 0.0
var _look_clip := -1
var _cheering := false
var _void_falling := false


func setup(p_model: OriginalModel) -> void:
	model = p_model
	model.scale = Vector3.ONE * MODEL_SCALE
	model.rotation.y = PI  # o modelo olha para +Z; o personagem usa -Z
	add_child(model)
	model.play(Clip.IDLE, 0.0, IDLE_SPEED)


func animate(delta: float, h_speed: float, _max_speed: float, v_speed: float, grounded: bool, _skidding: bool) -> void:
	if model == null or _cheering or _void_falling:
		return
	if grounded:
		if h_speed > 0.4:
			_idle_time = 0.0
			_look_clip = -1
			model.play(Clip.WALK, 0.1, ANIM_SPEED * clampf(h_speed / STRIDE_SPEED, 0.5, 1.3))
			return
		_idle_time += delta
		if _look_clip >= 0:
			# Variação do parado tocando até o fim, depois volta ao parado.
			if _idle_time >= model.get_length(_look_clip) / ANIM_SPEED:
				_look_clip = -1
				_idle_time = 0.0
				model.play(Clip.IDLE, 0.2, IDLE_SPEED)
			return
		if _idle_time >= IDLE_LOOK_EVERY:
			_look_clip = Clip.IDLE_LOOK if randf() < 0.5 else Clip.IDLE_LOOK_2
			_idle_time = 0.0
			model.play(_look_clip, 0.1, ANIM_SPEED)
			return
		model.play(Clip.IDLE, 0.2, IDLE_SPEED)
	else:
		_idle_time = 0.0
		_look_clip = -1
		if v_speed > 0.0:
			model.play(Clip.JUMP, 0.1, ANIM_SPEED)
		else:
			model.play(Clip.FALL, 0.3, ANIM_SPEED)


func play_jump(_is_double: bool = false) -> void:
	if model:
		model.play(Clip.JUMP, 0.1, ANIM_SPEED)


## O original não tem animação de pouso.
func play_land(_strength: float) -> void:
	pass


## Caindo no vazio (abaixo do chão da fase): animação 8 até o renascimento.
func play_void_fall() -> void:
	if model:
		_void_falling = true
		model.play(Clip.VOID_FALL, 0.3, ANIM_SPEED)


## Volta ao estado normal (renascimento, teleporte).
func reset_pose() -> void:
	_void_falling = false
	_cheering = false
	_look_clip = -1
	_idle_time = 0.0
	if model:
		model.play(Clip.IDLE, 0.0, IDLE_SPEED)


## Comemoração ao concluir a fase (fica até a cena trocar).
func play_cheer() -> void:
	if model:
		_cheering = true
		model.play(CHEER, 0.1, ANIM_SPEED)
