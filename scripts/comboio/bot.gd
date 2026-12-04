class_name ComboioBot
extends Target
## Bot do Comboio Fantasma: um soldado a pé do time B. Decide com o cérebro (bot_cerebro.gd) e age como um jogador: vê dentro
## de um cone e com linha de visão, tem tempo de reação e a mira estabiliza, ouve tiros, lembra onde viu o inimigo e avisa o
## time (equipe_bots.gd), pega peça, leva ao carro, instala, liga, dirige e atira no jogador. Tem personalidade própria.
## Não tem drone: só o jogador humano lança. Morre com tiro ou explosão (drone e carro), larga a peça que carrega e reaparece
## na base depois de RESPAWN_BOT_S. Ao dirigir, fica invisível dentro do carro e acompanha a posição dele.

const VIDA_BOT := 70.0               # o jogador tem 200; um drone que estoura a até ~0,9 m dos pés do bot mata
const RESPAWN_BOT_S := 10.0
const VELOC_ANDAR := 2.8             # m/s
const VELOC_CORRER := 5.0
const ALTURA_OLHO := 1.6
const ALCANCE_VISAO := 70.0
const COS_CONE_VISAO := 0.4226       # cosseno de 65°: o cone de visão tem 130° no total
const DIST_OUVIR := 45.0             # m: tiro mais longe que isso não é ouvido
const MEMORIA_S := 12.0              # s que o time lembra onde viu o inimigo
const TEMPO_MIRAR := 0.9             # s seguidos vendo o inimigo até a mira estabilizar
const TEMPO_MINIMO_ACAO := 1.5       # s: uma ação dura pelo menos isso (não muda de ideia a cada quadro)
const RAJADA_MIN := 3
const RAJADA_MAX := 6
const CADENCIA := 0.2                # s entre tiros de uma rajada
const PAUSA_MIN := 0.7               # s parado entre rajadas
const PAUSA_MAX := 1.3
const DANO_TORSO := 9.0
const DANO_CABECA := 30.0
const CHANCE_CABECA := 0.1           # fração dos tiros que miram a cabeça
const DANO_CARRO := 14.0             # dano de um tiro certeiro numa zona do carro
const DIST_PEGAR := 1.8              # m da peça para pegar
const DIST_INSTALAR := 3.0           # m do centro do carro (a partida aceita até 3,5 m)
const DIST_INSTALAR_3D := 2.8        # m, em 3D (pé do bot até o centro do carro): a partida aceita até 3,5 m
const ATRASO_PEGAR := 0.6            # s agachado para pegar a peça
const ATRASO_INSTALAR := 0.9         # s para instalar a peça no carro
const DIST_TIRO_PREFERIDA := 24.0    # m: o bot procura ficar nessa distância do inimigo para atirar
const RAIO_PATRULHA := 12.0          # m em volta da base
const DIST_PROTEGER := 7.0           # m do carro quando está protegendo

var id := 0
var time := 1
var base := Vector2.ZERO
var coragem := 0.5
var reacao := 0.5
var precisao := 0.7
var jogo: ComboioJogo
var vivo := true
var no_carro := false

var _human: AnimCharacter
var _rng := RandomNumberGenerator.new()
var _acao := ComboioBotCerebro.Acao.PATRULHAR
var _acao_t := 0.0
var _pensar_t := 0.0
var _vis := false                    # vê o inimigo agora
var _visto_t := 0.0                  # s seguidos vendo o inimigo (estabilidade da mira)
var _reacao_t := 0.0                 # s que faltam para poder atirar depois de avistar
var _rajada := 0
var _cadencia_t := 0.0
var _pausa := 0.0
var _caminho := PackedVector2Array()
var _caminho_i := 0
var _caminho_t := 0.0
var _destino := Vector2.ZERO
var _destino_ok := false
var _ocioso_t := 0.0
var _ultimo_xz := Vector2.ZERO
var _parado_t := 0.0
var _peca: ComboioPeca = null
var _atraso := -1.0                  # s de ação lenta (pegar, instalar); -1 = ainda não começou
var _velocidade := 0.0
var _cobertura := Vector2.ZERO
var _cobertura_ok := false
var _cobertura_t := 0.0
var _lado := 1.0                     # lado do passo lateral quando mantém distância
var _lado_t := 0.0
var _ponto_guarda := Vector2.ZERO    # ponto em volta do carro onde o bot fica de guarda
var _proteger_t := 0.0
var _delta := 0.016
var _rota: ComboioMotoristaBot = null
var _ultima_origem: Object = null   # quem causou a explosão que está ferindo o bot agora (para o abate do drone)


