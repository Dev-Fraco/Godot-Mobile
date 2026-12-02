extends GutTest
## Sensibilidades: ordem e nomes das 8 opções, cálculo por eixo, padrões iguais aos de antes, salvar e restaurar.

const BASE := 0.12
const NOMES := ["Sensibilidade de movimento", "Ponto vermelho", "Mira 2x", "Mira 4x", "Mira 8x", "Sens X", "Sens Y", "Olhadinha"]
const IDS := ["general", "red_dot", "scope_2x", "scope_4x", "scope_8x", "sens_x", "sens_y", "freelook"]


func _settings() -> Node:
	var st: Node = load("res://scripts/settings.gd").new()
	add_child_autofree(st)
	# _ready carrega o arquivo salvo; o teste começa sempre dos padrões
	st.sens = st.DEFAULTS.duplicate()
	return st


func test_oito_opcoes_na_ordem_e_com_os_nomes_pedidos() -> void:
	var st := _settings()
	assert_eq(st.OPTIONS.size(), 8, "exatamente 8 opções")
	for i in 8:
		assert_eq(st.OPTIONS[i][0], IDS[i], "id da opção %d" % (i + 1))
		assert_eq(st.OPTIONS[i][1], NOMES[i], "nome da opção %d" % (i + 1))


func test_padroes_incluem_sens_x_e_y() -> void:
	var st := _settings()
	assert_eq(st.DEFAULTS["sens_x"], 180)
	assert_eq(st.DEFAULTS["sens_y"], 170)


func test_padrao_por_eixo_igual_ao_de_antes() -> void:
	var st := _settings()
	for key in ["general", "red_dot", "scope_2x", "scope_4x", "scope_8x", "freelook"]:
		assert_almost_eq(st.deg_per_axis("sens_x", key), st.deg_per_px(key), 0.000001, "X no contexto %s" % key)
		assert_almost_eq(st.deg_per_axis("sens_y", key), st.deg_per_px(key), 0.000001, "Y no contexto %s" % key)


func test_eixos_sao_independentes() -> void:
	var st := _settings()
	st.sens["sens_x"] = 90.0   # metade do padrão (180)
	assert_almost_eq(st.deg_per_axis("sens_x", "general"), st.deg_per_px("general") * 0.5, 0.000001)
	assert_almost_eq(st.deg_per_axis("sens_y", "general"), st.deg_per_px("general"), 0.000001, "Y não muda com X")


func test_contexto_da_mira_escala_o_eixo() -> void:
	var st := _settings()
	st.sens["scope_2x"] = 100.0
	assert_almost_eq(st.deg_per_axis("sens_x", "scope_2x"), BASE * 1.0, 0.000001)
	assert_almost_eq(st.deg_per_axis("sens_x", "general"), BASE * 10.8, 0.000001, "movimento não muda com a mira 2x (ganho x6 sobre a barra 180)")


func test_camera_move_so_o_eixo_do_arrasto() -> void:
	var rig := CameraRig.new()
	rig.yaw = 0.0
	rig.pitch = 0.0
	rig.look_xy(Vector2(10, 0), 0.1, 0.5)
	assert_almost_eq(rig.yaw, deg_to_rad(-1.0), 0.00001, "X: gira 1 grau")
	assert_almost_eq(rig.pitch, 0.0, 0.00001, "X não mexe no Y")
	rig.yaw = 0.0
	rig.pitch = 0.0
	rig.look_xy(Vector2(0, 10), 0.1, 0.5)
	assert_almost_eq(rig.yaw, 0.0, 0.00001, "Y não mexe no X")
	assert_almost_eq(rig.pitch, deg_to_rad(5.0), 0.00001, "Y: sobe 5 graus")
	rig.free()


func test_salvar_e_restaurar_os_valores() -> void:
	var st := _settings()
	var antes_arquivo := ConfigFile.new()
	st.sens["sens_x"] = 77.0
	st.sens["sens_y"] = 33.0
	st.sens["scope_8x"] = 12.0
	st.sens["freelook"] = 199.0
	st.save_file()
	var outro: Node = load("res://scripts/settings.gd").new()
	add_child_autofree(outro)   # _ready carrega o arquivo salvo
	assert_almost_eq(float(outro.sens["sens_x"]), 77.0, 0.001, "Sens X restaurada")
	assert_almost_eq(float(outro.sens["sens_y"]), 33.0, 0.001, "Sens Y restaurada")
	assert_almost_eq(float(outro.sens["scope_8x"]), 12.0, 0.001, "Mira 8x restaurada")
	assert_almost_eq(float(outro.sens["freelook"]), 199.0, 0.001, "Olhadinha restaurada")
	# volta ao padrão para não deixar valores de teste no arquivo do jogador
	st.sens = st.DEFAULTS.duplicate()
	st.save_file()
