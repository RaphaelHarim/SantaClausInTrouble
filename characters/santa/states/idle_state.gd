extends SantaState
## Parado no chão (desacelera até zerar).


func physics_update(delta: float) -> void:
	if not santa.is_on_floor():
		machine.transition(&"Fall")
		return
	if santa.wants_jump():
		machine.transition(&"Jump")
		return
	if santa.has_move_input():
		machine.transition(&"Move")
		return
	santa.apply_horizontal_movement(delta, true)
	santa.apply_gravity(delta)
