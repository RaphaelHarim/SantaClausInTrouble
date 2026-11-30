class_name OriginalPlatformTrigger
extends StaticBody3D
## Plataformas sólidas que reagem a quem pisa nelas:
##  - JUMPER: trampolim (lança o Papai Noel).
##  - EXIT: saída da fase.
##  - FIRE: plataforma em chamas ("Rectform FIRE"): fere ao tocar.

enum Kind { JUMPER, EXIT, FIRE }

## Altura do trampolim: impulso 17,5 com gravidade 2×9,81 (ReverseSanta) ≈ 7,8 m.
const JUMPER_HEIGHT := 17.5 * 17.5 / (2.0 * 2.0 * 9.81)

var kind: Kind = Kind.JUMPER


func on_player_stand(player: Node3D) -> void:
	match kind:
		Kind.JUMPER:
			if player.has_method(&"launch"):
				player.launch(JUMPER_HEIGHT)
		Kind.EXIT:
			Events.level_exit_reached.emit()
		Kind.FIRE:
			Events.player_hurt.emit(&"fire")


## Chamas simples (o sistema de efeitos original será convertido depois).
func add_flames(top_y: float, size: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(size * 0.4, 0.05, size * 0.4)
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 7.0, 0)  # "Gravitation 0.0 7.0 0.0" em effects\fire.txt
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.6
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 0.2, 0.85))  # Start_Color_ARGB 200 255 255 0
	grad.set_color(1, Color(1.0, 0.1, 0.0, 0.0))   # End_Color_ARGB 255 255 0 0
	p.color_ramp = grad
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	p.mesh = quad
	p.position = Vector3(0, top_y, 0)
	add_child(p)
