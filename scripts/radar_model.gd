class_name RadarModel
extends RefCounted
## Modelo do radar tático: decide o que o jogador pode ver no minimapa, seguindo as regras de informação de um jogo competitivo.
##  - Companheiros (grupo "allies") aparecem sempre, dentro do alcance do radar: são da equipe.
##  - Inimigos (grupos "targets" e "enemies", vivos) só aparecem se estão no quadro da câmera com linha livre até o
##    jogador, ou se um companheiro tem linha livre até eles (detecção compartilhada pela equipe). Depois de sair da vista,
##    o inimigo fica marcado no último lugar onde foi visto, por MEMORIA_S segundos.
##  - Nenhuma outra posição de inimigo sai deste modelo: quem está atrás de parede não vaza para o radar.
## Atualiza a cada INTERVALO_S (10 Hz), não a cada quadro. O HUD só desenha o que está em `pontos`.

const INTERVALO_S := 0.1
const MEMORIA_S := 3.0
const ALCANCE_M := 40.0               # alcance do radar, em metros do jogador (no plano do chão)
const ALCANCE_COMPANHEIRO_M := 60.0   # alcance de visão de um companheiro para detectar um inimigo
const OCLUSORES := 1 | 16             # ambiente e muralha (mesmo critério do RealceInimigos)
const ALTURA_OLHO := 1.5
const LIMITE_NIVEL_Y := -1.0          # abaixo disso, a posição está no subterrâneo

## Cada ponto: {pos: Vector3, tipo: "aliado" | "inimigo", vivo: bool, nivel: int (0 superfície, -1 subterrâneo), idade: float}
var pontos: Array = []

var _t := 0.0
var _memoria := {}      # id do inimigo -> {resta: float, pos: Vector3, nivel: int}


## Recalcula os pontos a partir do jogador (chame a cada quadro; o modelo se limita a INTERVALO_S).
func atualiza(delta: float, jogador: Node3D, camera: Camera3D, arvore: SceneTree, espaco: PhysicsDirectSpaceState3D) -> void:
	_t += delta
	if _t < INTERVALO_S:
		return
	var dt := _t
	_t = 0.0
	pontos.clear()
	if jogador == null or arvore == null or espaco == null:
		return
	var origem := jogador.global_position
	var aliados: Array = []
	for n in arvore.get_nodes_in_group("allies"):
		var a := n as Node3D
		if a == null:
			continue
		aliados.append(a)
		if _no_alcance(origem, a.global_position):
			pontos.append({"pos": a.global_position, "tipo": "aliado", "vivo": _vivo(a),
				"nivel": _nivel(a.global_position), "idade": 0.0})
	var inimigos := {}
	for g in ["targets", "enemies"]:
		for n in arvore.get_nodes_in_group(g):
			var no := n as Node3D
			if no != null and not no.is_in_group("allies"):
				inimigos[no.get_instance_id()] = no
	for id in inimigos:
		var inimigo: Node3D = inimigos[id]
		if not _vivo(inimigo):
			_memoria.erase(id)
			continue
		var alvo := _alvo_do_corpo(inimigo)
		var visto := _visto_pelo_jogador(camera, alvo, espaco) or _visto_por_companheiro(alvo, aliados, espaco)
		if visto:
			_memoria[id] = {"resta": MEMORIA_S, "pos": inimigo.global_position, "nivel": _nivel(inimigo.global_position)}
		elif _memoria.has(id):
			_memoria[id]["resta"] = float(_memoria[id]["resta"]) - dt
			if float(_memoria[id]["resta"]) <= 0.0:
				_memoria.erase(id)
		if _memoria.has(id):
			var m: Dictionary = _memoria[id]
			if _no_alcance(origem, m["pos"]):
				pontos.append({"pos": m["pos"], "tipo": "inimigo", "vivo": true, "nivel": int(m["nivel"]),
					"idade": MEMORIA_S - float(m["resta"])})
	for id in _memoria.keys():
		if not inimigos.has(id):
			_memoria.erase(id)


## Nível (0 superfície, -1 subterrâneo) de uma posição do mundo.
static func nivel_de(pos: Vector3) -> int:
	return -1 if pos.y < LIMITE_NIVEL_Y else 0


func _nivel(pos: Vector3) -> int:
	return RadarModel.nivel_de(pos)


static func _vivo(no: Node) -> bool:
	var hp = no.get("hp")
	return hp == null or float(hp) > 0.0


static func _no_alcance(origem: Vector3, pos: Vector3) -> bool:
	return Vector2(pos.x - origem.x, pos.z - origem.z).length() <= ALCANCE_M


static func _alvo_do_corpo(no: Node3D) -> Vector3:
	if no.has_method("torso_position"):
		return no.call("torso_position")
	return no.global_position + Vector3(0.0, 1.2, 0.0)


func _visto_pelo_jogador(camera: Camera3D, alvo: Vector3, espaco: PhysicsDirectSpaceState3D) -> bool:
	if camera == null or not camera.is_position_in_frustum(alvo):
		return false
	return EnemyVisibility.clear_line(espaco, camera.global_position, alvo, OCLUSORES)


func _visto_por_companheiro(alvo: Vector3, aliados: Array, espaco: PhysicsDirectSpaceState3D) -> bool:
	for a in aliados:
		var a3 := a as Node3D
		if not _vivo(a3):
			continue
		var olho := a3.global_position + Vector3(0.0, ALTURA_OLHO, 0.0)
		if olho.distance_to(alvo) > ALCANCE_COMPANHEIRO_M:
			continue
		if EnemyVisibility.clear_line(espaco, olho, alvo, OCLUSORES):
			return true
	return false
