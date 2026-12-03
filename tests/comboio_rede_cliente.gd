extends SceneTree
## Cliente do teste de rede do Comboio Fantasma (processo headless separado). Com --time=0 entra no time A: é o
## motorista (pega, instala, liga e dirige o caminhão até a zona de extração) e também tenta coisas recusadas. Com
## --time=1 entra no time B: tenta agir sem alcance e sem ser o motorista. Imprime OK/FALHA; sai com 0 se tudo passou.

const TEMPO_ESPERA := 30.0   # s reais de espera por cada resposta ou estado

var _falhas := 0
var _time := 0
var _rede: ComboioRede
var _respostas: Array = []
var _estado: Dictionary = {}
var _spawn := Vector3.ZERO


func _initialize() -> void:
	_run()


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


## Espera até a condição virar verdadeira (em segundos reais). Devolve false se estourar o limite.
func _esperar(cond: Callable, limite: float = TEMPO_ESPERA) -> bool:
	var inicio := Time.get_ticks_msec()
	while not cond.call():
		if float(Time.get_ticks_msec() - inicio) > limite * 1000.0:
			return false
		await process_frame
	return true


## Espera a próxima resposta do servidor para esta ação. Sem resposta, devolve ok = false.
func _resposta(acao: String, limite: float = TEMPO_ESPERA) -> Dictionary:
	var inicio := Time.get_ticks_msec()
	var achou := {}
	while achou.is_empty() and float(Time.get_ticks_msec() - inicio) <= limite * 1000.0:
		for i in _respostas.size():
			if _respostas[i]["acao"] == acao:
				achou = _respostas[i]
				_respostas.remove_at(i)
				break
		if achou.is_empty():
			await process_frame
	if achou.is_empty():
		return {"acao": acao, "ok": false, "motivo": "sem resposta do servidor", "dados": {}}
	return achou


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--time="):
			_time = int(arg.substr(7))
	await process_frame
	_rede = ComboioRede.new()
	_rede.name = "Rede"
	root.add_child(_rede)
	_rede.estado_recebido.connect(func(d: Dictionary) -> void: _estado = d)
	_rede.resposta_recebida.connect(func(acao: String, ok: bool, motivo: String, dados: Dictionary) -> void:
		_respostas.append({"acao": acao, "ok": ok, "motivo": motivo, "dados": dados}))
	var erro := _rede.conectar("127.0.0.1", ComboioRede.PORTA_PADRAO)
	_check("conexão com o servidor começa", erro == OK, "erro %d" % erro)
	var ligado := await _esperar(func() -> bool: return _rede.conectado())
	_check("conexão com o servidor estabelecida", ligado)
	if not ligado:
		quit(1)
		return

	_rede.pedir_entrar(_time)
	var entrou := await _resposta("entrar")
	_check("entrada no time %d aceita" % _time, entrou["ok"], entrou["motivo"])
	_spawn = entrou["dados"].get("spawn", Vector3.ZERO)
	var em_jogo := await _esperar(func() -> bool: return int(_estado.get("fase", -1)) == ComboioPartida.Fase.EM_JOGO)
	_check("partida em jogo com os dois times", em_jogo)

	if _time == 0:
		await _jogar_motorista()
	else:
		await _jogar_sem_motorista()

	print("---")
	print("FALHAS: %d" % _falhas if _falhas > 0 else "TODOS OS CHECAGENS DO CLIENTE %d PASSARAM" % _time)
	quit(1 if _falhas > 0 else 0)


