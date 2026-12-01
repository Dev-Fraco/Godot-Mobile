extends SceneTree
## Teste (headless): sistema de shaders. Catálogo e perfis, persistência, aplicação nos materiais, compartilhamento,
## dano e prévia da parede, contorno só para inimigos à vista, flash por instância, armas, limite de rastros,
## ajuste de carga e brilho de tela. Rodar: godot --headless --path . -s res://tests/shaders_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	var st: Node = root.get_node("/root/Settings")
	var original: Dictionary = st.fx.duplicate()
	var perfil_original: String = st.perfil

	# ---- catálogo e perfis ----
	var padroes := ShaderCatalog.padroes()
	var sem_padrao := []
	for e in ShaderCatalog.EFEITOS:
		if not padroes.has(e[0]):
			sem_padrao.append(e[0])
	for id in ShaderCatalog.ARMAS_IDS:
		if not padroes.has("emissivo_" + id):
			sem_padrao.append("emissivo_" + id)
	_check("todo efeito tem valor padrão", sem_padrao.is_empty(), str(sem_padrao))
	_check("padrão é o perfil EQUILIBRADO", ShaderCatalog.perfil_de(padroes) == "EQUILIBRADO")
	var algum_emissivo := false
	for id in ShaderCatalog.ARMAS_IDS:
		algum_emissivo = algum_emissivo or bool(padroes["emissivo_" + id])
	_check("nenhuma arma brilha por padrão", not bool(padroes["emissivo_on"]) and not algum_emissivo)
	var fx_b := padroes.duplicate()
	ShaderCatalog.aplicar_perfil(fx_b, "BAIXO")
	var fx_a := padroes.duplicate()
	ShaderCatalog.aplicar_perfil(fx_a, "ALTO")
	_check("perfil BAIXO reconhecido", ShaderCatalog.perfil_de(fx_b) == "BAIXO")
	_check("perfil ALTO reconhecido", ShaderCatalog.perfil_de(fx_a) == "ALTO")
	_check("BAIXO desliga o rim e o musgo", not bool(fx_b["rim_on"]) and not bool(fx_b["musgo_on"]))
	_check("ALTO liga o brilho de tela e o emissivo", bool(fx_a["glow_on"]) and bool(fx_a["emissivo_on"]))
	var fx_m := padroes.duplicate()
	fx_m["rim_intensidade"] = 0.11
	_check("ajuste à mão vira PERSONALIZADO", ShaderCatalog.perfil_de(fx_m) == "PERSONALIZADO")

	# ---- persistência (Settings) ----
	st.fx["rim_intensidade"] = 0.77
	st.fx["rastros_max"] = 17
	st.save_file()
	st.fx = ShaderCatalog.padroes()
	st.load_file()
	_check("valor salvo volta ao abrir", is_equal_approx(float(st.fx["rim_intensidade"]), 0.77), str(st.fx["rim_intensidade"]))
	_check("limite de rastros salvo volta", int(st.fx["rastros_max"]) == 17, str(st.fx["rastros_max"]))
	st.restaurar_efeitos()
	_check("restaurar padrão volta ao EQUILIBRADO", ShaderCatalog.perfil_de(st.fx) == "EQUILIBRADO" and st.perfil == "EQUILIBRADO")

	# ---- aplicação nos materiais ----
	st.fx["rim_intensidade"] = 0.9
	ShaderFX.aplicar(st.fx)
	_check("slider aplica no material do realce", is_equal_approx(float(ShaderFX.material("realce").get_shader_parameter("rim_intensidade")), 0.9))
	var baixo := ShaderCatalog.padroes()
	ShaderCatalog.aplicar_perfil(baixo, "BAIXO")
	ShaderFX.aplicar(baixo)
	_check("perfil BAIXO aplica rim desligado no material", not bool(ShaderFX.material("realce").get_shader_parameter("rim_on")))
	st.fx = ShaderCatalog.padroes()
	ShaderFX.aplicar(st.fx)

	# ---- cena do jogo ----
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _quadros(3)
	var jog: Player = null
	for c in main.get_children():
		if c is Player:
			jog = c
		if c is CanvasLayer:
			c.visible = false
	jog.global_position = Vector3(0.0, 0.0, 4.0)

	# compartilhamento: paredes diferentes usam o mesmo material
	var paredes: Array = []
	for i in 4:
		var m := Muralha.new()
		m.setup(false)
		m.position = Vector3(-30.0 + 8.0 * i, 0.0, -20.0)
		main.add_child(m)
		paredes.append(m)
	await _quadros(2)
	var mesmo := true
	var madeira_ok := true
	for m in paredes:
		for mi in ShaderFX.malhas(m):
			var mat := (mi as MeshInstance3D).material_override
			if mat is ShaderMaterial and mat != ShaderFX.parede_material():
				mesmo = false
			if mat is StandardMaterial3D and mat != ShaderFX.madeira_material():
				madeira_ok = false
	_check("paredes compartilham um único material de pedra", mesmo)
	_check("paredes compartilham um único material de madeira", madeira_ok)

	# dano da parede: instância + transição suave
	var parede: Muralha = paredes[0]
	parede.take_damage(350.0)
	_check("tiro tira vida da parede", is_equal_approx(parede.hp, 350.0), "hp=%.1f" % parede.hp)
	await create_timer(0.45).timeout
	var dano_inst := float(ShaderFX.malhas(parede._visuals)[0].get_instance_shader_parameter("dano"))
	_check("dano da parede chega ao shader (metade da vida)", absf(dano_inst - 0.5) < 0.05, "dano=%.2f" % dano_inst)

	# prévia: verde/vermelha por instância; material conforme o perfil
	var fantasma := Muralha.new()
	fantasma.setup(true)
	fantasma.position = Vector3(20.0, 0.0, -20.0)
	main.add_child(fantasma)
	fantasma.set_valid(false)
	var ok_valido := true
	for mi in ShaderFX.malhas(fantasma):
		if float((mi as MeshInstance3D).get_instance_shader_parameter("valido")) != 0.0:
			ok_valido = false
	_check("prévia inválida envia 'valido = 0'", ok_valido)
	st.fx = ShaderCatalog.padroes()
	ShaderCatalog.aplicar_perfil(st.fx, "BAIXO")
	ShaderFX.aplicar(st.fx)
	_check("perfil BAIXO usa a prévia pontilhada", ShaderFX.fantasma_material() == ShaderFX.material("fantasma_pontilhado"))
	st.fx = ShaderCatalog.padroes()
	ShaderFX.aplicar(st.fx)
	_check("perfil EQUILIBRADO usa a prévia translúcida", ShaderFX.fantasma_material() == ShaderFX.material("fantasma_alfa"))

	# contorno: só inimigo à vista (sem parede no meio), nunca aliado; compartilhamento do realce
	var visivel := Dummy.new()
	main.add_child(visivel)
	visivel.global_position = Vector3(2.0, 0.0, -6.0)
	var atras := Dummy.new()
	main.add_child(atras)
	atras.global_position = Vector3(2.0, 0.0, -14.0)
	var bloqueio := Muralha.new()
	bloqueio.setup(false)
	main.add_child(bloqueio)
	bloqueio.global_position = Vector3(2.0, 0.0, -10.0)
	var aliado := Ally.new()
	main.add_child(aliado)
	aliado.global_position = Vector3(-3.0, 0.0, -6.0)
	jog.cam_rig.yaw = 0.0
	await _quadros(12)
	var cam := jog.cam_rig.camera
	_check("inimigo à vista recebe contorno", bool(visivel.get_meta("contorno_estado", false)))
	_check("inimigo atrás de parede não recebe contorno", not bool(atras.get_meta("contorno_estado", false)))
	_check("aliado nunca entra no contorno de inimigo", not aliado.has_meta("contorno_estado"))
	var mat_ligado := ShaderFX.material("realce")
	var m_visivel := ShaderFX.malhas(visivel)[0] as MeshInstance3D
	_check("contorno ligado troca o overlay para a versão com contorno", m_visivel.material_overlay == mat_ligado)
	st.fx["contorno_on"] = false
	ShaderFX.aplicar(st.fx)
	ShaderFX.contorno(visivel, true)
	_check("contorno desligado nas configurações nunca liga", m_visivel.material_overlay == ShaderFX.material("realce_sem_contorno"))
	st.fx["contorno_on"] = true
	ShaderFX.aplicar(st.fx)
	ShaderFX.contorno(visivel, true)

	# flash por instância: cai de 1 para 0 em flash_duracao
	ShaderFX.hit_flash(visivel)
	var f0 := float(m_visivel.get_instance_shader_parameter("flash"))
	await create_timer(float(st.fx["flash_duracao"]) + 0.15).timeout
	var f1 := float(m_visivel.get_instance_shader_parameter("flash"))
	_check("flash começa em 1 e volta a 0", absf(f0 - 1.0) < 0.01 and f1 < 0.02, "%.2f -> %.2f" % [f0, f1])

	# armas: metal em superfícies cinza; brilho só com a arma ativada e em detalhes claros
	var base_cinza := StandardMaterial3D.new()
	base_cinza.albedo_color = Color(0.3, 0.3, 0.3)
	var base_cor := StandardMaterial3D.new()
	base_cor.albedo_color = Color(0.8, 0.2, 0.1)
	var metal := ShaderFX.arma_material(base_cinza, "Rifle_Assault_West") as StandardMaterial3D
	var madeira := ShaderFX.arma_material(base_cor, "Rifle_Assault_West") as StandardMaterial3D
	_check("superfície cinza vira metal", is_equal_approx(metal.metallic, float(st.fx["metal_metalico"])), "metallic=%.2f" % metal.metallic)
	_check("superfície colorida não é metal", is_equal_approx(madeira.metallic, 0.0))
	var base_claro := StandardMaterial3D.new()
	base_claro.albedo_color = Color(0.95, 0.95, 0.95)
	var sem_brilho := ShaderFX.arma_material(base_claro, "Rifle_Assault_West") as StandardMaterial3D
	_check("arma sem brilho ativado não emite", not sem_brilho.emission_enabled)
	st.fx["emissivo_on"] = true
	st.fx["emissivo_Rifle_Assault_West"] = true
	ShaderFX.aplicar(st.fx)
	var base_claro2 := StandardMaterial3D.new()
	base_claro2.albedo_color = Color(0.96, 0.94, 0.95)
	var com_brilho := ShaderFX.arma_material(base_claro2, "Rifle_Assault_West") as StandardMaterial3D
	_check("detalhe claro emite quando a arma está ativada", com_brilho.emission_enabled)
	var escuro_brilho := ShaderFX.arma_material(base_cinza, "Rifle_Assault_West") as StandardMaterial3D
	_check("detalhe escuro não emite mesmo ativado", not escuro_brilho.emission_enabled)
	st.fx = ShaderCatalog.padroes()
	ShaderFX.aplicar(st.fx)

	# limite de rastros
	st.fx["rastros_max"] = 4
	ShaderFX.aplicar(st.fx)
	ShaderFX.reducao = 0
	for i in 12:
		Tracer.spawn(main, Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.0, -(3.0 + i)))
	_check("rastros simultâneos respeitam o limite", Tracer._vivos.size() <= 4, "vivos=%d" % Tracer._vivos.size())
	ShaderFX.reducao = 1
	_check("carga alta reduz o limite de rastros", ShaderFX.rastros_max() == 2)
	ShaderFX.reducao = 0
	st.fx = ShaderCatalog.padroes()
	ShaderFX.aplicar(st.fx)

	# carga adaptativa (função pura)
	_check("FPS baixo por 3 s reduz um nível", ShaderFX.proximo_nivel(0, 30.0, 3.0, 0.0, true) == 1)
	_check("FPS baixo por menos de 3 s não reduz", ShaderFX.proximo_nivel(0, 30.0, 2.9, 0.0, true) == 0)
	_check("FPS alto por 5 s recupera um nível", ShaderFX.proximo_nivel(1, 60.0, 0.0, 5.0, true) == 0)
	_check("sem ajuste automático nunca reduz", ShaderFX.proximo_nivel(0, 20.0, 9.0, 0.0, false) == 0)

	# brilho de tela
	st.fx["glow_on"] = true
	ShaderFX.aplicar(st.fx)
	_check("brilho de tela liga no ambiente do jogo", ShaderFX.ambiente != null and ShaderFX.ambiente.glow_enabled)
	st.fx["glow_on"] = false
	ShaderFX.aplicar(st.fx)
	_check("brilho de tela desliga no ambiente do jogo", ShaderFX.ambiente != null and not ShaderFX.ambiente.glow_enabled)

	# restaura as configurações do jogador
	st.fx = original
	st.perfil = perfil_original
	ShaderFX.aplicar(st.fx)
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
