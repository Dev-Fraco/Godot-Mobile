class_name ComboioEstrada
extends RefCounted
## Estrada de asfalto plana que liga a base A à base B. O traçado é uma poligonal (não uma reta) para contornar a cidade
## abandonada, que fica a 21 m da reta entre as bases, e para cruzar a passagem coberta (z = 220) fora do seu trecho.
## O relevo é aplanado em 14 m (a altura das bases) numa faixa de 8 m. Fora dela, o terreno só pode subir ou descer
## DECLIVE_TALUDE metros por metro de afastamento da pista (um talude de ~31°), então um morro ao lado da estrada é
## cortado, e não vira um paredão. A estrada
## é só o visual: o relevo é nivelado por ComboioTerrenoGerador, e a superfície fica em ALTURA + 0,03 m.

const PONTOS := [Vector2(96.0, 96.0), Vector2(110.0, 260.0), Vector2(300.0, 400.0), Vector2(416.0, 416.0)]
const ALTURA := 14.0                 # altura plana da estrada (m), igual às bases
const METADE_LARGURA := 4.0          # 8 m de asfalto
const DECLIVE_TALUDE := 0.6          # declive máximo do talude ao lado da pista (m de altura por m de distância)
const ACOSTAMENTO := 30.0            # m de cada lado da pista em que a vegetação não nasce
const TRACO_TAM := 4.0               # tamanho de cada traço branco no centro (m)
const TRACO_PASSO := 9.0             # distância entre os traços (m)

const _COR_ASFALTO := Color(0.13, 0.13, 0.14)
const _COR_TRACO := Color(0.92, 0.92, 0.88)


## Distância (m) de um ponto (x, z) até a poligonal da estrada.
static func distancia(p: Vector2) -> float:
	var melhor := INF
	for i in range(PONTOS.size() - 1):
		melhor = minf(melhor, _distancia_ao_segmento(p, PONTOS[i], PONTOS[i + 1]))
	return melhor


## Limita a altura do terreno (h, em m) no ponto p: dentro da pista ela é exatamente ALTURA; fora, pode se afastar de
## ALTURA no máximo DECLIVE_TALUDE por metro de distância da pista. Terreno natural mais baixo ou mais alto que isso é
## cortado (ou aterrado) até o talude. Não mexe em nada que já esteja dentro desse cone.
static func limitar_relevo(h: float, p: Vector2) -> float:
	var folga := DECLIVE_TALUDE * maxf(0.0, distancia(p) - METADE_LARGURA)
	return clampf(h, ALTURA - folga, ALTURA + folga)


## Peso do asfalto na textura do terreno (1 na pista, cai em 1,5 m na beira).
static func peso_asfalto(p: Vector2) -> float:
	return 1.0 - smoothstep(METADE_LARGURA, METADE_LARGURA + 1.5, distancia(p))


## Verdadeiro se o ponto está a menos de `raio` metros do eixo da estrada.
static func perto(p: Vector2, raio: float) -> bool:
	return distancia(p) < raio


## Comprimento total do traçado (m).
static func comprimento() -> float:
	var total := 0.0
	for i in range(PONTOS.size() - 1):
		total += PONTOS[i].distance_to(PONTOS[i + 1])
	return total


## Nó com a malha da estrada: o asfalto e os traços brancos do centro (sem traço dentro das bases).
static func construir() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Estrada"
	var asfalto := MeshInstance3D.new()
	asfalto.name = "Asfalto"
	asfalto.mesh = _malha_asfalto()
	asfalto.material_override = _material(_COR_ASFALTO, 0.92)
	raiz.add_child(asfalto)
	var tracos := MeshInstance3D.new()
	tracos.name = "Tracos"
	tracos.mesh = _malha_tracos()
	tracos.material_override = _material(_COR_TRACO, 0.8)
	raiz.add_child(tracos)
	return raiz


static func _distancia_ao_segmento(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _malha_asfalto() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(PONTOS.size() - 1):
		var a: Vector2 = PONTOS[i]
		var b: Vector2 = PONTOS[i + 1]
		var lado := (b - a).normalized().orthogonal() * METADE_LARGURA
		_quad(st, a - lado, a + lado, b + lado, b - lado, ALTURA + 0.03)
	return st.commit()


static func _malha_tracos() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(PONTOS.size() - 1):
		var a: Vector2 = PONTOS[i]
		var b: Vector2 = PONTOS[i + 1]
		var direcao := (b - a).normalized()
		var lado := direcao.orthogonal() * 0.15
		var comp := a.distance_to(b)
		var s := TRACO_PASSO * 0.5
		while s + TRACO_TAM * 0.5 < comp:
			var c := a + direcao * s
			# sem traço dentro das bases, onde a estrada é um pátio
			if c.distance_to(PONTOS[0]) > 50.0 and c.distance_to(PONTOS[PONTOS.size() - 1]) > 50.0:
				var p0 := c - direcao * TRACO_TAM * 0.5
				var p1 := c + direcao * TRACO_TAM * 0.5
				_quad(st, p0 - lado, p0 + lado, p1 + lado, p1 - lado, ALTURA + 0.05)
			s += TRACO_PASSO
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float) -> void:
	var up := Vector3.UP
	var va := Vector3(a.x, y, a.y)
	var vb := Vector3(b.x, y, b.y)
	var vc := Vector3(c.x, y, c.y)
	var vd := Vector3(d.x, y, d.y)
	for v in [va, vb, vc, va, vc, vd]:
		st.set_normal(up)
		st.add_vertex(v)


static func _material(cor: Color, rugosidade: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	m.cull_mode = BaseMaterial3D.CULL_DISABLED    # a faixa é visível de cima e de baixo, independente da ordem dos vértices
	return m
