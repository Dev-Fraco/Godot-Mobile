extends SceneTree
## Teste (headless) das árvores realistas do Comboio Fantasma: cada árvore tem tronco com colisão que bloqueia um raio,
## folhas e galhos com o material de vento, e o corte de qualidade mostra e esconde árvores. Rodar:
## godot --headless --path . -s res://tests/comboio_vegetacao_realista_test.gd

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cen := ComboioCenario.new()
	cen.construir(1234, true)
	root.add_child(cen)
	await process_frame
	await physics_frame

	var veg := cen.vegetacao
	var n := veg.arvores.size()
	_check("árvores realistas: ao menos 200", n >= 200, "árvores=%d" % n)
	_check("uma contagem de triângulos por árvore", veg.triangulos_arvore.size() == n,
		"%d/%d" % [veg.triangulos_arvore.size(), n])

	var sem_tronco := 0
	var sem_vento := 0
	for raiz in veg.arvores:
		var corpo := raiz.get_node_or_null("Tronco") as StaticBody3D
		if corpo == null or corpo.get_child_count() == 0 or not (corpo.get_child(0) is CollisionShape3D):
			sem_tronco += 1
		var modelo := raiz.get_node_or_null("Modelo") as MeshInstance3D
		var com_vento := 0
		if modelo != null:
			for s in modelo.mesh.get_surface_count():
				if modelo.get_surface_override_material(s) is ShaderMaterial:
					com_vento += 1
		if com_vento != 2:
			sem_vento += 1
	_check("cada árvore tem tronco com colisão", sem_tronco == 0, "sem colisão=%d" % sem_tronco)
	_check("cada árvore tem folhas e galhos com o material de vento (2 superfícies)", sem_vento == 0,
		"fora do padrão=%d" % sem_vento)

	# colisão de verdade: um raio horizontal na altura do peito, indo até o centro do tronco, bate no tronco
	var raiz: Node3D = veg.arvores[0]
	var base := raiz.global_position
	var consulta := PhysicsRayQueryParameters3D.create(base + Vector3(2.5, 1.0, 0.0), base + Vector3(0.0, 1.0, 0.0))
	var acerto := root.get_world_3d().direct_space_state.intersect_ray(consulta)
	var tronco := raiz.get_node("Tronco") as StaticBody3D
	_check("o tronco bloqueia um raio (colisão ativa)", not acerto.is_empty() and acerto.get("collider") == tronco,
		"acertou=%s" % str(acerto.get("collider", null) != null))

	# qualidade: o nível Baixo esconde parte das árvores, o Ultra mostra todas
	ComboioQualidade.aplicar(cen, ComboioQualidade.Nivel.BAIXO, root)
	var visiveis_baixo := 0
	for a in veg.arvores:
		if a.visible:
			visiveis_baixo += 1
	var tri_baixo := ComboioQualidade.triangulos_visiveis(cen)
	ComboioQualidade.aplicar(cen, ComboioQualidade.Nivel.ULTRA, root)
	var visiveis_ultra := 0
	for a in veg.arvores:
		if a.visible:
			visiveis_ultra += 1
	var tri_ultra := ComboioQualidade.triangulos_visiveis(cen)
	_check("qualidade Baixo mostra menos árvores que o Ultra", visiveis_baixo < visiveis_ultra,
		"baixo=%d ultra=%d" % [visiveis_baixo, visiveis_ultra])
	_check("qualidade Ultra mostra todas as árvores", visiveis_ultra == n, "%d/%d" % [visiveis_ultra, n])
	_check("triângulos sobem do Baixo ao Ultra", tri_baixo < tri_ultra, "baixo=%d ultra=%d" % [tri_baixo, tri_ultra])

	print("TODOS OS TESTES DA VEGETAÇÃO REALISTA PASSARAM" if _failed == 0 else "FALHAS: %d" % _failed)
	quit(0 if _failed == 0 else 1)
