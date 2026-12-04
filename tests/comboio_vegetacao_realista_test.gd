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


## Maior distância, no plano, dos vértices de madeira (tronco e galhos; folhas e galhos finos ficam de fora).
func _raio_madeira(malha: Mesh) -> float:
	var maior := 0.0
	for s in malha.get_surface_count():
		var mat: Material = malha.surface_get_material(s)
		if mat != null and (mat.resource_name.ends_with("_leaves") or mat.resource_name.ends_with("_twigs")):
			continue
		for v in malha.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			maior = maxf(maior, Vector2(v.x, v.z).length())
	return maior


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

	# qualidade: as árvores são as mesmas em todos os níveis (Baixo é o jogo de antes). Médio e Ultra só trocam o chão,
	# o gramado e as pedras e toras (ver comboio_graficos_test)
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
	_check("qualidade Baixo mostra todas as árvores, como antes", visiveis_baixo == n, "%d/%d" % [visiveis_baixo, n])
	_check("qualidade Ultra mostra todas as árvores", visiveis_ultra == n, "%d/%d" % [visiveis_ultra, n])
	_check("triângulos das árvores iguais no Baixo e no Ultra", tri_baixo == tri_ultra, "baixo=%d ultra=%d" % [tri_baixo, tri_ultra])

	# madeira mais grossa: o tronco e os galhos ficam FATOR_MADEIRA vezes mais largos que no modelo original
	var v0: int = veg._arv_v[0]
	var original := ComboioVegetacao._instanciar_variante(load(ComboioVegetacao.CENA_ARVORE) as PackedScene, v0)
	var raio_orig := _raio_madeira(original.mesh)
	var raio_novo := _raio_madeira((raiz.get_node("Modelo") as MeshInstance3D).mesh)
	_check("madeira 1,5x mais grossa que no modelo original",
		raio_orig > 0.0 and absf(raio_novo / raio_orig - ComboioVegetacao.FATOR_MADEIRA) < 0.01,
		"original=%.3f novo=%.3f" % [raio_orig, raio_novo])
	original.free()
	_check("colisão do tronco acompanha a madeira (0,24 m)", absf(ComboioVegetacao.RAIO_TRONCO - 0.24) < 0.001,
		str(ComboioVegetacao.RAIO_TRONCO))

	# arbustos reais: malhas dos modelos CC0 (não esferas), e a contagem bate com as instâncias
	var arbustos := 0
	var nos_arbustos := 0
	var malhas_ok := true
	for no in veg.get_children():
		if no is MultiMeshInstance3D and String(no.name).begins_with("Arbustos"):
			nos_arbustos += 1
			var mm := (no as MultiMeshInstance3D).multimesh
			arbustos += mm.instance_count
			if mm.mesh == null or mm.mesh is SphereMesh or mm.mesh.get_surface_count() < 1:
				malhas_ok = false
	_check("arbustos reais: malhas dos modelos CC0, não esferas", malhas_ok and arbustos > 0 and nos_arbustos >= 2,
		"nós=%d arbustos=%d" % [nos_arbustos, arbustos])
	_check("contagem de arbustos igual ao total de instâncias", veg.contagem["Arbustos"] == arbustos,
		"%d/%d" % [veg.contagem["Arbustos"], arbustos])

	# toque: o personagem e o carro derrubam a árvore; o drone encostando não
	var tocada: Node3D = veg.arvores[1]
	var area := tocada.get_node("Toque") as Area3D
	_check("cada árvore tem área de toque ativa", area != null and area.monitoring)
	var drone := ComboioDrone.new()
	veg._ao_tocar(drone, tocada)
	drone.free()
	_check("o drone encostando não derruba a árvore", not tocada.has_meta("caida"))
	var personagem := CharacterBody3D.new()
	root.add_child(personagem)
	personagem.global_position = tocada.global_position + Vector3(-2.0, 0.0, 0.0)
	veg._ao_tocar(personagem, tocada)
	personagem.queue_free()
	_check("o personagem encostando derruba a árvore", tocada.has_meta("caida"))
	await create_timer(2.5).timeout
	_check("a árvore caída some", not tocada.visible)
	var colisao := (tocada.get_node("Tronco") as StaticBody3D).get_child(0) as CollisionShape3D
	_check("o tronco caído não bloqueia mais", colisao.disabled)
	ComboioQualidade.aplicar(cen, ComboioQualidade.Nivel.ULTRA, root)
	_check("a qualidade não faz a árvore caída reaparecer", not tocada.visible)

	# física de verdade: um corpo na camada do personagem (2), dentro do tronco, derruba a árvore
	var fisica_arv: Node3D = veg.arvores[2]
	var corpo_fisico := CharacterBody3D.new()
	corpo_fisico.collision_layer = 2
	corpo_fisico.collision_mask = 1
	var forma_corpo := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.35
	capsula.height = 1.8
	forma_corpo.shape = capsula
	corpo_fisico.add_child(forma_corpo)
	root.add_child(corpo_fisico)
	corpo_fisico.global_position = fisica_arv.global_position + Vector3(0.0, 1.0, 0.0)
	await create_timer(0.4).timeout
	_check("o personagem (física, camada 2) derruba a árvore ao encostar no tronco", fisica_arv.has_meta("caida"))
	corpo_fisico.queue_free()

	print("TODOS OS TESTES DA VEGETAÇÃO REALISTA PASSARAM" if _failed == 0 else "FALHAS: %d" % _failed)
	quit(0 if _failed == 0 else 1)
