extends SceneTree
## Teste (headless): o mapa estilo Dust 2 carrega com as partes e a colisão; os spawns e os sites são pisáveis;
## as paredes bloqueiam o caminho para fora do mapa.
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
	var partes := ["piso_normal", "piso_site_a", "piso_site_b", "paredes", "caixas", "pilares"]
	var com_colisao := 0
	for p in partes:
		var mi := _acha(mapa, p)
		if mi != null and mi.get_child_count() > 0:
			com_colisao += 1
	_check("seis partes do mapa, cada uma com colisão", com_colisao == partes.size(), "n=%d" % com_colisao)

	var jog: Player = null
	for c in mapa.find_children("*", "", true, false):
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador")
		quit(1)
		return
	var S = load("res://scripts/dust2.gd")

	# spawns e sites: o jogador fica de pé (chão a 0) nesses pontos
	for ponto in [["spawn T", S.SPAWN_T], ["spawn CT", S.SPAWN_CT], ["site B", Vector3(46.0, 0.0, 39.0)],
			["site A", Vector3(-40.0, 0.0, -34.0)], ["centro do meio", Vector3(0.0, 0.0, -2.0)]]:
		jog.global_position = ponto[1] + Vector3(0.0, 0.5, 0.0)
		jog.velocity = Vector3.ZERO
		for i in 90:
			await physics_frame
		_check("de pé no %s" % ponto[0], jog.is_on_floor() and absf(jog.global_position.y) < 0.05,
			"y=%.3f" % jog.global_position.y)

	# paredes: um raio do spawn T para o sul, para fora do mapa, bate numa parede
	var espaco := jog.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(S.SPAWN_T + Vector3(0, 1.5, 0), S.SPAWN_T + Vector3(0, 1.5, 80))
	q.exclude = [jog.get_rid()]
	var hit := espaco.intersect_ray(q)
	_check("parede bloqueia o caminho para fora do mapa (sul)", not hit.is_empty(), "colisor=%s" % (str(hit.collider.name) if not hit.is_empty() else "-"))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)


func _acha(no: Node, nome: String) -> MeshInstance3D:
	for n in no.find_children("*", "MeshInstance3D", true, false):
		if n.name == nome:
			return n
	return null
