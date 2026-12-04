class_name ComboioQualidade
extends RefCounted
## Gráficos do Comboio Fantasma, em três níveis (Configurações > Gráficos):
##   Baixo: o jogo como era. Texturas procedurais do terreno, pedras e toras em esfera e cilindro, sem shader extra.
##   Médio: texturas PBR reais (CC0, 512 px), gramado e rochas CC0 no lugar das pedras e toras, shader padrão do HTerrain.
##          Sem shader extra e sem sombra da vegetação, para o FPS ficar estável.
##   Ultra: texturas PBR de 1024 px, shader próprio do terreno (chão molhado e pedra destacada), gramado e rochas mais
##          densos e sombra da vegetação. Pesado de propósito: prioriza qualidade, não desempenho.
## Não há SSR nem ray tracing: o projeto usa o renderizador mobile, que não tem SSR, e o Godot 4.6 não tem ray tracing.
## O chão molhado do Ultra é um shader (poças lisas e escuras), não reflexo de tela.
## O nível é lido ao montar a partida: trocar nas configurações vale na próxima partida.

enum Nivel { BAIXO, MEDIO, ULTRA }

const NOMES := ["Baixo", "Médio", "Ultra"]
## Lado das texturas de solo em pixels (0 = procedural, como era).
const TEXTURA_PX := [0, 512, 1024]
## Gramado: tufos por m² de solo de grama, e distância (m) em que ele some. O corte é por setor de 64 m.
const GRAMA_DENSIDADE := [0.0, 0.10, 0.20]
const GRAMA_ALCANCE := [0.0, 55.0, 110.0]
## Rochas nas montanhas: por m² de solo de rocha, e distância de corte (m).
const ROCHA_DENSIDADE := [0.0, 0.005, 0.010]
const ROCHA_ALCANCE := [0.0, 160.0, 260.0]
## Pedras e toras viram modelos CC0 (rocha e toco). No Baixo continuam esferas e cilindros.
const MODELOS_REAIS := [false, true, true]
## Sombra da vegetação. O Baixo mantém como era (ligada). O Médio desliga, para o FPS. O Ultra liga.
const SOMBRA_VEGETACAO := [true, false, true]
## Shader próprio do terreno (só o Ultra). O Médio usa o shader padrão do HTerrain.
const SHADER_PROPRIO := [false, false, true]
## Quanto do chão fica molhado no Ultra (0 a 1).
const MOLHADO := [0.0, 0.0, 0.8]


## Configuração de um nível, como dicionário. Os testes e o cenário leem daqui.
static func config(nivel: int) -> Dictionary:
	var i := clampi(nivel, 0, NOMES.size() - 1)
	return {
		"nivel": i,
		"nome": NOMES[i],
		"textura_px": TEXTURA_PX[i],
		"grama_densidade": GRAMA_DENSIDADE[i],
		"grama_alcance": GRAMA_ALCANCE[i],
		"rocha_densidade": ROCHA_DENSIDADE[i],
		"rocha_alcance": ROCHA_ALCANCE[i],
		"modelos_reais": MODELOS_REAIS[i],
		"sombra_vegetacao": SOMBRA_VEGETACAO[i],
		"shader_proprio": SHADER_PROPRIO[i],
		"molhado": MOLHADO[i],
	}


## Nível sugerido na primeira abertura: Médio em aparelhos com 4 núcleos ou mais, senão Baixo.
static func nivel_inicial() -> int:
	return Nivel.MEDIO if OS.get_processor_count() >= 4 else Nivel.BAIXO


## Aplica a parte do nível que muda objetos já montados: a sombra da vegetação e do gramado.
## A textura, o shader e a escolha dos modelos são feitos ao montar o cenário (ver ComboioCenario.construir).
static func aplicar(cen: ComboioCenario, nivel: int, _viewport: Viewport = null) -> void:
	var cfg := config(nivel)
	var sombra := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cfg.sombra_vegetacao else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mmi in cen.find_children("*", "MultiMeshInstance3D", true, false):
		var m := mmi as MultiMeshInstance3D
		if m.name.begins_with("Grama"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # folhas finas não projetam sombra
		else:
			m.cast_shadow = sombra
	for a in cen.vegetacao.arvores:
		(a.get_node("Modelo") as MeshInstance3D).cast_shadow = sombra


## Instâncias visíveis agora (vegetação, gramado e rochas), somadas por MultiMesh.
static func instancias_visiveis(cen: ComboioCenario) -> int:
	var n := 0
	for mmi in cen.find_children("*", "MultiMeshInstance3D", true, false):
		n += _visiveis(mmi as MultiMeshInstance3D)
	for a in cen.vegetacao.arvores:
		if a.visible:
			n += 1
	return n


## Triângulos visíveis agora: triângulos do modelo de cada MultiMesh vezes as instâncias visíveis, e as árvores.
static func triangulos_visiveis(cen: ComboioCenario) -> int:
	var total := 0
	for mmi in cen.find_children("*", "MultiMeshInstance3D", true, false):
		var m := mmi as MultiMeshInstance3D
		total += _triangulos_do_modelo(m.multimesh.mesh) * _visiveis(m)
	for k in cen.vegetacao.arvores.size():
		if cen.vegetacao.arvores[k].visible:
			total += cen.vegetacao.triangulos_arvore[k]
	return total


static func _visiveis(mmi: MultiMeshInstance3D) -> int:
	var mm := mmi.multimesh
	return mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count


static func _triangulos_do_modelo(malha: Mesh) -> int:
	if malha == null:
		return 0
	var tri := 0
	for s in malha.get_surface_count():
		var arrays := malha.surface_get_arrays(s)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.size() > 0:
			tri += indices.size() / 3
		else:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			tri += verts.size() / 3
	return tri
