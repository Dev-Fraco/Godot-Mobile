class_name Enemy
extends Target
## Alvo que revida: se o jogador estiver à vista (raio sem obstáculo) e dentro do alcance, atira no torso dele.
## Continua sendo um alvo comum: o tiro do jogador o abate com as mesmas caixas de colisão de Target.

const SIGHT_RANGE := 50.0
const FIRE_INTERVAL := 1.2
const FIRST_SHOT_DELAY := 1.0
const DAMAGE := 8.0                 # dano no torso, antes da armadura
const EYE_Y := 1.6
const AIM_Y := 1.2
const RAY_MASK := 1 | 2 | 4 | 8 | 16  # ambiente, jogador, alvos (torso e cabeça), gel

var player: Player
var fire_cd := FIRST_SHOT_DELAY


func _ready() -> void:
	super._ready()
	add_to_group("enemies")


func _physics_process(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	if player == null or hp <= 0.0 or not visible or fire_cd > 0.0:
		return
	var victim := _pick_victim()
	if victim == null:
		return
	fire_cd = FIRE_INTERVAL
	if victim is Ally:
		(victim as Ally).take_damage(DAMAGE)
	else:
		player.take_damage(DAMAGE, "body")


## Alvo do tiro: o mais próximo entre o jogador e os aliados vivos que estejam à vista (o jogador só se não estiver nocauteado).
func _pick_victim() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	if not player.knocked and sees_player():
		best = player
		best_d = global_position.distance_to(player.global_position)
	for a in get_tree().get_nodes_in_group("allies"):
		var al := a as Ally
		if al == null or al.hp <= 0.0:
			continue
		var d := global_position.distance_to(al.global_position)
		if d < best_d and _sees(al.global_position + Vector3(0, AIM_Y, 0), null):
			best = al
			best_d = d
	return best


## Verdadeiro se o jogador está dentro do alcance e a linha até o torso dele não é bloqueada.
func sees_player() -> bool:
	return _sees(player.global_position + Vector3(0, AIM_Y, 0), player)


## Linha livre até o ponto. Com corpo (o jogador), o primeiro colisor atingido precisa ser esse corpo;
## sem corpo (o aliado não tem colisão), a linha só pode estar livre de obstáculos.
func _sees(aim: Vector3, body: Object) -> bool:
	if aim.distance_to(global_position) > SIGHT_RANGE:
		return false
	var from := global_position + Vector3(0, EYE_Y, 0)
	var q := PhysicsRayQueryParameters3D.create(from, aim, RAY_MASK)
	q.exclude = _own_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if body == null:
		return hit.is_empty()
	return not hit.is_empty() and hit.collider == body


## As caixas de colisão deste alvo: o raio do inimigo não pode bater nelas.
func _own_rids() -> Array:
	var out: Array = []
	for c in get_children():
		if c is CollisionObject3D:
			out.append((c as CollisionObject3D).get_rid())
	return out
