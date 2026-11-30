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
	if player == null or hp <= 0.0 or not visible or player.knocked:
		return
	if fire_cd > 0.0:
		return
	if not sees_player():
		return
	fire_cd = FIRE_INTERVAL
	player.take_damage(DAMAGE, "body")


## Verdadeiro se o jogador está dentro do alcance e a linha até o torso dele não é bloqueada.
func sees_player() -> bool:
	var aim := player.global_position + Vector3(0, AIM_Y, 0)
	if aim.distance_to(global_position) > SIGHT_RANGE:
		return false
	var from := global_position + Vector3(0, EYE_Y, 0)
	var q := PhysicsRayQueryParameters3D.create(from, aim, RAY_MASK)
	q.exclude = _own_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.collider == player


## As caixas de colisão deste alvo: o raio do inimigo não pode bater nelas.
func _own_rids() -> Array:
	var out: Array = []
	for c in get_children():
		if c is CollisionObject3D:
			out.append((c as CollisionObject3D).get_rid())
	return out
