extends SceneTree
## Teste (headless) da estrada A-B do Comboio Fantasma: o traçado liga as duas bases, passa longe da cidade e cruza a
## passagem coberta fora do seu trecho, o relevo fica plano no asfalto e sobe em transição suave, não há árvore no
## acostamento e a malha tem asfalto e traços brancos sem traço dentro das bases.
## Rodar: godot --headless --path . -s res://tests/comboio_estrada_test.gd

const G = preload("res://scripts/comboio/terreno_gerador.gd")
const E = preload("res://scripts/comboio/estrada.gd")

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Pontos de amostragem ao longo do traçado: a cada `passo` metros, com deslocamentos laterais em `offsets`.
func _amostras(passo: float, offsets: Array) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for i in range(E.PONTOS.size() - 1):
		var a: Vector2 = E.PONTOS[i]
		var b: Vector2 = E.PONTOS[i + 1]
		var dir := (b - a).normalized()
		var lat := dir.orthogonal()
		var comp := a.distance_to(b)
		var s := 0.0
		while s <= comp:
			var c := a + dir * s
			for o in offsets:
				pts.append(c + lat * float(o))
			s += passo
	return pts


func _run() -> void:
	await process_frame
	var g := G.new(1234)

	# 1. traçado: começa e termina nas bases, e fica longe da cidade
	_check("traçado começa na base A", E.PONTOS[0].distance_to(G.BASE_A) < 0.01)
	_check("traçado termina na base B", E.PONTOS[E.PONTOS.size() - 1].distance_to(G.BASE_B) < 0.01)
	var comp := E.comprimento()
	_check("comprimento do traçado entre 480 e 560 m", comp > 480.0 and comp < 560.0, "%.1f m" % comp)
	var d_cidade := E.distancia(Vector2(G.CIDADE_CENTRO.x, G.CIDADE_CENTRO.y))
	_check("estrada passa fora da plataforma da cidade (até 1,3 × raio = 78 m, mais a pista)",
		d_cidade >= G.CIDADE_RAIO * 1.3 + E.METADE_LARGURA, "%.1f m" % d_cidade)

	# 2. passagem coberta: a estrada cruza o eixo z = TUNEL_Z a oeste do trecho coberto (x >= 116)
	var x_cruz := 0.0
	for k in range(0, 2001):
		var x := 80.0 + float(k) * 0.05
		if E.distancia(Vector2(x, G.TUNEL_Z)) < 0.5:
			x_cruz = x
			break
	_check("estrada cruza o eixo da passagem a oeste do trecho coberto", x_cruz > 0.0 and x_cruz < 116.0,
		"x=%.1f m" % x_cruz)
	_check("o trecho coberto (x 126..214, eixo z) não está sobre a pista",
		E.distancia(Vector2(170.0, G.TUNEL_Z)) > E.METADE_LARGURA)

	# 3. relevo: plano dentro da pista (14 m, altura das bases)
	var maior_desvio := 0.0
	var pontos_pista := 0
	for p in _amostras(3.0, [-3.5, -2.0, -0.5, 0.0, 0.5, 2.0, 3.5]):
		var h := g.altura(p.x, p.y)
		maior_desvio = maxf(maior_desvio, absf(h - E.ALTURA))
		pontos_pista += 1
	_check("relevo plano dentro da pista (desvio máximo < 0,05 m)", maior_desvio < 0.05,
		"%d pontos, desvio máximo %.4f m" % [pontos_pista, maior_desvio])

	# 4. transição: do nível da estrada até o terreno natural, sem degrau (declive máximo entre amostras de 0,5 m)
	var declive_max := 0.0
	var declive_longe := 0.0
	var h_ant := 0.0
	var ponto_declive := Vector2.ZERO
	for i in range(E.PONTOS.size() - 1):
		var a: Vector2 = E.PONTOS[i]
		var b: Vector2 = E.PONTOS[i + 1]
		var lat := (b - a).normalized().orthogonal()
		var comp_seg := a.distance_to(b)
		var s := 0.0
		while s <= comp_seg:
			var c := a + (b - a).normalized() * s
			for lado_v in [-1.0, 1.0]:
				var lado: float = lado_v
				var q0: Vector2 = c + lat * (lado * E.METADE_LARGURA)
				var h_prev: float = g.altura(q0.x, q0.y)
				for k in range(1, int(E.ACOSTAMENTO * 2.0) + 5):
					var off: float = E.METADE_LARGURA + float(k) * 0.5
					var q: Vector2 = c + lat * (lado * off)
					var h: float = g.altura(q.x, q.y)
					var declive := absf(h - h_prev) / 0.5
					if off <= E.METADE_LARGURA + 10.0:
						if declive > declive_max:
							declive_max = declive
							ponto_declive = q
					else:
						declive_longe = maxf(declive_longe, declive)
					h_prev = h
			s += 6.0
	_check("talude até 10 m da pista sem degrau (declive máximo < 1,0, ou seja ~45°)", declive_max < 1.0,
		"declive máximo %.2f em (%.0f, %.0f); além de 10 m, o terreno natural chega a %.2f (não controlado)"
		% [declive_max, ponto_declive.x, ponto_declive.y, declive_longe])

	# 5. vegetação: nenhum lugar onde a árvore poderia nascer fica sobre a pista ou no acostamento de 14 m
	var veg := ComboioVegetacao.new()
	var arvores_no_acostamento := 0
	var amostras := 0
	var raio_proibido: float = E.METADE_LARGURA + E.ACOSTAMENTO + 3.0
	var offsets: Array = []
	var d_off := 3.0
	while d_off < raio_proibido:
		offsets.append(d_off)
		offsets.append(-d_off)
		d_off += 3.0
	for p in _amostras(7.0, offsets):
		amostras += 1
		if veg._area_livre(p.x, p.y, g):
			arvores_no_acostamento += 1
	veg.free()
	_check("vegetação não nasce no acostamento da estrada", arvores_no_acostamento == 0,
		"%d de %d pontos livres" % [arvores_no_acostamento, amostras])

	# 6. malha: asfalto e traços; traço nenhum dentro de 47 m de uma base
	var raiz := E.construir()
	var asfalto := raiz.get_node("Asfalto") as MeshInstance3D
	var tracos := raiz.get_node("Tracos") as MeshInstance3D
	_check("malha do asfalto tem geometria", asfalto.mesh.get_surface_count() == 1)
	_check("traços brancos têm geometria", tracos.mesh.get_surface_count() == 1)
	var alt_asfalto := asfalto.mesh.get_aabb().position.y
	_check("asfalto fica acima do terreno plano (ALTURA + 0,03 m)", absf(alt_asfalto - (E.ALTURA + 0.03)) < 0.001,
		"y=%.3f" % alt_asfalto)
	var verts: PackedVector3Array = tracos.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var menor_base := INF
	for v in verts:
		var pv := Vector2(v.x, v.z)
		menor_base = minf(menor_base, minf(pv.distance_to(G.BASE_A), pv.distance_to(G.BASE_B)))
	_check("nenhum traço perto das bases (vértice mais perto a pelo menos 47 m)", menor_base >= 47.0,
		"menor distância %.1f m" % menor_base)
	raiz.free()

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DA ESTRADA PASSARAM")
	quit(1 if _failed > 0 else 0)
