class_name Snowfall
extends GPUParticles3D
## Neve caindo ao redor de um alvo (normalmente a câmera).
##
## Em vez de cobrir a fase inteira, um volume de partículas acompanha o alvo:
## custo constante, independente do tamanho da fase. Partículas em coordenadas
## globais, então o movimento da câmera não "arrasta" os flocos.

@export var follow_target: Node3D
@export var area_size := Vector3(44.0, 4.0, 44.0)
@export var height_above := 10.0
@export var density := 2200
@export var fall_speed := 1.4


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	local_coords = false
	amount = density
	lifetime = 14.0
	preprocess = 14.0
	visibility_aabb = AABB(Vector3(-area_size.x, -40.0, -area_size.z), Vector3(area_size.x * 2.0, 60.0, area_size.z * 2.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = area_size * 0.5
	pm.direction = Vector3(0.15, -1.0, 0.05)
	pm.spread = 12.0
	pm.initial_velocity_min = fall_speed * 0.7
	pm.initial_velocity_max = fall_speed * 1.3
	pm.gravity = Vector3(0.0, -0.25, 0.0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 6.0
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	process_material = pm

	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.92, 0.95, 1.0, 0.9)
	quad.material = mat
	draw_pass_1 = quad
	emitting = true


func _process(_delta: float) -> void:
	if follow_target and is_instance_valid(follow_target):
		global_position = follow_target.global_position + Vector3(0.0, height_above, 0.0)
