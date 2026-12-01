extends GutTest
## Sensibilidade: Sens X e Sens Y separadas no arrasto de tiro; padrões iguais aos de antes; olhadinha e mira inalteradas.

const BASE := 0.12


func _settings() -> Node:
	var st: Node = load("res://scripts/settings.gd").new()
	add_child_autofree(st)
	# _ready carrega o arquivo salvo (user://settings.cfg); o teste começa sempre dos padrões
	st.sens = st.DEFAULTS.duplicate()
	st.precision_mode = 0
	return st


func test_padroes_incluem_sens_x_e_y() -> void:
	var st := _settings()
	assert_eq(st.DEFAULTS["sens_x"], 180)
	assert_eq(st.DEFAULTS["sens_y"], 170)


func test_padrao_de_x_igual_ao_movimento_antigo() -> void:
	var st := _settings()
	assert_almost_eq(st.deg_per_px_fire("sens_x", "general"), st.deg_per_px("general"), 0.000001, "sem mira: mesmo valor de antes")


func test_mira_escala_a_sensibilidade_como_antes() -> void:
	var st := _settings()
	# com a mira 2x, o arrasto de tiro fica igual ao de antes (deg_per_px da mira 2x)
	assert_almost_eq(st.deg_per_px_fire("sens_x", "scope_2x"), st.deg_per_px("scope_2x"), 0.000001)


func test_y_e_independente_de_x() -> void:
	var st := _settings()
	st.sens["sens_x"] = 200
	st.sens["sens_y"] = 50
	assert_almost_eq(st.deg_per_px_fire("sens_x", "general"), BASE * 2.0, 0.000001)
	assert_almost_eq(st.deg_per_px_fire("sens_y", "general"), BASE * 0.5, 0.000001)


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


func test_look_antigo_continua_igual_com_um_eixo() -> void:
	var rig := CameraRig.new()
	rig.yaw = 0.0
	rig.pitch = 0.0
	rig.look(Vector2(10, 10), 0.2)
	assert_almost_eq(rig.yaw, deg_to_rad(-2.0), 0.00001)
	assert_almost_eq(rig.pitch, deg_to_rad(2.0), 0.00001)
	rig.free()
