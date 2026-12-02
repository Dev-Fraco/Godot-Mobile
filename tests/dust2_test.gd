extends SceneTree
## Teste (headless): o mapa estilo Dust 2 carrega com as partes e a colisão; os spawns, os sites, o túnel e as rampas
## são pisáveis; as paredes bloqueiam o caminho para fora do mapa; a parede lateral da entrada segura quem cai; a grama
## existe; a pegada fica marcada; quem cai para fora do mapa volta ao spawn.
## Rodar: godot --headless --path . -s res://tests/dust2_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var mapa: Node = load("res://scenes/dust2.tscn").instantiate()
	root.add_child(mapa)
	for i in 5:
		await process_frame
	var mapa_node := mapa.get_node_or_null("Mapa")
	_check("mapa carregado (nó Mapa)", mapa_node != null)
	var partes := ["chao", "piso_subterraneo", "teto_subterraneo", "solo_subterraneo", "parede_azulejo", "parede_concreto",
		"parede_enfeitada", "parede_tijolo", "parede_baixa", "parede_curva", "portal", "enfeites", "pilares"]
	var com_colisao := 0
	for p in partes:
		var mi := _acha(mapa, p)
		if mi != null and mi.get_child_count() > 0:
			com_colisao += 1
	_check("partes do mapa, cada uma com colisão", com_colisao == partes.size(), "n=%d de %d" % [com_colisao, partes.size()])
	var chao := _acha(mapa, "chao")
	_check("chão usa o shader de degradê", chao != null and chao.material_override is ShaderMaterial
		and (chao.material_override as ShaderMaterial).get_shader_parameter("pesos") != null)
	var tijolo := _acha(mapa, "parede_tijolo")
	_check("parede de tijolo usa o shader de tijolo (modo 7)", tijolo != null and tijolo.material_override is ShaderMaterial
		and int((tijolo.material_override as ShaderMaterial).get_shader_parameter("modo")) == 7)

	var jog: Player = null
	for c in mapa.find_children("*", "", true, false):
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador")
		quit(1)
		return
	var S = load("res://scripts/dust2.gd")

	# spawns, sites, meio, túnel e rampas: o jogador fica de pé na altura do chão de cada lugar
	for ponto in [["spawn T", S.SPAWN_T, 0.0], ["spawn CT", S.SPAWN_CT, 0.0], ["site B", Vector3(46.0, 0.0, 39.0), 0.0],
			["site A", Vector3(-40.0, 0.0, -34.0), 0.0], ["centro do meio", Vector3(0.0, 0.0, -2.0), 0.0],
			["túnel subterrâneo", Vector3(9.0, -3.2, 23.0), -3.2], ["rampa do spawn T", Vector3(-33.0, -1.2, 43.0), -1.2],
			["rampa do túnel ao site B", Vector3(22.0, -1.6, 23.0), -1.6]]:
		jog.global_position = ponto[1] + Vector3(0.0, 0.5, 0.0)
		jog.velocity = Vector3.ZERO
		for i in 120:
			await physics_frame
		_check("de pé no %s" % ponto[0], jog.is_on_floor() and absf(jog.global_position.y - ponto[2]) < 0.2,
			"y=%.2f esperado=%.2f" % [jog.global_position.y, ponto[2]])

	# parede lateral da entrada do túnel (linha 45 da grade, 4 m de altura): quem cai de cima para no topo
	jog.global_position = Vector3(-32.0, 8.0, 41.0)
	jog.velocity = Vector3.ZERO
	for i in 120:
		await physics_frame
	_check("parede lateral da entrada segura quem cai (topo)", jog.is_on_floor() and absf(jog.global_position.y - 4.0) < 0.2,
		"y=%.2f esperado=4.00" % jog.global_position.y)

	# paredes: um raio do spawn T para o sul, para fora do mapa, bate numa parede
	var espaco := jog.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(S.SPAWN_T + Vector3(0, 1.5, 0), S.SPAWN_T + Vector3(0, 1.5, 80))
	q.exclude = [jog.get_rid()]
	var hit := espaco.intersect_ray(q)
	_check("parede bloqueia o caminho para fora do mapa (sul)", not hit.is_empty(), "colisor=%s" % (str(hit.collider.name) if not hit.is_empty() else "-"))

	# grama: lâminas espetadas em MultiMesh
	var grama := mapa.find_child("grama", true, false) as MultiMeshInstance3D
	var n_grama := grama.multimesh.instance_count if grama != null else -1
	_check("grama com lâminas (MultiMesh)", n_grama >= 5000, "n=%d" % n_grama)

	# pegada: carimbar no meio de um ponto de chão marca o mapa de pegadas (20 px por metro)
	mapa.marcar_pegada(Vector2(-30.0, 40.0), Vector2(1.0, 0.0))
	var rastro: Image = mapa.get("_rastro_img")
	var marca := rastro.get_pixel(int((-30.0 + 60.0) * 20.0), int((40.0 + 50.0) * 20.0)).r
	_check("pegada marcada no mapa de pisada", marca > 0.9, "valor=%.2f" % marca)

	# quem cai para fora do mapa volta ao spawn T
	jog.global_position = Vector3(0.0, -20.0, 0.0)
	jog.velocity = Vector3.ZERO
	for i in 180:
		await physics_frame
	_check("quem cai fora do mapa volta ao spawn T", jog.is_on_floor() and jog.global_position.distance_to(S.SPAWN_T) < 2.0,
		"pos=%s" % str(jog.global_position))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)


func _acha(no: Node, nome: String) -> MeshInstance3D:
	for n in no.find_children("*", "MeshInstance3D", true, false):
		if n.name == nome:
			return n
	return null
