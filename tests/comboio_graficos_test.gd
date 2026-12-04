extends SceneTree
## Teste (headless) do que cada nível de gráficos monta no Comboio Fantasma: texturas do terreno (procedurais no Baixo,
## PBR de 512 px no Médio, de 1024 px no Ultra), shader (padrão ou próprio), gramado e rochas CC0, pedras e toras, e a
## configuração salva em Settings. Rodar: godot --headless --path . -s res://tests/comboio_graficos_test.gd

const SETOR := 64.0

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _tamanho_textura(cen: ComboioCenario) -> Vector2:
	var t := cen.terreno.terreno.get_texture_set().get_texture(0, HTerrainTextureSet.TYPE_ALBEDO_BUMP)
	return t.get_size() if t != null else Vector2.ZERO


func _soma_instancias(cen: ComboioCenario, padrao: String) -> int:
	var n := 0
	for no in cen.find_children(padrao, "MultiMeshInstance3D", true, false):
		n += (no as MultiMeshInstance3D).multimesh.instance_count
	return n


func _run() -> void:
	await process_frame
	var resultados := {}

	# ---- Baixo: como era
	var baixo := ComboioCenario.new()
	baixo.construir(1234, true, ComboioQualidade.Nivel.BAIXO)
	root.add_child(baixo)
	await process_frame
	_check("Baixo: textura procedural de 128 px", _tamanho_textura(baixo) == Vector2(128, 128), str(_tamanho_textura(baixo)))
	_check("Baixo: shader padrão do HTerrain", baixo.terreno.terreno.get_shader_type() == "Classic4Lite",
		baixo.terreno.terreno.get_shader_type())
	_check("Baixo: nada de gramado nem rochas montado", baixo.gramado.contagem.grama == 0 and baixo.gramado.contagem.rochas == 0
		and baixo.gramado.contagem.pedras == 0 and baixo.gramado.contagem.tocos == 0 and _soma_instancias(baixo, "Grama*") == 0)
	_check("Baixo: pedras e toras continuam como esferas e cilindros (MultiMesh Pedras e Toras)",
		baixo.vegetacao.get_node_or_null("Pedras") != null and baixo.vegetacao.get_node_or_null("Toras") != null)
	baixo.queue_free()
	await process_frame

	# ---- Médio: texturas reais, gramado e rochas, sem shader próprio
	var medio := ComboioCenario.new()
	medio.construir(1234, true, ComboioQualidade.Nivel.MEDIO)
	root.add_child(medio)
	await process_frame
	_check("Médio: texturas PBR de 512 px", _tamanho_textura(medio) == Vector2(512, 512), str(_tamanho_textura(medio)))
	_check("Médio: 4 slots com albedo+altura e normal+rugosidade",
		medio.terreno.terreno.get_texture_set().get_slots_count() == 4
		and medio.terreno.terreno.get_texture_set().get_texture(3, HTerrainTextureSet.TYPE_NORMAL_ROUGHNESS) != null)
	_check("Médio: shader padrão (sem shader próprio), escala do terreno de 10 m",
		medio.terreno.terreno.get_shader_type() == "Classic4Lite" and is_equal_approx(float(medio.terreno.terreno.get_shader_param("u_ground_uv_scale")), 10.0),
		medio.terreno.terreno.get_shader_type())
	var g: ComboioGramado = medio.gramado
	_check("Médio: tufos de grama, rochas das montanhas, pedras e tocos montados",
		g.contagem.grama > 0 and g.contagem.rochas > 0 and g.contagem.pedras > 0 and g.contagem.tocos > 0, str(g.contagem))
	_check("Médio: os tufos montados batem com a contagem (um por instância)",
		_soma_instancias(medio, "Grama*") == g.contagem.grama, "%d x %d" % [_soma_instancias(medio, "Grama*"), g.contagem.grama])
	_check("Médio: pedras e toras de esfera e cilindro saíram (só modelos CC0)",
		medio.vegetacao.get_node_or_null("Pedras") == null and medio.vegetacao.get_node_or_null("Toras") == null)
	var alcance_ok := true
	var sombra_ok := true
	for no in medio.find_children("Grama*", "MultiMeshInstance3D", true, false):
		var m := no as MultiMeshInstance3D
		alcance_ok = alcance_ok and is_equal_approx(m.visibility_range_end, ComboioQualidade.GRAMA_ALCANCE[1])
		sombra_ok = sombra_ok and m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_check("Médio: o gramado some de longe (alcance de 55 m) e não faz sombra", alcance_ok and sombra_ok)
	var setor_ok := true
	for no in medio.find_children("Grama*", "MultiMeshInstance3D", true, false):
		var p := (no as Node3D).position
		setor_ok = setor_ok and is_equal_approx(fmod(p.x, SETOR), SETOR * 0.5) and is_equal_approx(fmod(p.z, SETOR), SETOR * 0.5)
	_check("Médio: cada setor de gramado tem a origem no centro (o corte por tela funciona)", setor_ok)
	resultados["medio"] = g.contagem.grama
	medio.queue_free()
	await process_frame

	# ---- Ultra: texturas de 1024 px, shader próprio, chão molhado, mais gramado
	var ultra := ComboioCenario.new()
	ultra.construir(1234, true, ComboioQualidade.Nivel.ULTRA)
	root.add_child(ultra)
	await process_frame
	_check("Ultra: texturas PBR de 1024 px", _tamanho_textura(ultra) == Vector2(1024, 1024), str(_tamanho_textura(ultra)))
	_check("Ultra: shader próprio do terreno (terreno_ultra.gdshader)", ultra.terreno.terreno.get_shader_type() == "Custom"
		and ultra.terreno.terreno.get_custom_shader() != null
		and ultra.terreno.terreno.get_custom_shader().resource_path.ends_with("terreno_ultra.gdshader"),
		ultra.terreno.terreno.get_shader_type())
	_check("Ultra: chão molhado ligado (u_molhado = 0,8)",
		is_equal_approx(float(ultra.terreno.terreno.get_shader_param("u_molhado")), 0.8))
	_check("Ultra: escala por slot (grama 8 m, rocha 12 m, terra 10 m, asfalto 10 m)",
		ultra.terreno.terreno.get_shader_param("u_ground_uv_scale_per_texture") == Vector4(8.0, 12.0, 10.0, 10.0))
	_check("Ultra: mais tufos de grama que o Médio", ultra.gramado.contagem.grama > resultados["medio"],
		"%d > %d" % [ultra.gramado.contagem.grama, resultados["medio"]])
	_check("Ultra: sombra da vegetação ligada", ultra.vegetacao.arvores[0].get_node("Modelo").cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var malha_grama: Mesh = null
	for no in ultra.find_children("Grama*", "MultiMeshInstance3D", true, false):
		malha_grama = (no as MultiMeshInstance3D).multimesh.mesh
		break
	var sem_mistura := malha_grama != null and malha_grama.surface_get_material(0) != null \
		and (malha_grama.surface_get_material(0) as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	_check("folhas de grama opacas (sem mistura de cor, mais leve na GPU)", sem_mistura)
	ultra.queue_free()
	await process_frame

	# ---- Settings: o nível escolhido é salvo e lido de volta
	var st = load("res://scripts/settings.gd").new()
	var anterior: int = st.graficos
	st.graficos = ComboioQualidade.Nivel.ULTRA
	st.save_file()
	var lido = load("res://scripts/settings.gd").new()
	lido.load_file()
	_check("Settings salva e lê o nível de gráficos (Ultra)", lido.graficos == ComboioQualidade.Nivel.ULTRA, str(lido.graficos))
	st.graficos = anterior
	st.save_file()
	st.free()
	lido.free()

	print("")
	if _failed == 0:
		print("TODOS OS TESTES DE GRÁFICOS PASSARAM")
	else:
		print("FALHAS: %d" % _failed)
	quit(1 if _failed > 0 else 0)