## Time A: pega, instala e liga; recusas de alcance e de teleporte; depois dirige até a zona.
func _jogar_motorista() -> void:
	_rede.pedir_posicao(_spawn)
	var tem_pecas := await _esperar(func() -> bool: return _pecas_perto(_spawn, 5.0).size() >= 3)
	var longe := _peca_mais_longe(_spawn)
	_rede.pedir_pegar(longe)
	var r := await _resposta("pegar")
	_check("alcance: peça da base B, longe do jogador, não pode ser pega", not r["ok"], r["motivo"])
	_rede.pedir_posicao(_spawn + Vector3(-200.0, 0.0, 0.0))
	var rp := await _resposta("posicao")
	_check("teleporte: posição a 200 m do ponto anterior é recusada", not rp["ok"], rp["motivo"])
	_rede.pedir_posicao(_spawn)

	var perto := _pecas_perto(_spawn, 5.0)
	var pegou_todas := tem_pecas and perto.size() >= 3
	for id in perto:
		_rede.pedir_pegar(id)
		var a := await _resposta("pegar")
		_rede.pedir_instalar()
		var b := await _resposta("instalar")
		pegou_todas = pegou_todas and a["ok"] and b["ok"]
	_check("peças: o motorista pega e instala as três obrigatórias", pegou_todas, "%d peças perto" % perto.size())

	_rede.pedir_ligar()
	var rl := await _resposta("ligar")
	_check("ignição: o motorista liga com as três peças", rl["ok"], rl["motivo"])
	var ligou := await _esperar(func() -> bool: return _caminhao_estado() == ComboioVeiculo.Estado.LIGADO)
	_check("ignição: o caminhão fica LIGADO", ligou)

	# dirigir para a frente (+Z, o sentido do empuxo do caminhão) até a zona, que está 38 m ao norte
	var inicio := Time.get_ticks_msec()
	while not _fim() and float(Time.get_ticks_msec() - inicio) < 90000.0:
		_rede.pedir_dirigir(1.0, 0.0, 0.0)
		await process_frame
	_check("extração: o motorista leva o caminhão à zona e o time A vence",
		_fim() and _vencedor() == 0, "fase %d vencedor %d, caminhão em %s a %.2f m/s, estado %d" % [
			int(_estado.get("fase", -1)), _vencedor(), str(_caminhao_pos()), _caminhao_velocidade(), _caminhao_estado()])


## Time B: recusas de alcance, de ignição sem peças e de direção sem ser o motorista; espera o fim.
func _jogar_sem_motorista() -> void:
	_rede.pedir_posicao(_spawn)
	await _esperar(func() -> bool: return _pecas_perto(_spawn, 8.0).size() >= 1)
	var perto := _pecas_perto(_spawn, 8.0)
	if perto.size() > 0:
		_rede.pedir_pegar(perto[0])
		var rp := await _resposta("pegar")
		_check("alcance: o jogador do time B não pega peça fora do seu alcance", not rp["ok"], rp["motivo"])
	_rede.pedir_ligar()
	var rl := await _resposta("ligar")
	_check("ignição: quem não tem as peças não liga o caminhão", not rl["ok"], rl["motivo"])

	await _esperar(func() -> bool: return _caminhao_estado() == ComboioVeiculo.Estado.LIGADO)
	_rede.pedir_dirigir(1.0, 0.0, 0.0)
	var rd := await _resposta("dirigir")
	_check("direção: quem não ligou o caminhão não dirige", not rd["ok"], rd["motivo"])

	var fim := await _esperar(func() -> bool: return _fim(), 120.0)
	_check("fim: o time B vê a partida acabar com vitória do time A", fim and _vencedor() == 0,
		"vencedor %d" % _vencedor())


func _caminhao_pos() -> Vector3:
	return (_estado.get("caminhao", {}) as Dictionary).get("pos", Vector3.ZERO)


func _caminhao_velocidade() -> float:
	return float((_estado.get("caminhao", {}) as Dictionary).get("velocidade", -1.0))


func _caminhao_estado() -> int:
	return int((_estado.get("caminhao", {}) as Dictionary).get("estado", -1))


func _fim() -> bool:
	return int(_estado.get("fase", -1)) == ComboioPartida.Fase.ENCERRADA


func _vencedor() -> int:
	return int(_estado.get("vencedor", -9))


func _pecas_perto(centro: Vector3, raio: float) -> Array:
	var ids: Array = []
	for p in _estado.get("pecas", []):
		var pos: Vector3 = p["pos"]
		if pos.distance_to(centro) <= raio:
			ids.append(int(p["id"]))
	return ids


func _peca_mais_longe(centro: Vector3) -> int:
	var melhor := -1
	var melhor_d := -1.0
	for p in _estado.get("pecas", []):
		var pos: Vector3 = p["pos"]
		var d := pos.distance_to(centro)
		if d > melhor_d:
			melhor_d = d
			melhor = int(p["id"])
	return melhor
