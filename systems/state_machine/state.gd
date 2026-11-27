class_name State
extends Node
## Estado base para máquinas de estados (jogador, inimigos, chefes, objetos).
##
## Convenção: em physics_update, verifique transições PRIMEIRO e retorne logo
## após chamar machine.transition(). A máquina executa o novo estado no mesmo
## tick, evitando um quadro "morto" na troca.

var actor: Node
var machine: StateMachine


## Chamado uma vez pela máquina. Sobrescreva para guardar referências tipadas.
func setup(p_actor: Node, p_machine: StateMachine) -> void:
	actor = p_actor
	machine = p_machine


func enter(_msg: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func physics_update(_delta: float) -> void:
	pass
