extends TestCase
## Máquina de estados genérica.

class CountingState extends State:
	var entered := 0
	var exited := 0
	var updates := 0
	var next: StringName = &""

	func enter(_msg: Dictionary = {}) -> void:
		entered += 1

	func exit() -> void:
		exited += 1

	func physics_update(_delta: float) -> void:
		if next != &"":
			var n := next
			next = &""
			machine.transition(n)
			return
		updates += 1


func _make_machine() -> StateMachine:
	var sm := StateMachine.new()
	for n in ["A", "B"]:
		var s := CountingState.new()
		s.name = n
		sm.add_child(s)
	sm.initial_state = &"A"
	world.add_child(sm)
	sm.setup(world)
	sm.start()
	return sm


func test_starts_in_initial_state() -> void:
	var sm := _make_machine()
	assert_true(sm.is_in(&"A"), "deve iniciar em A")
	assert_eq((sm.states[&"A"] as CountingState).entered, 1, "enter chamado uma vez")


func test_transition_runs_new_state_same_tick() -> void:
	var sm := _make_machine()
	var a: CountingState = sm.states[&"A"]
	var b: CountingState = sm.states[&"B"]
	var changes: Array = []
	sm.state_changed.connect(func(p: StringName, c: StringName) -> void: changes.append([p, c]))
	a.next = &"B"
	sm.physics_update(0.016)
	assert_true(sm.is_in(&"B"), "deve estar em B")
	assert_eq(a.exited, 1, "A.exit chamado")
	assert_eq(b.updates, 1, "B executado no mesmo tick (sem quadro morto)")
	assert_eq(changes.size(), 1, "sinal state_changed emitido uma vez")


func test_transition_loop_is_bounded() -> void:
	var sm := StateMachine.new()
	for pair in [["X", &"Y"], ["Y", &"X"]]:
		var s := LoopState.new()
		s.name = pair[0]
		s.target = pair[1]
		sm.add_child(s)
	sm.initial_state = &"X"
	world.add_child(sm)
	sm.setup(world)
	sm.start()
	sm.physics_update(0.016)  # não pode travar em loop infinito
	var total := 0
	for s: LoopState in sm.states.values():
		total += s.runs
	assert_eq(total, StateMachine.MAX_CHAINED_TRANSITIONS + 1, "execuções limitadas")


class LoopState extends State:
	var target: StringName
	var runs := 0

	func physics_update(_delta: float) -> void:
		runs += 1
		machine.transition(target)
