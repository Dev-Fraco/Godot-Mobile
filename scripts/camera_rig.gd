class_name CameraRig
extends Node3D
## Câmera em terceira pessoa, desacoplada do corpo:
##  - yaw/pitch: direção de mira (o corpo gira para ela ao atirar ou mirar);
##  - olhadinha (free look): gira a câmera sem mudar o yaw da mira nem a direção do corpo; ao soltar, volta atrás do corpo.
## Hierarquia: CameraRig (topo, segue o jogador) -> SpringArm3D (ombro direito, sem atravessar paredes) -> Camera3D.

const HEIGHT := 1.5
const ARM_LENGTH := 3.2
const SHOULDER := 0.55
const PITCH_MIN := -1.2217305   # -70 graus (negativo = olhando para cima)
const PITCH_MAX := 1.3089969    # +75 graus (positivo = olhando para baixo)

var target: Node3D
var yaw := 0.0
var pitch := 0.0
var look_offset := 0.0
var freelook := false
## Campo de visão desejado (70 sem mira; menor com a ampliação). A câmera se aproxima dele suavemente.
var fov_target := 70.0
## Distância do braço da câmera (m). Padrão: ARM_LENGTH. Experimento de perspectiva comprimida muda só este valor.
var arm_length := ARM_LENGTH
## Primeira pessoa (mirando): o braço da câmera encolhe até a cabeça; volta em ~0,1 s ao soltar.
var first_person := false
var _fp := 0.0
var camera: Camera3D
var _arm: SpringArm3D
var _chao_y := 0.0           # altura do chão sob o jogador: a câmera segue o chão, não o pulo
var _chao_pronto := false


func setup(t: Node3D) -> void:
	target = t
	top_level = true
	_arm = SpringArm3D.new()
	_arm.spring_length = arm_length
	_arm.collision_mask = 1 | 16      # environment e parede de gel
	_arm.margin = 0.2
	_arm.position = Vector3(SHOULDER, 0.0, 0.0)
	add_child(_arm)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.current = true
	_arm.add_child(camera)


func look(rel: Vector2, deg_per_px: float) -> void:
	look_xy(rel, deg_per_px, deg_per_px)


## Arrasto com sensibilidade separada por eixo (graus por pixel em X e em Y).
func look_xy(rel: Vector2, dx_deg: float, dy_deg: float) -> void:
	if freelook:
		look_offset -= deg_to_rad(rel.x * dx_deg)
	else:
		yaw -= deg_to_rad(rel.x * dx_deg)
	# arrastar para cima olha para cima (pitch diminui); para baixo, olha para baixo
	pitch = clampf(pitch + deg_to_rad(rel.y * dy_deg), PITCH_MIN, PITCH_MAX)


func set_freelook(on: bool) -> void:
	freelook = on


func _process(delta: float) -> void:
	if target == null:
		return
	_fp = move_toward(_fp, 1.0 if first_person else 0.0, delta * 10.0)
	_arm.spring_length = lerpf(arm_length, 0.02, _fp)
	_arm.position = Vector3(lerpf(SHOULDER, 0.0, _fp), 0.0, 0.0)
	if not freelook:
		look_offset = lerpf(look_offset, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	# altura: segue o chão (suavizado, para degraus e rampas não darem solavanco), mas não o pulo:
	# no ar a câmera fica parada e o boneco sobe e desce na tela
	if not _chao_pronto:
		_chao_y = target.global_position.y
		_chao_pronto = true
	var pulando = target.get("_vault_t")
	var no_ar := target is CharacterBody3D and (not (target as CharacterBody3D).is_on_floor() or (pulando != null and float(pulando) > 0.0))
	if not no_ar:
		_chao_y = lerpf(_chao_y, target.global_position.y, clampf(delta * 8.0, 0.0, 1.0))
	global_position = Vector3(target.global_position.x, _chao_y + HEIGHT, target.global_position.z)
	rotation = Vector3(0.0, yaw + look_offset, 0.0)
	_arm.rotation = Vector3(-pitch, 0.0, 0.0)
	camera.fov = lerpf(camera.fov, fov_target, clampf(delta * 12.0, 0.0, 1.0))
