extends SceneTree
## Teste (headless) do caminhão do Comboio Fantasma sobre o relevo real (base A): assentamento, ignição com peças,
## condução em linha reta, freio em linha reta, direção, reparo (só parado e com motor desligado), ejeção de peça,
## recuperação e explosão. Rodar: godot --headless --path . -s res://tests/comboio_veiculo_test.gd

const G = preload("res://scripts/comboio/terreno_gerador.gd")

var _failed := 0
var _reparos_interrompidos := 0
var _explosoes := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


## Rumo do caminhão (ângulo em torno de Y).
func _rumo(v: ComboioVeiculo) -> float:
	var z: Vector3 = v.global_transform.basis.z
	return atan2(z.x, z.z)


var _y_max_freio := 0.0


## Freia com o freio cheio até parar (abaixo de 0,5 m/s) e mais 2 s parado, para pegar qualquer quique.
## Devolve os quadros até parar; em _y_max_freio fica a maior altura atingida durante a frenagem.
func _frear_ate_parar(v: ComboioVeiculo, limite: int) -> int:
	v.dirigir(0.0, 0.0, 1.0)
	_y_max_freio = v.global_position.y
	var quadros := 0
	while v.velocidade() > 0.5 and quadros < limite:
		await physics_frame
		quadros += 1
		_y_max_freio = maxf(_y_max_freio, v.global_position.y)
	for i in 120:
		await physics_frame
		_y_max_freio = maxf(_y_max_freio, v.global_position.y)
	return quadros


## Dano acumulado nas quatro zonas (0 = inteiro).
func _dano_total(v: ComboioVeiculo) -> float:
	var total := 0.0
	for x in v.vida:
		total += ComboioVeiculo.VIDA_ZONA - x
	return total


