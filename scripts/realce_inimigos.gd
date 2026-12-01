class_name RealceInimigos
extends Node
## Contorno dos inimigos: liga o outline só nos inimigos (grupos "enemies" e "targets", a equipe adversária)
## que estão à vista do jogador: dentro do quadro da câmera, vivos, visíveis e sem obstáculo na linha de visão.
## Aliados nunca entram aqui. Verifica a cada 0,1 s; só mexe no material quando o estado muda.

const CHECA_A_CADA := 0.1
const OCLUSORES := 1 | 16       # ambiente e muralha (os alvos têm camadas 4 e 8, que não bloqueiam a visão)

var jogador: Player
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t < CHECA_A_CADA or jogador == null or jogador.cam_rig == null or jogador.cam_rig.camera == null:
		return
	_t = 0.0
	var cam := jogador.cam_rig.camera
	var espaco := get_viewport().find_world_3d().direct_space_state
	var vistos := {}
	for g in ["enemies", "targets"]:
		for n in get_tree().get_nodes_in_group(g):
			vistos[n] = n
	for n in vistos:
		var alvo := n as Target
		if alvo == null:
			continue
		var em_vista := _em_vista(alvo, cam, espaco)
		if alvo.has_meta("contorno_estado") and bool(alvo.get_meta("contorno_estado")) == em_vista:
			continue
		alvo.set_meta("contorno_estado", em_vista)
		ShaderFX.contorno(alvo, em_vista)


func _em_vista(alvo: Target, cam: Camera3D, espaco: PhysicsDirectSpaceState3D) -> bool:
	if not alvo.visible or alvo.hp <= 0.0:
		return false
	var p := alvo.torso_position()
	if not cam.is_position_in_frustum(p):
		return false
	return EnemyVisibility.clear_line(espaco, cam.global_position, p, OCLUSORES)