## Liga o bot ao jogo. Chamar antes de adicionar à cena. A semente define a personalidade e os sorteios.
func configurar(j: ComboioJogo, id_: int, time_: int, base_: Vector2, semente: int) -> void:
	jogo = j
	id = id_
	time = time_
	base = base_
	_rng.seed = semente
	var pers := ComboioBotCerebro.personalidade(_rng)
	coragem = pers.coragem
	reacao = pers.reacao
	precisao = pers.precisao
	_ultimo_xz = base_


func _ready() -> void:
	super._ready()
	hp = VIDA_BOT
	# o Target monta caixas de visual; o bot usa o personagem articulado, então as caixas ficam escondidas
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
	_human = AnimCharacter.new()
	add_child(_human)
	_human.set_weapon_config(load("res://resources/armas/rifle_assalto.tres") as WeaponConfig)
	add_to_group(&"alvo_explosao")


func _physics_process(delta: float) -> void:
	if jogo == null or not vivo:
		return
	_delta = delta
	var agora := jogo.partida.tempo
	if no_carro:
		_dirigir(delta)
		return
	_sentir(delta, agora)
	_pensar_t -= delta
	_acao_t += delta
	if _pensar_t <= 0.0:
		_pensar_t = 0.3 + _rng.randf() * 0.2
		_pensar(agora)
	_agir(delta, agora)
	_atirar(delta, agora)
	jogo.partida.atualizar_posicao(id, global_position)
	_animar()


# ---------- sentidos ----------

## Vê o inimigo (cone e linha livre)? Acumula o tempo de mira e a reação. Avisa o time quando vê.
func _sentir(delta: float, agora: float) -> void:
	if not jogo.alvo_ativo():
		_vis = false
		_visto_t = 0.0
		return
	var alvo_no := jogo.alvo_no()
	var ponto := jogo.alvo_torso()
	var olho := global_position + Vector3.UP * ALTURA_OLHO
	var vis := _ve(olho, ponto, alvo_no)
	if vis:
		if not _vis:
			_reacao_t = reacao * _rng.randf_range(0.8, 1.2)
		_reacao_t = maxf(0.0, _reacao_t - delta)
		_visto_t += delta
		jogo.equipe_b.avistar(ponto, agora)
	else:
		_visto_t = maxf(0.0, _visto_t - 2.0 * delta)
	_vis = vis


