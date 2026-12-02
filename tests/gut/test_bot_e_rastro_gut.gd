extends GutTest
## Bot parado (só recebe tiro) e rastro da bala (cria e some).


func test_bot_nao_tem_logica_de_tiro() -> void:
	var d := Dummy.new()
	add_child_autofree(d)
	assert_false(d.has_method("_pick_victim"))
	assert_false(d.has_method("sees_player"))
	assert_true(d.is_in_group("targets"))


func test_bot_registra_tiro_e_nunca_morre() -> void:
	var d := Dummy.new()
	add_child_autofree(d)
	d.take_damage(25.0)
	assert_eq(d.hits_taken, 1, "conta o tiro")
	for i in 10:
		d.take_damage(60.0)
	assert_gt(d.hp, 0.0, "continua com vida")
	assert_true(d.visible, "continua visível")


func test_rastro_sem_comprimento_nao_cria_nada() -> void:
	var parent := Node3D.new()
	add_child_autofree(parent)
	Tracer.spawn(parent, Vector3.ZERO, Vector3.ZERO)
	assert_eq(parent.get_child_count(), 0)


func test_pontinho_nasce_no_cano_e_leva_o_tempo_do_caminho() -> void:
	var parent := Node3D.new()
	add_child_autofree(parent)
	Tracer.spawn(parent, Vector3.ZERO, Vector3(0, 0, -10))
	assert_eq(parent.get_child_count(), 1)
	assert_almost_eq((parent.get_child(0) as Node3D).global_position.z, 0.0, 0.001, "nasce na ponta do cano")
	assert_almost_eq(Tracer.duracao(10.0), 10.0 / Tracer.VELOCIDADE, 0.0001, "10 m levam 10 / velocidade")
	assert_almost_eq(Tracer.duracao(0.1), Tracer.TEMPO_MIN, 0.0001, "tiro curto aparece por um instante mínimo")
