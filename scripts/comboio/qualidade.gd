class_name ComboioQualidade
extends RefCounted
## Níveis de qualidade do Comboio Fantasma: Baixo, Médio, Alto e Ultra. Cada nível diz quanta vegetação aparece, se a
## vegetação faz sombra e a escala de resolução 3D. Os valores são de partida, não medidos em aparelho: a medição real
## (etapa 10) é que deve ajustá-los. Não feito: lados dos modelos por nível; corte de vegetação por distância (a vegetação
## é um MultiMesh por tipo que cobre o mapa, e o corte por distância usa a origem do nó, então precisaria de blocos por
## setor); ligação com a tela de configurações.

enum Nivel { BAIXO, MEDIO, ALTO, ULTRA }

const NOMES := ["Baixo", "Médio", "Alto", "Ultra"]
const FRACAO_VEGETACAO := [0.4, 0.7, 1.0, 1.0]
const SOMBRAS := [false, false, true, true]
const ESCALA_RENDER := [0.75, 0.85, 1.0, 1.0]


## Aplica o nível: mostra só a fração da vegetação do nível (as primeiras instâncias de cada tipo), liga ou desliga a
## sombra da vegetação e põe a escala de resolução 3D no viewport. Trocar de nível de novo refaz o quadro.
static func aplicar(cen: ComboioCenario, nivel: int, viewport: Viewport) -> void:
	var i := clampi(nivel, 0, NOMES.size() - 1)
	for no in cen.vegetacao.get_children():
		if no is MultiMeshInstance3D:
			var mmi := no as MultiMeshInstance3D
			mmi.multimesh.visible_instance_count = int(ceil(mmi.multimesh.instance_count * FRACAO_VEGETACAO[i]))
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if SOMBRAS[i] \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# árvores realistas: as primeiras da lista ficam visíveis (o colisor fica, o corte é só visual)
	var arvores := cen.vegetacao.arvores
	var mostrar := ceili(arvores.size() * FRACAO_VEGETACAO[i])
	for k in arvores.size():
		arvores[k].visible = k < mostrar and not arvores[k].has_meta("caida")
		(arvores[k].get_node("Modelo") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if SOMBRAS[i] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if viewport != null:
		viewport.scaling_3d_scale = ESCALA_RENDER[i]


## Instâncias de vegetação visíveis agora, somadas por tipo.
static func instancias_visiveis(cen: ComboioCenario) -> int:
	var n := 0
	for no in cen.vegetacao.get_children():
		if no is MultiMeshInstance3D:
			n += _visiveis(no as MultiMeshInstance3D)
	for a in cen.vegetacao.arvores:
		if a.visible:
			n += 1
	return n


## Triângulos da vegetação visível agora: triângulos do modelo de cada tipo vezes as instâncias visíveis.
static func triangulos_visiveis(cen: ComboioCenario) -> int:
	var total := 0
	for no in cen.vegetacao.get_children():
		if no is MultiMeshInstance3D:
			var mmi := no as MultiMeshInstance3D
			total += _triangulos_do_modelo(mmi.multimesh.mesh) * _visiveis(mmi)
	for k in cen.vegetacao.arvores.size():
		if cen.vegetacao.arvores[k].visible:
			total += cen.vegetacao.triangulos_arvore[k]
	return total


static func _visiveis(mmi: MultiMeshInstance3D) -> int:
	var mm := mmi.multimesh
	return mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count


static func _triangulos_do_modelo(malha: Mesh) -> int:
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
