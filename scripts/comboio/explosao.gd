class_name ComboioExplosao
extends RefCounted
## Explosão do Comboio Fantasma: empurra os corpos do grupo "alvo_explosao" dentro do raio e causa dano em quem tiver o
## método receber_dano. O empurrão e o dano caem linearmente até zero na borda do raio. Se um corpo sólido que não é alvo
## estiver entre o centro e o alvo (parede, prédio, terreno), o empurrão e o dano caem para FATOR_COBERTURA.

const FATOR_COBERTURA := 0.3


static func aplicar(arvore: SceneTree, origem: Node3D, centro: Vector3, raio: float, forca: float, dano: float) -> int:
	var atingidos := 0
	var espaco: PhysicsDirectSpaceState3D = origem.get_world_3d().direct_space_state
	for no in arvore.get_nodes_in_group(&"alvo_explosao"):
		if no == origem or not (no is Node3D):
			continue
		var alvo := no as Node3D
		var d: Vector3 = alvo.global_position - centro
		var dist: float = d.length()
		if dist > raio:
			continue
		var fator: float = (1.0 - dist / raio) * _cobertura(espaco, origem, alvo, centro)
		if alvo is RigidBody3D:
			(alvo as RigidBody3D).apply_central_impulse(d.normalized() * forca * fator + Vector3.UP * forca * 0.2 * fator)
		if alvo.has_method("receber_dano_de"):
			alvo.call("receber_dano_de", dano * fator, origem)   # quem explodiu: o drone ou o carro (para o abate)
		elif alvo.has_method("receber_dano"):
			alvo.call("receber_dano", dano * fator)
		atingidos += 1
	return atingidos


## 1.0 se a linha do centro até o alvo está livre; FATOR_COBERTURA se um corpo sólido que não é alvo a bloqueia.
## Outros alvos do grupo não contam como cobertura, nem as hitboxes do próprio alvo: a linha passa por cima deles.
static func _cobertura(espaco: PhysicsDirectSpaceState3D, origem: Node3D, alvo: Node3D, centro: Vector3) -> float:
	var excluir: Array[RID] = []
	if origem is CollisionObject3D:
		excluir.append((origem as CollisionObject3D).get_rid())
	if alvo is CollisionObject3D:
		excluir.append((alvo as CollisionObject3D).get_rid())
	var ponto := alvo.global_position + Vector3.UP * 1.0
	for i in 8:
		var consulta := PhysicsRayQueryParameters3D.create(centro, ponto)
		consulta.exclude = excluir
		var acerto := espaco.intersect_ray(consulta)
		if acerto.is_empty():
			return 1.0
		var corpo: Object = acerto["collider"]
		if corpo is Node and ((corpo as Node).is_in_group(&"alvo_explosao") or alvo.is_ancestor_of(corpo as Node)):
			excluir.append(acerto["rid"])
			continue
		return FATOR_COBERTURA
	return 1.0
