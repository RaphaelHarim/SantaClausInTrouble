extends SantaState
## Subida do pulo. Soltar o botão aumenta a gravidade (pulo de altura variável).


func enter(msg: Dictionary = {}) -> void:
	santa.perform_jump(msg.get("double", false))


func physics_update(delta: float) -> void:
	if santa.velocity.y <= 0.0:
		if santa.is_on_floor():
			go_grounded()
		else:
			machine.transition(&"Fall")
		return
	if santa.wants_jump() and santa.double_jump_available:
		machine.transition(&"Jump", {"double": true})
		return
	santa.apply_horizontal_movement(delta, false)
	santa.apply_gravity(delta)
