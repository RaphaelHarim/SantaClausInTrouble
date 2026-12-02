class_name OriginalPickup
extends Area3D
## Presentes, vidas extras e savepoints das fases originais.
## Ao ser tocado, avisa a sessão (Events.pickup_touched); a sessão aplica as
## regras e chama consume() se o item deve sumir (ex.: savepoints desativados
## nas dificuldades altas continuam no lugar, como no ReverseSanta).

enum Kind { PRESENT, EXTRA_LIFE, SAVEPOINT }

var kind: Kind = Kind.PRESENT
## Tipo do presente (SC2: "MISC 0 0|1|2" = PRESENT A/B/C; o SC1 só tem o 0).
var tier := 0
var radius := 1.0
var visual: Node3D
var consumed := false
## Efeito original contínuo (some junto com o item).
var effect: Node3D
var _time := 0.0
var _base_y := 0.0


func _ready() -> void:
	collision_layer = 1 << 3  # collectibles
	collision_mask = 1 << 1   # player
	monitorable = false
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	cs.shape = sphere
	cs.position = Vector3(0, radius * 0.6, 0)
	add_child(cs)
	body_entered.connect(_on_body_entered)
	_time = randf() * TAU
	if visual:
		_base_y = visual.position.y


func _on_body_entered(body: Node3D) -> void:
	if not consumed and body.is_in_group(&"player"):
		Events.pickup_touched.emit(self)


func consume() -> void:
	consumed = true
	set_deferred(&"monitoring", false)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 1.6, 0.12)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.18)
	tw.tween_callback(func() -> void: visible = false)
	if effect:
		effect.queue_free()


func _process(delta: float) -> void:
	if consumed or visual == null:
		return
	_time += delta
	visual.rotation.y += delta * (1.6 if kind != Kind.SAVEPOINT else 0.8)
	if kind != Kind.SAVEPOINT:
		visual.position.y = _base_y + sin(_time * 2.2) * 0.12
