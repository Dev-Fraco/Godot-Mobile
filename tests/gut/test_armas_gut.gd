extends GutTest
## Troca de arma (slots da HUD): clicar num slot troca a arma da mão com a do slot, guarda a munição de cada arma,
## ignora slots vazios e índices inválidos; o botão TROCAR alterna com a arma anterior.


func _player() -> Player:
	var p := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(p)
	return p


func test_pegar_slot_troca_a_arma_da_mao() -> void:
	var p := _player()
	var mao_inicial: WeaponConfig = p.weapon
	p.pegar_do_slot(Player.SLOT_DIREITA)
	assert_eq(p.weapon.weapon_name, "Magnum", "a pistola do slot da direita vai para a mão")
	assert_eq(p.weapons[Player.SLOT_DIREITA], mao_inicial, "a arma da mão vai para o slot da direita")
	p.pegar_do_slot(Player.SLOT_DIREITA)
	assert_eq(p.weapon, mao_inicial, "clicar de novo devolve a arma original")


func test_munição_fica_com_a_arma_quando_ela_sai_da_mao() -> void:
	var p := _player()
	p.mag = 17
	p.pegar_do_slot(Player.SLOT_DIREITA)
	p.pegar_do_slot(Player.SLOT_DIREITA)
	assert_eq(p.mag, 17, "a arma volta com o pente que tinha")


func test_slot_vazio_nao_faz_nada() -> void:
	var p := _player()
	var mao := p.weapon
	p.pegar_do_slot(Player.SLOT_MEIO)
	assert_eq(p.weapon, mao, "slot do meio está vazio no início")


func test_indice_invalido_nao_faz_nada() -> void:
	var p := _player()
	var mao := p.weapon
	p.pegar_do_slot(7)
	p.pegar_do_slot(-1)
	assert_eq(p.weapon, mao)


func test_swap_weapon_alterna_com_a_anterior() -> void:
	var p := _player()
	var mao := p.weapon
	p.swap_weapon()
	assert_eq(p.weapon.weapon_name, "Magnum", "TROCAR vai para a pistola")
	p.swap_weapon()
	assert_eq(p.weapon, mao, "TROCAR de novo volta para a arma anterior")
