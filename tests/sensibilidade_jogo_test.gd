extends SceneTree
## Teste (headless): cada uma das 8 sensibilidades altera o parâmetro certo no jogo, pelo caminho real do jogador.
## - Arrasto normal (movimentação da câmera): usa Sensibilidade de movimento, Ponto vermelho, Mira 2x/4x/8x ou Olhadinha.
##   Sens X e Sens Y NÃO mudam o arrasto normal.
## - Arrasto de tiro: usa as mesmas barras de contexto e, além delas, Sens X (horizontal) e Sens Y (vertical).
## Rodar: godot --headless --path . -s res://tests/sensibilidade_jogo_test.gd

const DRAG := Vector2(40, 40)     # pequeno o bastante para o arrasto vertical não bater no limite de 75 graus (ganho de movimento 6)
const CONTEXTOS := ["general", "red_dot", "scope_2x", "scope_4x", "scope_8x", "freelook"]
const NOMES := {"general": "Sensibilidade de movimento", "red_dot": "Ponto vermelho", "scope_2x": "Mira 2x",
	"scope_4x": "Mira 4x", "scope_8x": "Mira 8x", "sens_x": "Sens X", "sens_y": "Sens Y", "freelook": "Olhadinha"}
var _failed := 0
var _player: Player


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _set_contexto(ctx: String) -> void:
	_player.cam_rig.set_freelook(false)
	_player.aim_on = false
	_player.sight_index = 0
	match ctx:
		"red_dot":
			_player.aim_on = true
			_player.sight_index = 1
		"scope_2x":
			_player.aim_on = true
			_player.sight_index = 2
		"scope_4x":
			_player.aim_on = true
			_player.sight_index = 3
		"scope_8x":
			_player.aim_on = true
			_player.sight_index = 4
		"freelook":
			_player.cam_rig.set_freelook(true)


func _zera() -> void:
	_player.cam_rig.yaw = 0.0
	_player.cam_rig.pitch = 0.0
	_player.cam_rig.look_offset = 0.0


## Movimento da câmera (radianos) com arrasto normal: (horizontal, vertical). Na olhadinha, o horizontal é o look_offset.
func _mede_normal(ctx: String) -> Vector2:
	_set_contexto(ctx)
	_zera()
	_player.on_look_drag(DRAG)
	var cr := _player.cam_rig
	return Vector2(cr.look_offset if cr.freelook else cr.yaw, cr.pitch)


## Movimento da câmera com arrasto de tiro (mesma convenção).
func _mede_tiro(ctx: String) -> Vector2:
	_set_contexto(ctx)
	_zera()
	_player.on_fire_drag(DRAG, 1.0)
	var cr := _player.cam_rig
	return Vector2(cr.look_offset if cr.freelook else cr.yaw, cr.pitch)


func _run() -> void:
	await process_frame
	var st: Node = root.get_node("Settings")
	var padrao: Dictionary = st.DEFAULTS.duplicate()
	st.sens = padrao.duplicate()
	var p: PackedScene = load("res://scenes/player.tscn")
	_player = p.instantiate() as Player
	root.add_child(_player)
	for i in 3:
		await process_frame

	# 1) com os padrões, cada arrasto usa exatamente o valor das barras
	var base_normal := {}
	var base_tiro := {}
	for c in CONTEXTOS:
		base_normal[c] = _mede_normal(c)
		base_tiro[c] = _mede_tiro(c)
		var e_n := Vector2(-deg_to_rad(DRAG.x * st.deg_per_px(c)), deg_to_rad(DRAG.y * st.deg_per_px(c)))
		var e_t := Vector2(-deg_to_rad(DRAG.x * st.deg_per_axis("sens_x", c)), deg_to_rad(DRAG.y * st.deg_per_axis("sens_y", c)))
		_check("padrão, arrasto normal, contexto %s" % c, base_normal[c].distance_to(e_n) < 0.00001, "medido=%s esperado=%s" % [str(base_normal[c]), str(e_n)])
		_check("padrão, arrasto de tiro, contexto %s" % c, base_tiro[c].distance_to(e_t) < 0.00001, "medido=%s esperado=%s" % [str(base_tiro[c]), str(e_t)])

	# 2) cada uma das oito opções muda só o que deve
	for opcao in st.OPTIONS:
		var id: String = opcao[0]
		st.sens = padrao.duplicate()
		st.sens[id] = 90.0
		var ok := true
		var detalhe := ""
		for c in CONTEXTOS:
			var n := _mede_normal(c)
			var t := _mede_tiro(c)
			if id == "sens_x" or id == "sens_y":
				# Sens X/Y: o arrasto normal não muda; o de tiro muda só no eixo da barra
				if n.distance_to(base_normal[c]) > 0.00001:
					ok = false
					detalhe += " normal mudou em %s;" % c
				var eixo := 0 if id == "sens_x" else 1
				var fator := 90.0 / float(padrao[id])
				for k in 2:
					var esperado: float = base_tiro[c][k] * (fator if k == eixo else 1.0)
					if absf(t[k] - esperado) > 0.00001:
						ok = false
						detalhe += " tiro %s eixo %d errado;" % [c, k]
			else:
				# barra de contexto: só esse contexto muda, no normal e no tiro
				var fator_c := 90.0 / float(padrao[id])
				if c == id:
					if n.distance_to(base_normal[c] * fator_c) > 0.00001 or t.distance_to(base_tiro[c] * fator_c) > 0.00001:
						ok = false
						detalhe += " %s não escalou;" % c
				else:
					if n.distance_to(base_normal[c]) > 0.00001 or t.distance_to(base_tiro[c]) > 0.00001:
						ok = false
						detalhe += " %s mudou sem ser a barra dele;" % c
		_check("%s: efeito correto (movimento e tiro)" % NOMES[id], ok, detalhe)

	st.sens = padrao.duplicate()
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
