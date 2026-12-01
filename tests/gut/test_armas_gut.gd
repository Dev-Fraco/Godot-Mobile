extends GutTest
## Troca de arma (slots da HUD): seleciona pelo índice, guarda a munição de cada arma e ignora índices inválidos.


func _player() -> Player:
	var p := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(p)
	return p


func test_select_weapon_troca_e_guarda_municao() -> void:
	var p := _player()
	p.select_weapon(0)
	var mag0 := p.mag
	p.select_weapon(1)
	assert_eq(p.weapon_index, 1)
	assert_eq(p.ammo_of(0), [p._ammo[0][0], p._ammo[0][1]], "munição da arma 1 guardada")
	p.select_weapon(0)
	assert_eq(p.mag, mag0, "volta com o mesmo pente")


func test_select_weapon_ignora_indice_invalido() -> void:
	var p := _player()
	p.select_weapon(0)
	p.select_weapon(7)
	p.select_weapon(-1)
	assert_eq(p.weapon_index, 0)


func test_swap_weapon_cicla_entre_as_armas() -> void:
	var p := _player()
	p.select_weapon(0)
	p.swap_weapon()
	assert_eq(p.weapon_index, 1)
	p.swap_weapon()
	assert_eq(p.weapon_index, 0)
