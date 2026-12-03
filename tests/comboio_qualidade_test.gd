extends SceneTree
## Teste (headless) dos níveis de qualidade do Comboio Fantasma: vegetação mostrada, triângulos, sombra e escala de
## resolução mudam do Baixo ao Ultra, e voltar ao Ultra mostra tudo. Rodar: godot --headless --path . -s res://tests/comboio_qualidade_test.gd

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _primeiro_mmi(cen: ComboioCenario) -> MultiMeshInstance3D:
	for no in cen.vegetacao.get_children():
		if no is MultiMeshInstance3D:
			return no as MultiMeshInstance3D
	return null


func _run() -> void:
	await process_frame
	var cen := ComboioCenario.new()
	cen.construir(1234, true)
	root.add_child(cen)
	await process_frame
	await physics_frame

	var total := ComboioQualidade.instancias_visiveis(cen)
	var instancias: Array = []
	var triangulos: Array = []
	var sombras: Array = []
	var escalas: Array = []
	for n in ComboioQualidade.NOMES.size():
		ComboioQualidade.aplicar(cen, n, root)
		instancias.append(ComboioQualidade.instancias_visiveis(cen))
		triangulos.append(ComboioQualidade.triangulos_visiveis(cen))
		sombras.append(_primeiro_mmi(cen).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		escalas.append(root.scaling_3d_scale)

	_check("qualidade: Baixo < Médio < Alto em vegetação visível",
		instancias[0] < instancias[1] and instancias[1] < instancias[2], str(instancias))
	_check("qualidade: Alto e Ultra mostram toda a vegetação (%d instâncias)" % total,
		instancias[2] == total and instancias[3] == total, str(instancias))
	_check("qualidade: triângulos crescem do Baixo ao Alto",
		triangulos[0] < triangulos[1] and triangulos[1] < triangulos[2], str(triangulos))
	_check("qualidade: sombra da vegetação só no Alto e no Ultra",
		sombras == [false, false, true, true], str(sombras))
	_check("qualidade: escala de resolução 3D cresce do Baixo ao Ultra",
		is_equal_approx(escalas[0], 0.75) and is_equal_approx(escalas[3], 1.0) and escalas[0] < escalas[1], str(escalas))
	ComboioQualidade.aplicar(cen, ComboioQualidade.Nivel.ULTRA, root)
	_check("qualidade: voltar ao Ultra mostra tudo de novo",
		ComboioQualidade.instancias_visiveis(cen) == total)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DE QUALIDADE PASSARAM")
	quit(1 if _failed > 0 else 0)
