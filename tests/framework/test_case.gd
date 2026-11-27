class_name TestCase
extends Node
## Base dos testes automatizados (framework próprio, sem dependências).
##
## Cada método que começa com "test_" é um teste. Podem ser assíncronos
## (usar await), o que permite simular física quadro a quadro.
## before_each/after_each rodam em volta de cada teste; `world` é um nó 3D
## limpo, recriado para cada teste.

var failures: PackedStringArray = []
var world: Node3D


func before_each() -> void:
	pass


func after_each() -> void:
	pass


# --- Asserções -------------------------------------------------------------------

func assert_true(cond: bool, msg: String = "esperava verdadeiro") -> void:
	if not cond:
		failures.append(msg)


func assert_false(cond: bool, msg: String = "esperava falso") -> void:
	if cond:
		failures.append(msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		failures.append("%s (esperado: %s, obtido: %s)" % [msg, str(expected), str(actual)])


func assert_almost(actual: float, expected: float, tolerance: float, msg: String = "") -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s (esperado: %.4f ± %.4f, obtido: %.4f)" % [msg, expected, tolerance, actual])


func assert_gt(actual: float, limit: float, msg: String = "") -> void:
	if not actual > limit:
		failures.append("%s (esperado > %.4f, obtido: %.4f)" % [msg, limit, actual])


func assert_lt(actual: float, limit: float, msg: String = "") -> void:
	if not actual < limit:
		failures.append("%s (esperado < %.4f, obtido: %.4f)" % [msg, limit, actual])


# --- Utilidades de simulação ---------------------------------------------------------

func physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func seconds(s: float) -> void:
	await physics_frames(int(ceil(s * Engine.physics_ticks_per_second)))


## Cria um bloco estático com o topo em [param top_center].
func add_block(top_center: Vector3, size: Vector3, roll_deg: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0, -size.y * 0.5, 0)
	body.add_child(shape)
	body.position = top_center
	body.rotation_degrees.z = roll_deg
	world.add_child(body)
	return body


## Instancia o Papai Noel controlado por script (sem Input real).
func add_santa(pos: Vector3) -> Santa:
	var santa: Santa = load("res://characters/santa/santa.tscn").instantiate()
	world.add_child(santa)
	santa.scripted_intent = PlayerIntent.new()
	santa.teleport(Transform3D(Basis.IDENTITY, pos))
	return santa
