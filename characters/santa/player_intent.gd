class_name PlayerIntent
extends RefCounted
## "O que o jogador quer fazer" neste tick, independente do dispositivo.
##
## O controlador lê apenas esta estrutura — nunca o Input diretamente — o que
## permite testes automatizados, cutscenes e replays injetando intenções.

var move := Vector2.ZERO
var jump_pressed := false
var jump_held := false
var run_held := false
var interact_pressed := false


func clear() -> void:
	move = Vector2.ZERO
	jump_pressed = false
	jump_held = false
	run_held = false
	interact_pressed = false
