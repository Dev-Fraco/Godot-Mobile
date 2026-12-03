class_name CameraRig
extends Node3D
## Câmera em terceira pessoa, desacoplada do corpo:
##  - yaw/pitch: direção de mira (o corpo gira para ela ao atirar ou mirar);
##  - olhadinha (free look): gira a câmera sem mudar o yaw da mira nem a direção do corpo; ao soltar, volta atrás do corpo.
## Hierarquia: CameraRig (topo, segue o jogador) -> SpringArm3D (ombro direito, sem atravessar paredes) -> Camera3D.

const HEIGHT := 1.5
const ARM_LENGTH := 3.2
const SHOULDER := 0.55
const OMBRO_FOLGA := 0.15      # m: folga entre o ombro e a parede que o empurra para dentro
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
var _altura := 0.0           # altura que a câmera segue: a do boneco, inclusive no pulo e na queda
var _altura_pronta := false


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
	if not freelook:
		look_offset = lerpf(look_offset, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	# altura: segue o boneco, inclusive no pulo, na queda e na janela. No chão a suavização evita solavanco nos degraus e
	# rampas; no ar a câmera segue mais de perto, para o pulo não ficar para trás.
	if not _altura_pronta:
		_altura = target.global_position.y
		_altura_pronta = true
	var pulando = target.get("_vault_t")
	var no_ar := target is CharacterBody3D and (not (target as CharacterBody3D).is_on_floor() or (pulando != null and float(pulando) > 0.0))
	_altura = lerpf(_altura, target.global_position.y, clampf(delta * (80.0 if no_ar else 8.0), 0.0, 1.0))
	global_position = Vector3(target.global_position.x, _altura + HEIGHT, target.global_position.z)
	rotation = Vector3(0.0, yaw + look_offset, 0.0)
	# o ombro é empurrado para dentro do campo livre: se a parede do lado estiver mais perto que o ombro, ele para antes dela
	_arm.position = Vector3(_ombro_livre(lerpf(SHOULDER, 0.0, _fp)), 0.0, 0.0)
	_arm.rotation = Vector3(-pitch, 0.0, 0.0)
	# o comprimento do braço é checado aqui, no mesmo quadro (o SpringArm3D calcula na física e pode ficar um passo atrás)
	_arm.spring_length = _braco_livre(lerpf(arm_length, 0.02, _fp))
	camera.fov = lerpf(camera.fov, fov_target, clampf(delta * 12.0, 0.0, 1.0))


## Comprimento do braço que não deixa a câmera atrás de parede. Dois raios: (1) do ombro até a posição desejada da câmera,
## que para uma folga (a margem do SpringArm3D) antes da parede; (2) do centro do jogador até a câmera. O ombro fica
## 0,55 m para o lado, então pode passar ao lado de uma quina (um pilar, por exemplo) enquanto o corpo fica atrás dela:
## nesse caso o braço encurta em passos até o corpo ficar visível.
func _braco_livre(comprimento: float) -> float:
	var piv := _arm.global_position
	var costas := _arm.global_transform.basis.z
	var excluir: Array = [(target as CollisionObject3D).get_rid()] if target is CollisionObject3D else []
	var livre := comprimento
	var q := PhysicsRayQueryParameters3D.create(piv, piv + costas * livre, 1 | 16)
	q.exclude = excluir
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		livre = maxf(0.0, piv.distance_to(hit.position) - _arm.margin)
	var centro := global_position
	for i in 16:
		var q2 := PhysicsRayQueryParameters3D.create(centro, piv + costas * livre, 1 | 16)
		q2.exclude = excluir
		if get_world_3d().direct_space_state.intersect_ray(q2).is_empty():
			break
		livre = maxf(0.0, livre - 0.2)
	return livre


## Distância do ombro (m, para a direita) que não entra em parede: um raio do centro do jogador até o ombro. Se bater em
## geometria antes, o ombro para a uma folga (OMBRO_FOLGA) antes dela. Sem parede, devolve o ombro inteiro.
func _ombro_livre(ombro: float) -> float:
	if ombro <= 0.0 or target == null:
		return ombro
	var centro := global_position
	var fim := centro + global_transform.basis.x * ombro
	var q := PhysicsRayQueryParameters3D.create(centro, fim, 1 | 16)
	if target is CollisionObject3D:
		q.exclude = [(target as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return ombro
	return maxf(0.0, centro.distance_to(hit.position) - OMBRO_FOLGA)