func _vida_txt(v: ComboioVeiculo) -> String:
	return "vida=%s" % str(v.vida)


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var cen := ComboioCenario.new()
	cen.construir(1234, true)
	root.add_child(cen)
	await process_frame
	await physics_frame
	var ter := cen.terreno
	var y0: float = ter.altura_em(G.BASE_A.x, G.BASE_A.y)

	var v := ComboioVeiculo.new()
	v.construir()
	# solto a 0,6 m do chão: com 1,5 m a suspensão não absorvia a queda e a caixa do chassi batia no terreno
	v.position = Vector3(G.BASE_A.x, y0 + 0.6, G.BASE_A.y)
	v.reparo_interrompido.connect(func(_zona: int) -> void: _reparos_interrompidos += 1)
	v.explodiu.connect(func(_centro: Vector3) -> void: _explosoes += 1)
	cen.add_child(v)

	# 1) assentamento no relevo: vertical quase parado por meio segundo
	var parado := 0
	var quadros := 0
	while quadros < 600:
		await physics_frame
		quadros += 1
		if absf(v.linear_velocity.y) < 0.3:
			parado += 1
			if parado >= 30:
				break
		else:
			parado = 0
	_check("assenta no relevo: vertical < 0,3 m/s por 0,5 s", parado >= 30,
		"em %.2f s, altura sobre o chão=%.2f m" % [float(quadros) / 60.0, v.global_position.y - y0])
	_check("não cai através do terreno", v.global_position.y > y0 - 0.5)
	_check("sem dano ao assentar", _dano_total(v) < 0.5, _vida_txt(v))

	# 2) ignição: sem as peças não liga; com as três instaladas (motor desligado e perto), liga
	_check("ignição: sem as peças obrigatórias não liga", not v.ligar() and not v.pode_ligar())
	var ok_instalar := true
	var nomes := ["bateria", "bobina", "combustivel"]
	for i in nomes.size():
		var p := ComboioPeca.new()
		p.construir(nomes[i])
		cen.add_child(p)
		p.global_position = v.global_position + Vector3(2.5, 0.5, -1.0 + float(i))
		ok_instalar = ok_instalar and v.instalar_peca(p)
	_check("instalação: as três peças entram com o motor desligado e perto", ok_instalar and v.tem_pecas_obrigatorias())
	_check("ignição: com as peças, entra em LIGANDO", v.ligar() and v.estado == ComboioVeiculo.Estado.LIGANDO)
	await _fisica(100)
	_check("ignição: passa para LIGADO depois de 1,5 s", v.estado == ComboioVeiculo.Estado.LIGADO, "estado=%d" % v.estado)

	# 3) condução em linha reta: acelera 4 s, depois freia até parar
	v.dirigir(1.0, 0.0, 0.0)
	await _fisica(240)
	var vel4 := v.velocidade()
	_check("acelera: passa de 5 m/s em 4 s", vel4 > 5.0, "%.2f m/s" % vel4)
	var inicio_freio := v.global_position
	var y_freio0 := v.global_position.y
	var quadros_freio := await _frear_ate_parar(v, 1200)
	var tempo_freio := maxf(float(quadros_freio) / 60.0, 0.001)
	var decel := (vel4 - 0.5) / tempo_freio
	_check("freio: para abaixo de 0,5 m/s a partir de %.1f m/s" % vel4,
		v.velocidade() <= 0.5, "em %.1f s, deslocamento %.1f m" % [tempo_freio, v.global_position.distance_to(inicio_freio)])
	_check("freio: desaceleração entre 2 e 8 m/s² (faixa de caminhão)", decel >= 2.0 and decel <= 8.0,
		"%.1f m/s²" % decel)
	_check("freio: não levanta o caminhão (subida máxima abaixo de 0,3 m)", _y_max_freio - y_freio0 < 0.3,
		"subida %.2f m" % (_y_max_freio - y_freio0))
	v.dirigir(0.0, 0.0, 0.0)
	await _fisica(30)

	_check("sem dano na condução em linha reta", _dano_total(v) < 0.5, _vida_txt(v))

	# 4) direção: arranca com acelerador cheio (com 30% o caminhão quase não sai do lugar) e vira com o volante cheio
	v.dirigir(1.0, 0.0, 0.0)
	await _fisica(60)
	var rumo0 := _rumo(v)
	v.dirigir(1.0, 1.0, 0.0)
	await _fisica(120)
	var giro := absf(wrapf(_rumo(v) - rumo0, -PI, PI))
	_check("direção: volante cheio muda o rumo em mais de 0,2 rad em 2 s", giro > 0.2,
		"%.2f rad, velocidade %.2f m/s" % [giro, v.velocidade()])
	_check("sem dano durante a curva", _dano_total(v) < 0.5, _vida_txt(v))
	await _frear_ate_parar(v, 1200)
	v.dirigir(0.0, 0.0, 0.0)
	await _fisica(30)

	# 5) reparo: só com motor desligado e parado; andar interrompe
	v.desligar()
	await _fisica(2)
	_check("reparo: com a zona cheia não começa", not v.iniciar_reparo(ComboioVeiculo.Zona.FRENTE), _vida_txt(v))
	v.aplicar_dano(ComboioVeiculo.Zona.FRENTE, 30.0)
	v.dirigir(0.0, 0.0, 1.0)   # freio segurado: o caminhão fica parado durante o reparo
	await _fisica(30)
	_check("reparo: começa com motor desligado e parado", v.iniciar_reparo(ComboioVeiculo.Zona.FRENTE) and v.reparando())
	v.linear_velocity = Vector3(0.0, 0.0, 3.0)
	await _fisica(3)
	_check("reparo: andar acima de 0,5 m/s interrompe o reparo",
		not v.reparando() and _reparos_interrompidos >= 1)
	await _frear_ate_parar(v, 1200)
	await _fisica(30)
	var vida_antes: float = v.vida[ComboioVeiculo.Zona.FRENTE]
	_check("reparo: volta a começar depois de parar", v.iniciar_reparo(ComboioVeiculo.Zona.FRENTE))
	await _fisica(120)
	var ganho: float = v.vida[ComboioVeiculo.Zona.FRENTE] - vida_antes
	_check("reparo: recupera cerca de 10 de vida por segundo", ganho > 15.0 and ganho < 25.0, "+%.1f em 2 s" % ganho)
	var esperar := 0
	while v.reparando() and esperar < 1800:
		await physics_frame
		esperar += 1
	_check("reparo: a zona chega a 100 e o reparo termina", not v.reparando() and v.vida[ComboioVeiculo.Zona.FRENTE] >= 100.0)
	v.dirigir(0.0, 0.0, 0.0)
	v.ligar()
	v.aplicar_dano(ComboioVeiculo.Zona.FRENTE, 20.0)
	_check("reparo: com motor ligando não começa", not v.iniciar_reparo(ComboioVeiculo.Zona.FRENTE))
	await _fisica(120)
	v.desligar()
	await _fisica(2)

	# 6) ejeção: a frente zerada solta a bateria, que vira peça no mapa com marcador
	v.aplicar_dano(ComboioVeiculo.Zona.FRENTE, 150.0)
	await _fisica(3)
	var ejetou: bool = v.ejetadas.size() == 1 and v.ejetadas[0].nome == "bateria"
	_check("ejeção: zona da frente zerada solta a bateria", ejetou, "ejetadas=%d" % v.ejetadas.size())
	if ejetou:
		var peca: ComboioPeca = v.ejetadas[0]
		_check("ejeção: peça solta está na cena e tem marcador com o nome",
			peca.is_inside_tree() and peca.marcador.text == "BATERIA")
	_check("sem a bateria, o caminhão não liga", not v.pode_ligar())

	# 7) recuperação: a peça solta volta ao caminhão, perto e com o motor desligado
	if ejetou:
		var recolhida: ComboioPeca = v.ejetadas[0]
		recolhida.global_position = v.global_position + Vector3(2.5, 0.5, 0.0)
		var voltou := v.instalar_peca(recolhida)
		_check("recuperação: peça solta volta ao caminhão", voltou and v.pecas.has("bateria") and v.ejetadas.is_empty())

	# 8) explosão: zerar o combustível destrói o caminhão e fere quem está perto
	var alvo := ComboioPeca.new()
	alvo.construir("teste")
	cen.add_child(alvo)
	alvo.global_position = v.global_position + Vector3(3.0, 0.5, 0.0)
	await _fisica(2)
	v.aplicar_dano(ComboioVeiculo.Zona.TRASEIRA, 150.0)
	await _fisica(3)
	_check("explosão: zerar o combustível destrói o caminhão e explode uma vez",
		v.estado == ComboioVeiculo.Estado.DESTRUIDO and _explosoes == 1)
	_check("explosão: corpo a 3 m leva dano linear (50 de 100 num raio de 6 m)",
		absf(alvo.dano_recebido - 50.0) < 1.0, "dano=%.1f" % alvo.dano_recebido)
	_check("explosão: corpo a 3 m é empurrado", alvo.linear_velocity.length() > 0.5,
		"%.2f m/s" % alvo.linear_velocity.length())
	_check("destruído: não liga nem repara", not v.ligar() and not v.iniciar_reparo(ComboioVeiculo.Zona.FRENTE))

	var t_total := Time.get_ticks_msec() - t0
	print("tempo total do teste: %d ms (headless; não é medida de celular)" % t_total)
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DO CAMINHÃO PASSARAM")
	quit(1 if _failed > 0 else 0)