func _ve(olho: Vector3, ponto: Vector3, alvo_no: Node3D) -> bool:
	var para := ponto - olho
	var dist := para.length()
	if dist > ALCANCE_VISAO or dist < 0.01:
		return false
	var frente := -global_transform.basis.z
	if para.normalized().dot(frente) < COS_CONE_VISAO:
		return false
	var q := PhysicsRayQueryParameters3D.create(olho, ponto, 1 | 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var col: Object = hit.collider
	return col == alvo_no or (col is Node and alvo_no.is_ancestor_of(col as Node))


# ---------- decisão ----------

## Pergunta ao cérebro o que fazer e troca de ação, respeitando a duração mínima (salvo quando é urgente).
func _pensar(agora: float) -> void:
	var carro := jogo.partida.carro_do(time)
	if carro == null:
		return
	var dono := jogo.partida.time_do_carro
	var p := {}
	p["vida"] = hp / VIDA_BOT
	p["coragem"] = coragem
	p["carregando"] = carregando_peca()
	p["dist_peca"] = _dist_peca_livre()
	p["carro_nosso"] = dono == -1 or dono == time
	p["pecas_no_carro"] = carro.pecas.size()
	p["carro_ligado"] = carro.estado == ComboioVeiculo.Estado.LIGADO or carro.estado == ComboioVeiculo.Estado.LIGANDO
	p["motorista"] = jogo.equipe_b.motorista == id
	p["inimigo_visivel"] = _vis
	p["dist_inimigo"] = _dist_alvo()
	p["inimigo_perto_do_carro"] = jogo.alvo_ativo() and jogo.alvo_torso().distance_to(carro.global_position) < 25.0
	p["ouviu"] = jogo.equipe_b.tem_som(agora, 12.0) and _xz(jogo.equipe_b.ultimo_som).distance_to(_xz(global_position)) < DIST_OUVIR
	p["lembrado"] = jogo.equipe_b.tem_aviso(agora, MEMORIA_S)
	var nova := ComboioBotCerebro.decidir(p)
	if nova == _acao:
		return
	var urgente := nova == ComboioBotCerebro.Acao.COBERTURA or nova == ComboioBotCerebro.Acao.ATACAR
	if urgente or _acao_t >= TEMPO_MINIMO_ACAO or _acao == ComboioBotCerebro.Acao.PATRULHAR:
		_trocar_acao(nova)


func _trocar_acao(nova: int) -> void:
	if _acao == ComboioBotCerebro.Acao.PEGAR_PECA and nova != ComboioBotCerebro.Acao.PEGAR_PECA:
		jogo.equipe_b.liberar(id)
		_peca = null
	_acao = nova
	_acao_t = 0.0
	_destino_ok = false
	_caminho = PackedVector2Array()
	_atraso = -1.0
	_cobertura_ok = false
	if nova == ComboioBotCerebro.Acao.PEGAR_PECA:
		var peca := _peca_livre_mais_perto()
		if peca == null or not jogo.equipe_b.reservar(id, peca):
			_acao = ComboioBotCerebro.Acao.PATRULHAR
			return
		_peca = peca


# ---------- ações ----------

func _agir(delta: float, agora: float) -> void:
	var carro := jogo.partida.carro_do(time)
	if carro == null:
		return
	match _acao:
		ComboioBotCerebro.Acao.PATRULHAR:
			_patrulhar(delta)
		ComboioBotCerebro.Acao.PEGAR_PECA:
			_pegar(delta)
		ComboioBotCerebro.Acao.LEVAR_PECA:
			_levar(delta, carro)
		ComboioBotCerebro.Acao.LIGAR_CARRO:
			_ligar(delta, carro)
		ComboioBotCerebro.Acao.PROTEGER_CARRO:
			_proteger(delta, carro)
		ComboioBotCerebro.Acao.ATACAR:
			_atacar(delta, agora)
		ComboioBotCerebro.Acao.COBERTURA:
			_cobrir(delta)
		ComboioBotCerebro.Acao.PROCURAR:
			_procurar(delta, agora)
		_:
			_velocidade = 0.0


func _patrulhar(delta: float) -> void:
	if _ocioso_t > 0.0:
		_ocioso_t -= delta
		_olhar_em_volta(delta)
		_velocidade = 0.0
		return
	if not _destino_ok:
		var ang := _rng.randf() * TAU
		_destino = base + Vector2(cos(ang), sin(ang)) * RAIO_PATRULHA * sqrt(_rng.randf())
		_destino_ok = true
	if _andar_para(_destino, VELOC_ANDAR, delta, 1.0):
		_destino_ok = false
		_ocioso_t = _rng.randf_range(2.0, 5.0)


func _pegar(delta: float) -> void:
	if _peca == null or not is_instance_valid(_peca) or not jogo.partida.pecas_soltas.has(_peca):
		_trocar_acao(ComboioBotCerebro.Acao.PATRULHAR)
		return
	if _andar_para(_xz(_peca.global_position), VELOC_ANDAR, delta, DIST_PEGAR * 0.6):
		if _atraso < 0.0:
			_atraso = ATRASO_PEGAR
		_atraso -= delta
		if _atraso <= 0.0:
			_atraso = -1.0
			if jogo.partida.pegar_peca(id, _peca):
				jogo.equipe_b.liberar(id)
				_peca = null
			_trocar_acao(ComboioBotCerebro.Acao.PATRULHAR)


func _levar(delta: float, carro: ComboioVeiculo) -> void:
	if _andar_para(_xz(carro.global_position), VELOC_ANDAR, delta, _raio_ate_carro(carro)):
		if _atraso < 0.0:
			_atraso = ATRASO_INSTALAR
		_atraso -= delta
		if _atraso <= 0.0:
			_atraso = -1.0
			jogo.partida.instalar(id)
			_trocar_acao(ComboioBotCerebro.Acao.PATRULHAR)


func _ligar(delta: float, carro: ComboioVeiculo) -> void:
	if _andar_para(_xz(carro.global_position), VELOC_ANDAR, delta, _raio_ate_carro(carro)):
		if jogo.partida.ligar(id):
			_entrar_no_carro()
		else:
			_trocar_acao(ComboioBotCerebro.Acao.PROTEGER_CARRO)


func _proteger(delta: float, carro: ComboioVeiculo) -> void:
	_proteger_t -= delta
	if _proteger_t <= 0.0 or not _destino_ok:
		var ang := _rng.randf() * TAU
		var perto := _xz(carro.global_position)
		_ponto_guarda = perto + Vector2(cos(ang), sin(ang)) * DIST_PROTEGER
		_proteger_t = 6.0
		_destino_ok = true
	if _andar_para(_ponto_guarda, VELOC_ANDAR, delta, 1.0):
		_olhar_em_volta(delta)


func _atacar(delta: float, agora: float) -> void:
	if not _vis:
		# sem ver o inimigo: vai até onde o time o viu por último
		if jogo.equipe_b.tem_aviso(agora, MEMORIA_S):
			_andar_para(_xz(jogo.equipe_b.ultimo_avistamento), VELOC_CORRER, delta, 6.0)
		else:
			_velocidade = 0.0
		return
	var alvo := _xz(jogo.alvo_torso())
	var de_alvo := _xz(global_position) - alvo
	var direcao := de_alvo.normalized() if de_alvo.length() > 0.01 else Vector2(1.0, 0.0)
	var d := de_alvo.length()
	if d > DIST_TIRO_PREFERIDA + 6.0:
		_andar_para(alvo + direcao * DIST_TIRO_PREFERIDA, VELOC_CORRER, delta, 2.0)
	elif d < DIST_TIRO_PREFERIDA - 8.0:
		_andar_para(alvo + direcao * DIST_TIRO_PREFERIDA, VELOC_ANDAR, delta, 1.5)
	else:
		# na distância de tiro: anda de lado, trocando de lado de vez em quando (não fica parado como estátua)
		_lado_t -= delta
		if _lado_t <= 0.0:
			_lado = -_lado if _rng.randf() < 0.7 else _lado
			_lado_t = _rng.randf_range(1.0, 2.0)
		var lateral := Vector2(-direcao.y, direcao.x) * _lado
		_passo_direto(lateral, VELOC_ANDAR * 0.5, delta)


func _cobrir(delta: float) -> void:
	var alvo := jogo.alvo_torso()
	_cobertura_t -= delta
	if not _cobertura_ok or _cobertura_t <= 0.0:
		_cobertura = _achar_cobertura(alvo)
		_cobertura_ok = true
		_cobertura_t = 2.0
	_andar_para(_cobertura, VELOC_CORRER, delta, 1.0)


## Ponto perto do bot que fica fora da linha de tiro do inimigo (atrás de algo sólido). Se nenhum serve, fica onde está.
func _achar_cobertura(alvo: Vector3) -> Vector2:
	var origem := _xz(global_position)
	var melhor := origem
	var melhor_d := INF
	for k in 16:
		var ang := float(k) * TAU / 16.0
		for r in [4.0, 7.0, 10.0]:
			var c: Vector2 = origem + Vector2(cos(ang), sin(ang)) * float(r)
			if not jogo.navegacao.livre_em(c):
				continue
			if not _escondido(alvo, c):
				continue
			var d := origem.distance_to(c)
			if d < melhor_d:
				melhor_d = d
				melhor = c
	return melhor


func _escondido(alvo: Vector3, c: Vector2) -> bool:
	var ate := Vector3(c.x, jogo.cenario.terreno.altura_em(c.x, c.y) + 1.2, c.y)
	var q := PhysicsRayQueryParameters3D.create(alvo + Vector3.UP * 1.0, ate, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _procurar(delta: float, agora: float) -> void:
	var ponto := jogo.equipe_b.ultimo_avistamento if jogo.equipe_b.tem_aviso(agora, MEMORIA_S) else jogo.equipe_b.ultimo_som
	if _andar_para(_xz(ponto), VELOC_ANDAR, delta, 4.0):
		_olhar_em_volta(delta)


## Entra no carro depois de ligá-lo: some de vista e passa a dirigir (ver _dirigir).
func _entrar_no_carro() -> void:
	var carro := jogo.partida.carro_do(time)
	no_carro = true
	visible = false
	jogo.equipe_b.motorista = id
	_rota = ComboioMotoristaBot.new(_xz(carro.global_position), ComboioPartida.base_inimiga(time))
	_trocar_acao(ComboioBotCerebro.Acao.DIRIGIR)


## Dirigindo: o bot acompanha o carro e comanda o motorista automático (ComboioMotoristaBot) até o fim da rota.
func _dirigir(delta: float) -> void:
	var carro := jogo.partida.carro_do(time)
	if carro == null or _rota == null:
		return
	global_position = carro.global_position
	_rota.guiar(carro, delta)
	jogo.partida.atualizar_posicao(id, global_position)


# ---------- movimento a pé ----------

## Anda até destino (XZ) pelo caminho da grade, sem atravessar paredes. Retorna true ao chegar a parar_a metros.
func _andar_para(destino: Vector2, velocidade: float, delta: float, parar_a: float) -> bool:
	var xz := _xz(global_position)
	if xz.distance_to(destino) <= parar_a:
		_caminho = PackedVector2Array()
		_velocidade = 0.0
		return true
	_caminho_t -= delta
	if not _destino_ok or destino.distance_to(_destino) > 3.0 or _caminho.is_empty() or _caminho_t <= 0.0:
		_destino = destino
		_destino_ok = true
		_caminho_t = 2.5
		_caminho = jogo.navegacao.caminho(xz, destino) if jogo.navegacao.pronta() else PackedVector2Array()
		if _caminho.is_empty():
			_caminho = PackedVector2Array([xz, destino])   # sem rota na grade: vai reto (pequeno trecho)
		_caminho_i = 1
	while _caminho_i < _caminho.size() - 1 and xz.distance_to(_caminho[_caminho_i]) < 1.0:
		_caminho_i += 1
	var alvo := _caminho[mini(_caminho_i, _caminho.size() - 1)]
	var passo_v := alvo - xz
	var passo := minf(velocidade * delta, passo_v.length())
	if passo_v.length() > 0.0001:
		xz += passo_v.normalized() * passo
	global_position = _no_chao(xz)
	_olhar_xz(passo_v, delta)
	_velocidade = velocidade
	# preso (não saiu do lugar por um tempo): replaneja o caminho
	if xz.distance_to(_ultimo_xz) < 0.02 * delta * 60.0:
		_parado_t += delta
		if _parado_t > 2.0:
			_parado_t = 0.0
			_caminho_t = 0.0
	else:
		_parado_t = 0.0
	_ultimo_xz = xz
	return false


## Um passo direto, sem caminho (passo lateral curto na distância de tiro).
func _passo_direto(dir: Vector2, velocidade: float, delta: float) -> void:
	var xz := _xz(global_position) + dir.normalized() * velocidade * delta
	global_position = _no_chao(xz)
	_olhar_xz(dir, delta)
	_velocidade = velocidade


## Parado, o bot gira a cabeça e o corpo de um lado para o outro, como quem confere os arredores.
func _olhar_em_volta(delta: float) -> void:
	rotation.y += sin(_acao_t * 0.9 + float(id)) * delta * 0.6
	_velocidade = 0.0


## Vira o corpo para a direção (XZ), suavemente. Com o modelo olhando para -Z, o ângulo é atan2(-x, -z).
func _olhar_xz(dir: Vector2, delta: float) -> void:
	if dir.length() < 0.0001:
		return
	var alvo_rot := atan2(-dir.x, -dir.y)
	rotation.y = lerp_angle(rotation.y, alvo_rot, clampf(delta * 8.0, 0.0, 1.0))


# ---------- tiro ----------

func _atirar(delta: float, agora: float) -> void:
	_cadencia_t = maxf(0.0, _cadencia_t - delta)
	if _pausa > 0.0:
		_pausa -= delta
		return
	if not _vis or _reacao_t > 0.0 or not _pode_atirar_agora():
		_rajada = 0
		return
	# mira o inimigo (o corpo acompanha a mira quando ele está à vista)
	var ponto := jogo.alvo_torso()
	var olho := global_position + Vector3.UP * ALTURA_OLHO
	var para := ponto - olho
	if _xz(para).length() > 0.01:
		var alvo_rot := atan2(-para.x, -para.z)
		rotation.y = lerp_angle(rotation.y, alvo_rot, clampf(delta * 10.0, 0.0, 1.0))
	if _rajada <= 0:
		_rajada = _rng.randi_range(RAJADA_MIN, RAJADA_MAX)
		return
	if _cadencia_t > 0.0:
		return
	_cadencia_t = CADENCIA
	_rajada -= 1
	_disparar()
	if _rajada <= 0:
		_pausa = _rng.randf_range(PAUSA_MIN, PAUSA_MAX)


func _pode_atirar_agora() -> bool:
	return _acao == ComboioBotCerebro.Acao.ATACAR or _acao == ComboioBotCerebro.Acao.COBERTURA \
		or _acao == ComboioBotCerebro.Acao.PROTEGER_CARRO or _acao == ComboioBotCerebro.Acao.PROCURAR \
		or _acao == ComboioBotCerebro.Acao.PEGAR_PECA or _acao == ComboioBotCerebro.Acao.LEVAR_PECA


## Um tiro: a chance de acertar cai com a distância e sobe com a mira estabilizada e a precisão do bot. O acerto na pessoa
## vai para jogo.dano_no_jogador; o acerto no carro, para jogo.dano_no_carro (o motorista também sente).
func _disparar() -> void:
	var ponto := jogo.alvo_torso()
	var origem := _human.muzzle_position()
	var dist := origem.distance_to(ponto)
	var estabilidade := clampf(_visto_t / TEMPO_MIRAR, 0.0, 1.0)
	var chance := clampf(1.0 - (dist - 15.0) / 90.0, 0.2, 0.92) * (0.35 + 0.65 * estabilidade) * precisao
	var acertou := _rng.randf() < chance
	var alvo_tiro := ponto
	if not acertou:
		alvo_tiro = ponto + Vector3(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-2.5, 2.5))
	var q := PhysicsRayQueryParameters3D.create(origem, alvo_tiro, 1 | 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var fim: Vector3 = alvo_tiro
	if not hit.is_empty():
		fim = hit.position
	Tracer.spawn(jogo, origem, fim)
	if hit.is_empty() or not acertou:
		return
	var alvo_no := jogo.alvo_no()
	var col: Object = hit.collider
	if not (col == alvo_no or (col is Node and alvo_no.is_ancestor_of(col as Node))):
		return
	if jogo.alvo_esta_no_carro():
		jogo.dano_no_carro(hit.position as Vector3, DANO_CARRO)
	else:
		var cabeca := _rng.randf() < CHANCE_CABECA
		jogo.dano_no_jogador(DANO_CABECA if cabeca else DANO_TORSO, "head" if cabeca else "body")


# ---------- vida e morte ----------

## Dano de explosão (drone ou carro): o mesmo caminho do tiro.
func receber_dano(quantidade: float) -> void:
	take_damage(quantidade)


## Dano de explosão com a origem (o drone ou o carro que explodiu). Se a explosão matar, a origem vira a causa da morte.
func receber_dano_de(quantidade: float, origem: Object) -> void:
	_ultima_origem = origem
	take_damage(quantidade)
	_ultima_origem = null


## Dano de tiro (o jogador acerta o bot pelo corpo, com as hitboxes do Target). Morre quando a vida acaba.
func take_damage(dmg: float) -> void:
	if not vivo or dmg <= 0.0:
		return
	hits_taken += 1
	hp -= dmg
	ShaderFX.hit_flash(_human)
	_pausa = maxf(_pausa, 0.35)   # levou tiro: para um instante, como quem toma susto
	if hp <= 0.0:
		_morrer()


func _morrer() -> void:
	vivo = false
	hp = 0.0
	visible = false
	no_carro = false
	for hb in _hitboxes:
		(hb as StaticBody3D).collision_layer = 0
	_rota = null
	_acao = ComboioBotCerebro.Acao.PATRULHAR
	_caminho = PackedVector2Array()
	jogo.bot_morreu(self, _ultima_origem)
	get_tree().create_timer(RESPAWN_BOT_S).timeout.connect(_renascer)


func _renascer() -> void:
	if not is_inside_tree() or jogo == null:
		return
	vivo = true
	hp = VIDA_BOT
	visible = true
	no_carro = false
	_destino_ok = false
	_ocioso_t = 0.0
	for hb in _hitboxes:
		var sb := hb as StaticBody3D
		sb.collision_layer = HEAD_LAYER if sb.get_meta("region") == "head" else TORSO_LAYER
	global_position = _no_chao(base)
	jogo.partida.atualizar_posicao(id, global_position)


# ---------- consultas ----------

func carregando_peca() -> bool:
	return jogo.partida.peca_carregada(id) != ""


## Peça solta mais perto que ninguém reservou (ou que já é deste bot). null se não há.
func _peca_livre_mais_perto() -> ComboioPeca:
	var melhor: ComboioPeca = null
	var menor := INF
	var xz := _xz(global_position)
	for p in jogo.partida.pecas_soltas:
		var peca := p as ComboioPeca
		if peca == null or not is_instance_valid(peca):
			continue
		var dono := jogo.equipe_b.reservada_por(peca)
		if dono != -1 and dono != id:
			continue
		var d := xz.distance_to(_xz(peca.global_position))
		if d < menor:
			menor = d
			melhor = peca
	return melhor


func _dist_peca_livre() -> float:
	var peca := _peca_livre_mais_perto()
	if peca == null:
		return INF
	return _xz(global_position).distance_to(_xz(peca.global_position))


func _dist_alvo() -> float:
	return global_position.distance_to(jogo.alvo_torso())


func _no_chao(p: Vector2) -> Vector3:
	return Vector3(p.x, jogo.cenario.terreno.altura_em(p.x, p.y), p.y)


## Raio no chão em que o bot para perto do carro. A partida mede em 3D (até o centro do carro), então o raio encolhe
## conforme o centro do carro está mais alto que os pés do bot. Mínimo de 1 m: nunca tenta entrar no carro.
func _raio_ate_carro(carro: ComboioVeiculo) -> float:
	var dv := carro.global_position.y - global_position.y
	return maxf(1.0, sqrt(maxf(0.0, DIST_INSTALAR_3D * DIST_INSTALAR_3D - dv * dv)))


static func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _animar() -> void:
	var mirando := 1.0 if _vis and _reacao_t <= 0.0 else 0.0
	_human.update(_velocidade, false, false, mirando, false)
