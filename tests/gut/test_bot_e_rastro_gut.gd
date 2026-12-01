extends GutTest
## Bot parado (só recebe tiro) e rastro da bala (cria e some).


func test_bot_nao_tem_logica_de_tiro() -> void:
	var d := Dummy.new()
	add_child_autofree(d)
	assert_false(d.has_method("_pick_victim"))
	assert_false(d.has_method("sees_player"))
	assert_true(d.is_in_group("targets"))


func test_bot_perde_vida_ao_receber_tiro() -> void:
	var d := Dummy.new()
	add_child_autofree(d)
	var hp0 := d.hp
	d.take_damage(25.0)
	assert_lt(d.hp, hp0)


func test_rastro_sem_comprimento_nao_cria_nada() -> void:
	var parent := Node3D.new()
	add_child_autofree(parent)
	Tracer.spawn(parent, Vector3.ZERO, Vector3.ZERO)
	assert_eq(parent.get_child_count(), 0)


func test_rastro_tem_o_comprimento_do_tiro() -> void:
	var parent := Node3D.new()
	add_child_autofree(parent)
	Tracer.spawn(parent, Vector3.ZERO, Vector3(0, 0, -10))
	assert_eq(parent.get_child_count(), 1)
	assert_almost_eq((parent.get_child(0) as Node3D).scale.z, 10.0, 0.01)
