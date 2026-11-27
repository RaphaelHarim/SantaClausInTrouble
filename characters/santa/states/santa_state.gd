class_name SantaState
extends State
## Base dos estados do Papai Noel: guarda uma referência tipada ao controlador.

var santa: Santa


func setup(p_actor: Node, p_machine: StateMachine) -> void:
	super.setup(p_actor, p_machine)
	santa = p_actor as Santa


## Escolhe o estado de chão adequado após pousar.
func go_grounded() -> void:
	machine.transition(&"Move" if santa.has_move_input() else &"Idle")
