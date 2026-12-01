extends GutTest
## Câmera com perspectiva comprimida e tamanho mínimo aparente: cálculos e oclusão (experimento).

const VP_H := 720.0
const BODY := 1.8
const DISTS := [10.0, 20.0, 40.0, 60.0, 80.0, 100.0]


func test_padrao_da_camera_nao_mudou() -> void:
	var rig := CameraRig.new()
	add_child_autofree(rig)
	assert_almost_eq(rig.arm_length, 3.2, 0.0001, "braço padrão continua 3,2 m")


func test_braco_comprimido_mantem_o_enquadramento_do_jogador() -> void:
	var arm := EnemyVisibility.compressed_arm(30.0)
	assert_almost_eq(arm, 8.36, 0.02, "braço para FOV 30")
	var atual := EnemyVisibility.height_px(BODY, 3.2, 70.0, VP_H)
	var comp := EnemyVisibility.height_px(BODY, arm, 30.0, VP_H)
	assert_almost_eq(comp, atual, atual * 0.01, "jogador com a mesma altura na tela")


func test_perspectiva_comprimida_deixa_todo_alvo_maior() -> void:
	var arm := EnemyVisibility.compressed_arm(30.0)
	for d in DISTS:
		var atual := EnemyVisibility.height_px(BODY, 3.2 + d, 70.0, VP_H)
		var comp := EnemyVisibility.height_px(BODY, arm + d, 30.0, VP_H)
		assert_gt(comp, atual, "alvo a %d m maior na câmera comprimida" % int(d))


func test_escala_minima_leva_o_alvo_ao_tamanho_pedido() -> void:
	var arm := EnemyVisibility.compressed_arm(30.0)
	var min_px := 0.04 * VP_H
	for d in DISTS:
		var s := EnemyVisibility.scale_for_min_px(BODY, arm + d, 30.0, VP_H, min_px, 10.0)
		var px := EnemyVisibility.height_px(BODY, arm + d, 30.0, VP_H) * s
		assert_gte(px, min_px - 0.01, "a %d m atinge o mínimo" % int(d))
		assert_gte(s, 1.0, "nunca reduz (a %d m)" % int(d))


func test_escala_nao_passa_do_teto() -> void:
	var s := EnemyVisibility.scale_for_min_px(BODY, 500.0, 70.0, VP_H, 28.8, 2.0)
	assert_almost_eq(s, 2.0, 0.0001, "teto de 2x")


func test_alvo_perto_nao_e_ampliado() -> void:
	var s := EnemyVisibility.scale_for_min_px(BODY, 5.0, 70.0, VP_H, 28.8, 2.0)
	assert_almost_eq(s, 1.0, 0.0001, "alvo já grande fica em 1x")


func test_fov_de_mira_comprimido_mantem_a_ampliacao_relativa() -> void:
	var f := EnemyVisibility.compressed_fov(62.0, 30.0)
	var k_orig := tan(deg_to_rad(62.0) * 0.5) / tan(deg_to_rad(70.0) * 0.5)
	var k_new := tan(deg_to_rad(f) * 0.5) / tan(deg_to_rad(30.0) * 0.5)
	assert_almost_eq(k_new, k_orig, 0.0001, "mesma razão de ampliação")


func test_linha_de_visao_bloqueada_por_parede() -> void:
	var parede := StaticBody3D.new()
	parede.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(10, 4, 0.5)
	cs.shape = bs
	parede.add_child(cs)
	parede.position = Vector3(0, 2, -5)
	add_child_autofree(parede)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = parede.get_world_3d().direct_space_state
	assert_false(EnemyVisibility.clear_line(space, Vector3(0, 1.5, 0), Vector3(0, 1.0, -10), VisualBoost.OCCLUDERS), "parede bloqueia")
	assert_true(EnemyVisibility.clear_line(space, Vector3(0, 1.5, 0), Vector3(0, 1.0, -3), VisualBoost.OCCLUDERS), "antes da parede está livre")
