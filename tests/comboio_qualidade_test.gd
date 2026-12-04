extends SceneTree
## Teste (headless) dos níveis de gráficos do Comboio Fantasma: Baixo, Médio e Ultra. A tabela de cada nível (texturas,
## gramado, rochas, modelos, sombra, shader e chão molhado) sai do jeito que o texto diz, e o cenário montado segue a tabela.
## Rodar: godot --headless --path . -s res://tests/comboio_qualidade_test.gd

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame

	# ---- a tabela por nível
	_check("três níveis: Baixo, Médio e Ultra", ComboioQualidade.NOMES == ["Baixo", "Médio", "Ultra"], str(ComboioQualidade.NOMES))
	_check("o nível Ultra é o número 2 (o que Settings salva)", ComboioQualidade.Nivel.ULTRA == 2)
	var b := ComboioQualidade.config(ComboioQualidade.Nivel.BAIXO)
	var m := ComboioQualidade.config(ComboioQualidade.Nivel.MEDIO)
	var u := ComboioQualidade.config(ComboioQualidade.Nivel.ULTRA)
	_check("Baixo: texturas procedurais (0 px), sem gramado nem rochas, pedras e toras como antes",
		b.textura_px == 0 and b.grama_densidade == 0.0 and b.rocha_densidade == 0.0 and not b.modelos_reais,
		str(b))
	_check("Baixo: sem shader próprio e com sombra da vegetação ligada, como antes",
		not b.shader_proprio and b.sombra_vegetacao and b.molhado == 0.0, str(b))
	_check("Médio: texturas PBR de 512 px", m.textura_px == 512, str(m.textura_px))
	_check("Médio: gramado e rochas CC0, pedras e toras viram modelos", m.grama_densidade > 0.0 and m.rocha_densidade > 0.0 and m.modelos_reais)
	_check("Médio: sem shader próprio, sem sombra da vegetação e sem chão molhado (o FPS fica estável)",
		not m.shader_proprio and not m.sombra_vegetacao and m.molhado == 0.0, str(m))
	_check("Ultra: texturas PBR de 1024 px", u.textura_px == 1024, str(u.textura_px))
	_check("Ultra: shader próprio, chão molhado e sombra da vegetação",
		u.shader_proprio and u.molhado > 0.0 and u.sombra_vegetacao, str(u))
	_check("Ultra tem mais gramado, rochas e alcance que o Médio",
		u.grama_densidade > m.grama_densidade and u.rocha_densidade > m.rocha_densidade
		and u.grama_alcance > m.grama_alcance and u.rocha_alcance > m.rocha_alcance,
		"grama %.2f/%.2f, rocha %.4f/%.4f" % [m.grama_densidade, u.grama_densidade, m.rocha_densidade, u.rocha_densidade])
	_check("config fora da faixa cai no nível mais próximo (9 -> Ultra, -1 -> Baixo)",
		ComboioQualidade.config(9).nivel == 2 and ComboioQualidade.config(-1).nivel == 0)
	var inicial := ComboioQualidade.nivel_inicial()
	_check("primeira abertura sugere Baixo ou Médio (nunca Ultra)", inicial == 0 or inicial == 1, str(inicial))

	# ---- o cenário montado segue a tabela
	var contagem_visiveis := {}
	var sombras := {}
	for nivel in 3:
		var cen := ComboioCenario.new()
		cen.construir(1234, true, nivel)
		root.add_child(cen)
		await process_frame
		await physics_frame
		contagem_visiveis[nivel] = ComboioQualidade.instancias_visiveis(cen)
		ComboioQualidade.aplicar(cen, nivel)
		var gramas_com_sombra := 0
		for mmi in cen.find_children("Grama*", "MultiMeshInstance3D", true, false):
			if (mmi as MultiMeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				gramas_com_sombra += 1
		sombras[nivel] = [gramas_com_sombra, cen.vegetacao.arvores[0].get_node("Modelo").cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON]
		cen.queue_free()
		await process_frame
	_check("vegetação e gramado visíveis crescem do Baixo ao Ultra",
		contagem_visiveis[0] < contagem_visiveis[1] and contagem_visiveis[1] < contagem_visiveis[2], str(contagem_visiveis))
	_check("grama nunca faz sombra (folhas finas)", sombras[0][0] == 0 and sombras[1][0] == 0 and sombras[2][0] == 0, str(sombras))
	_check("sombra da vegetação: ligada no Baixo, desligada no Médio, ligada no Ultra",
		sombras[0][1] and not (sombras[1][1]) and sombras[2][1], str(sombras))

	print("")
	if _failed == 0:
		print("TODOS OS TESTES DE QUALIDADE PASSARAM")
	else:
		print("FALHAS: %d" % _failed)
	quit(1 if _failed > 0 else 0)
