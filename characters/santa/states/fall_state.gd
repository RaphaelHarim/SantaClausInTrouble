extends SantaState
## Em queda livre: trata coyote time, pulo duplo e pouso.


func physics_update(delta: float) -> void:
	if santa.is_on_floor() and santa.velocity.y <= 0.0:
		go_grounded()
		return
	if santa.wants_jump():
		if santa.can_ground_jump():
			machine.transition(&"Jump")
			return
		if santa.double_jump_available:
			machine.transition(&"Jump", {"double": true})
			return
	santa.apply_horizontal_movement(delta, false)
	santa.apply_gravity(delta)
