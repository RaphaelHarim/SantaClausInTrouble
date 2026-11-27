class_name StateMachine
extends Node
## Máquina de estados finita reutilizável.
##
## Os estados são nós filhos (State). O dono chama physics_update() explicitamente
## em seu próprio _physics_process — assim a ordem de execução é determinística
## (entrada -> estado -> física), o que é essencial para testes confiáveis.

signal state_changed(previous: StringName, current: StringName)

## Máximo de transições encadeadas em um único tick (proteção contra loops).
const MAX_CHAINED_TRANSITIONS := 4

@export var initial_state: StringName

var current: State
var states: Dictionary = {}  # StringName -> State
var _started := false


func setup(actor: Node) -> void:
	for child in get_children():
		if child is State:
			states[StringName(child.name)] = child
			(child as State).setup(actor, self)


func start(msg: Dictionary = {}) -> void:
	assert(states.has(initial_state), "Estado inicial inexistente: %s" % initial_state)
	current = states[initial_state]
	_started = true
	current.enter(msg)


func get_state_name() -> StringName:
	return StringName(current.name) if current else &""


func is_in(state_name: StringName) -> bool:
	return current != null and StringName(current.name) == state_name


func transition(state_name: StringName, msg: Dictionary = {}) -> void:
	assert(states.has(state_name), "Estado inexistente: %s" % state_name)
	var previous := get_state_name()
	if current:
		current.exit()
	current = states[state_name]
	current.enter(msg)
	state_changed.emit(previous, state_name)


func physics_update(delta: float) -> void:
	if not _started:
		return
	var chained := 0
	while true:
		var running := current
		running.physics_update(delta)
		if current == running or chained >= MAX_CHAINED_TRANSITIONS:
			break
		chained += 1
