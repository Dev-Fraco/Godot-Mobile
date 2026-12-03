class_name Ally
extends Node3D
## Aliado de treino com IA básica: segue o jogador e atira no alvo vivo mais próximo que esteja à vista.
## Não tem colisão própria: ainda não há inimigo que atire nele. Usa o mesmo caminho de dano dos alvos (take_damage).

const MAX_HP := 200.0
const FOLLOW_OFFSET := Vector3(-2.5, 0.0, 2.5)   # atrás e à esquerda do jogador (fixo no mundo)
const FOLLOW_SPEED := 4.0                          # m/s
const STOP_DIST := 1.2                             # não anda se já estiver perto do ponto de seguir
const SIGHT_RANGE := 60.0                          # m
const FIRE_INTERVAL := 0.5                         # s entre tiros
const DAMAGE := 12.0                               # dano por tiro no torso
const HEAD_MULT := 2.5
const EYE_Y := 1.5
const RAY_MASK := 1 | 4 | 8 | 16                   # ambiente, alvos (torso/membros e cabeça), gel

var hp := MAX_HP
var player: Node3D
var aim_target: Target                             # alvo atual; null se não há alvo à vista
var parado := false                                # companheiro de equipe em posição: não segue o jogador (não tem colisão, andaria através das paredes)

var _human: AnimCharacter
var _fire_cd := 0.0
var _speed := 0.0
var _facing := 0.0
var _last_move := Vector3.ZERO


func _ready() -> void:
	_human = AnimCharacter.new()
	add_child(_human)
	add_to_group("allies")


func bind(p: Node3D) -> void:
	player = p


## Ponto onde o aliado quer ficar, em relação ao jogador.
static func follow_point(player_pos: Vector3) -> Vector3:
	return player_pos + FOLLOW_OFFSET


## Alvo vivo, visível e mais próximo dentro do alcance (ou null).
static func nearest_alive(from: Vector3, targets: Array) -> Target:
	var best: Target = null
	var best_d := SIGHT_RANGE * SIGHT_RANGE
	for t in targets:
		var tg := t as Target
		if tg == null or tg.hp <= 0.0 or not tg.visible:
			continue
		var d := from.distance_squared_to(tg.torso_position())
		if d <= best_d:
			best_d = d
			best = tg
	return best


func _physics_process(delta: float) -> void:
	if player == null or hp <= 0.0:
		return
	_fire_cd = maxf(0.0, _fire_cd - delta)
	var eye := global_position + Vector3(0, EYE_Y, 0)
	aim_target = _pick_visible(eye)
	if not parado:
		_move(delta)
	if aim_target != null and _fire_cd <= 0.0:
		_fire(eye)
	var face_dir := Vector3.ZERO
	if aim_target != null:
		face_dir = aim_target.torso_position() - eye
	elif _speed > 0.0:
		face_dir = _last_move
	face_dir.y = 0.0
	if face_dir.length_squared() > 0.0001:
		_facing = lerp_angle(_facing, atan2(-face_dir.x, -face_dir.z), clampf(delta * 10.0, 0.0, 1.0))
	rotation.y = _facing
	_human.update(_speed, false, false, 1.0 if aim_target != null else 0.0, false)



func _move(delta: float) -> void:
	var to_point := follow_point(player.global_position) - global_position
	to_point.y = 0.0
	var dist := to_point.length()
	_speed = 0.0
	if dist > STOP_DIST:
		var step := minf(FOLLOW_SPEED * delta, dist - STOP_DIST * 0.5)
		var dir := to_point / dist
		global_position += dir * step
		_speed = FOLLOW_SPEED
		_last_move = dir


func _pick_visible(eye: Vector3) -> Target:
	var cand := nearest_alive(eye, get_tree().get_nodes_in_group("targets"))
	if cand == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(eye, cand.torso_position(), RAY_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider.has_meta("target"):
		return null
	return cand if hit.collider.get_meta("target") == cand else null


func _fire(eye: Vector3) -> void:
	_fire_cd = FIRE_INTERVAL
	var q := PhysicsRayQueryParameters3D.create(eye, aim_target.torso_position(), RAY_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var col: Object = hit.collider
	if not col.has_meta("target"):
		return
	var dmg := DAMAGE * (HEAD_MULT if col.get_meta("region") == "head" else 1.0)
	(col.get_meta("target") as Target).take_damage(dmg)


func take_damage(dmg: float) -> void:
	hp = maxf(0.0, hp - dmg)
	ShaderFX.hit_flash(_human)     # só o visual
