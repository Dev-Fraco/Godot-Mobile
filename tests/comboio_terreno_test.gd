extends SceneTree
## Teste (headless) do relevo do Comboio Fantasma: grade 8 x 8 de setores de 64 m, montanhas nas bordas, platôs planos nas
## bases, rio com leito mais baixo, quatro materiais com presença real, texturas PBR em todos os slots e colisão física
## que bate com a altura gerada.
## Rodar: godot --headless --path . -s res://tests/comboio_terreno_test.gd

const G = preload("res://scripts/comboio/terreno_gerador.gd")

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Desvio-padrão de um canal (0 = R, 1 = G, 2 = B, 3 = A) de uma imagem, amostrado a cada 2 pixels.
## Zero significa uma cor lisa; valores maiores indicam variação real.
func _desvio_canal(im: Image, canal: int) -> float:
	var n := 0
	var soma := 0.0
	var soma2 := 0.0
	for y in range(0, im.get_height(), 2):
		for x in range(0, im.get_width(), 2):
			var c: Color = im.get_pixel(x, y)
			var v: float = [c.r, c.g, c.b, c.a][canal]
			soma += v
			soma2 += v * v
			n += 1
	var media := soma / n
	return sqrt(maxf(soma2 / n - media * media, 0.0))


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var terreno := ComboioTerreno.new(1234)
	terreno.construir(true)
	var t_construir := Time.get_ticks_msec() - t0
	root.add_child(terreno)
	await process_frame
	await physics_frame
	var g: ComboioTerrenoGerador = terreno.gerador

	# 1) escala e grade
	_check("mapa de 512 m em 8 x 8 setores de 64 m",
		G.TAM == 512.0 and G.SETORES == 8 and G.TAM_SETOR == 64.0 and G.RES == 513)
	_check("setor_de mapeia cantos e um ponto interno",
		G.setor_de(1.0, 1.0) == Vector2i(0, 0) and G.setor_de(511.0, 511.0) == Vector2i(7, 7) and G.setor_de(256.0, 130.0) == Vector2i(4, 2))

	# 2) relevo: amostragem em grade de 16 m
	var minh := 1e9
	var maxh := -1e9
	var soma := 0.0
	var soma2 := 0.0
	var n := 0
	var soma_borda := 0.0
	var n_borda := 0
	var soma_interior := 0.0
	var n_interior := 0
	for ix in range(0, 513, 16):
		for iz in range(0, 513, 16):
			var h: float = g.altura(float(ix), float(iz))
			minh = minf(minh, h)
			maxh = maxf(maxh, h)
			soma += h
			soma2 += h * h
			n += 1
			var u: float = float(ix) / G.TAM
			var v: float = float(iz) / G.TAM
			var borda: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			if borda < 0.05:
				soma_borda += h
				n_borda += 1
			elif borda > 0.3:
				soma_interior += h
				n_interior += 1
	var media := soma / n
	var desvio := sqrt(maxf(soma2 / n - media * media, 0.0))
	_check("relevo: amplitude maior que 60 m", maxh - minh > 60.0, "min=%.1f max=%.1f m" % [minh, maxh])
	_check("relevo: desvio-padrão acima de 10 m (nada plano e repetido)", desvio > 10.0, "desvio=%.1f m" % desvio)
	var media_borda := soma_borda / maxi(n_borda, 1)
	var media_interior := soma_interior / maxi(n_interior, 1)
	_check("montanhas: a borda é mais de 25 m mais alta que o interior",
		media_borda - media_interior > 25.0, "borda=%.1f interior=%.1f m" % [media_borda, media_interior])

	# 3) platôs planos nas bases (dentro de 1 m da altura de base)
	var da: float = terreno.altura_em(G.BASE_A.x, G.BASE_A.y)
	var db: float = terreno.altura_em(G.BASE_B.x, G.BASE_B.y)
	_check("base A plana: altura dentro de 1 m da base", absf(da - G.ALTURA_BASE) < 1.0, "h=%.2f" % da)
	_check("base B plana: altura dentro de 1 m da base", absf(db - G.ALTURA_BASE) < 1.0, "h=%.2f" % db)

	# 4) rio: o leito é mais baixo que os lados, na média ao longo do vale
	var soma_leito := 0.0
	var soma_lado := 0.0
	var k := 0
	for z in range(150, 362, 4):
		var centro: float = 256.0 + 40.0 * sin(float(z) / 70.0)
		soma_leito += g.altura(centro, float(z))
		soma_lado += 0.5 * (g.altura(centro - 40.0, float(z)) + g.altura(centro + 40.0, float(z)))
		k += 1
	var diferenca := (soma_lado - soma_leito) / k
	_check("rio: o leito fica mais de 2 m abaixo dos lados (média do vale)", diferenca > 2.0, "diferença=%.2f m" % diferenca)

	# 5) materiais: cada um precisa cobrir uma parte real do mapa (não é uma textura só)
	var img_s: Image = terreno.dados.get_image(HTerrainData.CHANNEL_SPLAT)
	var cob := [0, 0, 0, 0]
	var total := 0
	for py in range(0, 513, 4):
		for px in range(0, 513, 4):
			var c: Color = img_s.get_pixel(px, py)
			var w := [c.r, c.g, c.b, c.a]
			var best := 0
			for s in 4:
				if w[s] > w[best]:
					best = s
			cob[best] += 1
			total += 1
	var fr := [cob[0] / float(total), cob[1] / float(total), cob[2] / float(total), cob[3] / float(total)]
	var todos_presentes := true
	for s in 4:
		if fr[s] < 0.03:
			todos_presentes = false
	_check("materiais: cada um cobre pelo menos 3% do mapa", todos_presentes,
		"grama=%.2f rocha=%.2f terra=%.2f asfalto=%.2f" % [fr[0], fr[1], fr[2], fr[3]])

	# 6) texturas PBR: albedo+altura e normal+rugosidade em todos os slots
	var ts: HTerrainTextureSet = terreno.terreno.get_texture_set()
	var pbr_ok := true
	for s in 4:
		if ts.get_texture(s, HTerrainTextureSet.TYPE_ALBEDO_BUMP) == null or ts.get_texture(s, HTerrainTextureSet.TYPE_NORMAL_ROUGHNESS) == null:
			pbr_ok = false
	_check("texturas PBR: 4 materiais com albedo+altura e normal+rugosidade", pbr_ok and ts.get_slots_count() == 4,
		"slots=%d" % ts.get_slots_count())
	# conteúdo real: cada textura tem variação (não é uma cor lisa) e o normal map não é plano
	var conteudo_ok := true
	var variacoes := []
	for s in 4:
		var im_alb: Image = ts.get_texture(s, HTerrainTextureSet.TYPE_ALBEDO_BUMP).get_image()
		var im_nor: Image = ts.get_texture(s, HTerrainTextureSet.TYPE_NORMAL_ROUGHNESS).get_image()
		var desvio_alb := _desvio_canal(im_alb, 0)
		var desvio_nor := _desvio_canal(im_nor, 0)
		variacoes.append("%.3f/%.3f" % [desvio_alb, desvio_nor])
		if desvio_alb < 0.01 or desvio_nor < 0.01:
			conteudo_ok = false
	_check("texturas com conteúdo: albedo e normal variam em cada material", conteudo_ok,
		"desvio albedo/normal por material=%s" % str(variacoes))

	# 7) colisão física: um raio de cima acerta o terreno na altura gerada
	# A malha do HTerrain é triangulada entre pixels de 1 m. Por isso a colisão é comparada com os dados do próprio terreno
	# (o que a malha usa). A diferença para a função analítica é medida à parte e reportada, não escondida.
	var espaco := terreno.terreno.get_world_3d().direct_space_state
	var acertos := 0
	var erros_dados := PackedFloat32Array()
	var erro_analitico := 0.0
	for i in 40:
		var x: float = 12.37 + fmod(float(i) * 11.9, 488.0)
		var z: float = 9.61 + fmod(float(i) * 23.7, 494.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 300.0, z), Vector3(x, -50.0, z), 1)
		var hit := espaco.intersect_ray(q)
		if not hit.is_empty():
			acertos += 1
			erros_dados.append(absf(hit.position.y - terreno.altura_em(x, z)))
			erro_analitico = maxf(erro_analitico, absf(hit.position.y - g.altura(x, z)))
	erros_dados.sort()
	var mediana: float = erros_dados[erros_dados.size() / 2] if erros_dados.size() > 0 else 99.0
	var maximo_dados: float = erros_dados[erros_dados.size() - 1] if erros_dados.size() > 0 else 99.0
	_check("colisão: raio físico acerta o terreno nos 40 pontos", acertos == 40, "acertos=%d/40" % acertos)
	_check("colisão: altura física bate com os dados do terreno (mediana < 0,05 m, máximo < 0,5 m)",
		mediana < 0.05 and maximo_dados < 0.5, "mediana=%.3f m máximo=%.3f m" % [mediana, maximo_dados])
	print("colisão vs função analítica: erro máximo=%.2f m (triangulação entre pixels em cristas íngremes)" % erro_analitico)

	print("tempo: gerar dados + texturas + colisão = %d ms (medido no headless; não é medida de celular)" % t_construir)
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DO RELEVO PASSARAM")
	quit(1 if _failed > 0 else 0)
