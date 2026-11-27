extends SantaState
## Andando ou correndo no chão (inclui derrapagem ao inverter a direção).


func physics_update(delta: float) -> void:
	if not santa.is_on_floor():
		machine.transition(&"Fall")
		return
	if santa.wants_jump():
		machine.transition(&"Jump")
		return
	if not santa.has_move_input():
		machine.transition(&"Idle")
		return
	santa.apply_horizontal_movement(delta, true)
	santa.apply_gravity(delta)
