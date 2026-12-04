class_name ComboioHud
extends Control
## HUD do Comboio Fantasma para celular (paisagem). Duas telas, de propósito diferentes:
## - caminhão: painéis âmbar de oficina, um analógico (dirigir) e botões de ação;
## - drone: visão FPV ciana com mira, bateria em anel, sinal, um analógico (subir, descer e deslizar), FRENTE segurado,
##   MARCAR, DETONAR e VOLTAR. Arrastar na tela, fora dos controles, gira a câmera.
## O HUD não guarda regra de jogo. Recebe números prontos do ComboioJogo (atualizar_caminhao, atualizar_drone) e devolve
## os toques como sinais. Posições são frações da tela, como no HUD do jogo principal.

signal acao_pressionada(id: String)
signal acao_solta(id: String)
signal analogico_mudou(id: String, valor: Vector2)
signal olhar_arrastado(delta: Vector2)   # arrasto na visão do drone, fora dos controles: delta em pixels

enum Modo { CAMINHAO, DRONE }

const COR_CAMINHAO := Color(1.0, 0.62, 0.1)
const COR_DRONE := Color(0.3, 0.95, 1.0)
const COR_ALERTA := Color(1.0, 0.3, 0.25)
const COR_OK := Color(0.5, 1.0, 0.55)
const COR_TEXTO := Color(0.96, 0.96, 0.96)
const COR_APAGADA := Color(0.6, 0.6, 0.62)
const COR_FUNDO := Color(0.03, 0.035, 0.04, 0.72)
const NOMES_ZONAS := ["FRENTE · BAT", "TRASEIRA · COMB", "ESQUERDA · BOB", "DIREITA"]   # mesma ordem de ComboioVeiculo.Zona
const PECAS_CHIPS := [["bateria", "BAT"], ["bobina", "BOB"], ["combustivel", "COMB"], ["alternador", "ALT"], ["radiador", "RAD"]]
const ROTULOS := {"drone": "DRONE", "sair": "SAIR", "reparar": "REPARAR", "detonar": "DETONAR", "voltar": "VOLTAR", "frente": "FRENTE", "marcar": "MARCAR"}
const COR_MARCA := Color(1.0, 0.55, 0.2)   # oponentes marcados pelo drone
const TEMPO_AVISO := 3.0

var modo: int = Modo.CAMINHAO
var _c: Dictionary = {}
var _d: Dictionary = {}
var _aviso := ""
var _aviso_t := 0.0
var _fim := ""
var _ponteiros := {}      # índice do toque -> {"tipo": "analogico" | "botao", "id": String}
var _pressionados := {}   # id do botão -> true enquanto o dedo está nele
var _valores := {}        # id do analógico -> valor atual, para desenhar o topo do analógico
var _fonte: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fonte = get_theme_default_font()


func _process(delta: float) -> void:
	if _aviso_t > 0.0:
		_aviso_t -= delta
	queue_redraw()


# ---------- API usada pelo ComboioJogo ----------

## Troca a tela. Os toques pendentes são descartados, porque os botões mudam de lugar.
func mostrar(novo_modo: int) -> void:
	modo = novo_modo
	_ponteiros.clear()
	_pressionados.clear()
	_valores.clear()


func atualizar_caminhao(dados: Dictionary) -> void:
	_c = dados


func atualizar_drone(dados: Dictionary) -> void:
	_d = dados


## Mostra uma linha de aviso (resultado de uma ação) por alguns segundos.
func mostrar_aviso(texto: String) -> void:
	_aviso = texto
	_aviso_t = TEMPO_AVISO


## Tela de fim de partida. Um toque em qualquer lugar emite acao_pressionada("menu").
func mostrar_fim(texto: String) -> void:
	_fim = texto


# ---------- toques ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := make_input_local(event) as InputEventScreenTouch
		tocar(t.index, t.position, t.pressed)
	elif event is InputEventScreenDrag:
		var g := make_input_local(event) as InputEventScreenDrag
		arrastar(g.index, g.position)


## Entrada de um toque (posição em pixels do HUD). Os testes chamam esta função direto.
func tocar(indice: int, posicao: Vector2, pressionado: bool) -> void:
	if pressionado:
		_toque_inicio(indice, posicao)
	else:
		_toque_fim(indice)


## Dedo em movimento. Só mexe no analógico que ele começou a tocar.
func arrastar(indice: int, posicao: Vector2) -> void:
	if not _ponteiros.has(indice):
		return
	var p: Dictionary = _ponteiros[indice]
	if p["tipo"] == "analogico":
		_mover_analogico(p["id"], posicao)
	elif p["tipo"] == "olhar":
		var delta: Vector2 = posicao - p["ultimo"]
		p["ultimo"] = posicao
		olhar_arrastado.emit(delta)


func _toque_inicio(indice: int, posicao: Vector2) -> void:
	if _fim != "":
		acao_pressionada.emit("menu")   # com a partida acabada, qualquer toque só volta ao menu
		return
	var lay := layout(modo, size)
	var analogicos: Dictionary = lay["analogicos"]
	for id in analogicos:
		var a: Dictionary = analogicos[id]
		if _analogico_em_uso(id):
			continue
		if ComboioControleToque.dentro_do_disco(posicao, a["centro"], a["raio"] * ComboioControleToque.FATOR_CAPTURA_ANALOGICO):
			_ponteiros[indice] = {"tipo": "analogico", "id": id}
			_mover_analogico(id, posicao)
			return
	var botoes: Dictionary = lay["botoes"]
	for id in botoes:
		var b: Dictionary = botoes[id]
		if _pressionados.has(id):
			continue
		if ComboioControleToque.dentro_do_disco(posicao, b["centro"], b["raio"] * ComboioControleToque.FATOR_CAPTURA_BOTAO):
			_pressionados[id] = true
			_ponteiros[indice] = {"tipo": "botao", "id": id}
			acao_pressionada.emit(id)
			return
	# na visão do drone, qualquer toque fora dos controles gira a câmera (arrastar)
	if modo == Modo.DRONE:
		_ponteiros[indice] = {"tipo": "olhar", "ultimo": posicao}


func _toque_fim(indice: int) -> void:
	if not _ponteiros.has(indice):
		return
	var p: Dictionary = _ponteiros[indice]
	_ponteiros.erase(indice)
	if p["tipo"] == "analogico":
		_valores[p["id"]] = Vector2.ZERO
		analogico_mudou.emit(p["id"], Vector2.ZERO)
	elif p["tipo"] == "botao":
		_pressionados.erase(p["id"])
		acao_solta.emit(p["id"])


func _mover_analogico(id: String, posicao: Vector2) -> void:
	var a: Dictionary = layout(modo, size)["analogicos"][id]
	var v := ComboioControleToque.vetor_analogico(posicao, a["centro"], a["raio"])
	_valores[id] = v
	analogico_mudou.emit(id, v)


func _analogico_em_uso(id: String) -> bool:
	for p in _ponteiros.values():
		if p["tipo"] == "analogico" and p["id"] == id:
			return true
	return false


# ---------- layout e textos (estáticos: os testes usam direto) ----------

## Centros e raios, em pixels, dos analógicos e dos botões de cada tela, para uma tela de tamanho dado.
static func layout(novo_modo: int, tela: Vector2) -> Dictionary:
	var w := tela.x
	var h := tela.y
	var r := 0.075 * h
	var rj := 0.19 * h
	if novo_modo == Modo.DRONE:
		return {
			"analogicos": {
				"voo": {"centro": Vector2(0.12 * w, 0.70 * h), "raio": rj},
			},
			"botoes": {
				"detonar": {"centro": Vector2(0.50 * w, 0.78 * h), "raio": 0.1 * h},
				"voltar": {"centro": Vector2(0.36 * w, 0.82 * h), "raio": r},
				"frente": {"centro": Vector2(0.88 * w, 0.76 * h), "raio": 0.1 * h},
				"marcar": {"centro": Vector2(0.88 * w, 0.52 * h), "raio": r},
			},
		}
	return {
		"analogicos": {
			"principal": {"centro": Vector2(0.12 * w, 0.70 * h), "raio": rj},
		},
		"botoes": {
			"ligar": {"centro": Vector2(0.93 * w, 0.50 * h), "raio": r},
			"drone": {"centro": Vector2(0.80 * w, 0.50 * h), "raio": r},
			"sair": {"centro": Vector2(0.93 * w, 0.72 * h), "raio": r},
			"reparar": {"centro": Vector2(0.80 * w, 0.90 * h), "raio": r},
		},
	}


static func texto_velocidade(metros_por_s: float) -> String:
	return "%d km/h" % roundi(metros_por_s * 3.6)


## Tempo que falta, em mm:ss. Arredonda para cima (no último segundo ainda mostra 00:01).
static func texto_tempo(segundos: float) -> String:
	var s := maxi(0, ceili(segundos))
	return "%02d:%02d" % [s / 60, s % 60]


static func texto_distancia(metros: float) -> String:
	if metros >= 1000.0:
		return "%.1f km" % (metros / 1000.0)
	return "%d m" % roundi(metros)


static func texto_estado(estado: int) -> String:
	if estado == ComboioVeiculo.Estado.LIGANDO:
		return "LIGANDO"
	if estado == ComboioVeiculo.Estado.LIGADO:
		return "LIGADO"
	if estado == ComboioVeiculo.Estado.DESTRUIDO:
		return "DESTRUÍDO"
	return "DESLIGADO"


static func cor_vida(vida: float) -> Color:
	if vida >= 60.0:
		return COR_OK
	if vida >= 30.0:
		return COR_CAMINHAO
	return COR_ALERTA


# ---------- desenho ----------

func _draw() -> void:
	if modo == Modo.DRONE:
		_desenhar_drone()
	else:
		_desenhar_caminhao()
	if _aviso != "" and _aviso_t > 0.0:
		var alfa := clampf(_aviso_t / 0.6, 0.0, 1.0)
		_texto_no_centro(_aviso, 0.5 * size.x, 0.6 * size.y, _f(0.034), _cor_a(COR_TEXTO, alfa))
	if _fim != "":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.72), true)
		_texto_no_centro(_fim, 0.5 * size.x, 0.45 * size.y, _f(0.07), COR_TEXTO)
		_texto_no_centro("toque na tela para voltar ao menu", 0.5 * size.x, 0.56 * size.y, _f(0.035), COR_CAMINHAO)


func _desenhar_caminhao() -> void:
	var w := size.x
	var h := size.y
	var cor := COR_CAMINHAO
	var lay := layout(Modo.CAMINHAO, size)

	# velocidade, estado e peças instaladas
	var p := Rect2(0.02 * w, 0.03 * h, 0.23 * w, 0.27 * h)
	_painel(p, cor)
	var x := p.position.x + 0.015 * w
	_texto(Vector2(x, p.position.y + 0.07 * h), "VELOCIDADE", _f(0.03), cor)
	_texto(Vector2(x, p.position.y + 0.15 * h), texto_velocidade(float(_c.get("velocidade", 0.0))), _f(0.075), COR_TEXTO)
	var estado := int(_c.get("estado", ComboioVeiculo.Estado.DESLIGADO))
	_texto(Vector2(x, p.position.y + 0.205 * h), texto_estado(estado), _f(0.036), _cor_estado(estado))
	var instaladas: Array = _c.get("pecas", [])
	for i in PECAS_CHIPS.size():
		var nome: String = PECAS_CHIPS[i][0]
		var ok := instaladas.has(nome)
		var r := Rect2(x + i * 0.043 * w, p.position.y + 0.225 * h, 0.039 * w, 0.03 * h)
		draw_rect(r, _cor_a(COR_OK, 0.8) if ok else _cor_a(COR_ALERTA, 0.5), ok)
		_texto_no_centro_rect(PECAS_CHIPS[i][1], r, _f(0.024), COR_TEXTO if ok else COR_APAGADA)

	# tempo da partida e extração
	var t := Rect2(0.37 * w, 0.03 * h, 0.26 * w, 0.2 * h)
	_painel(t, cor)
	var cx := t.position.x + t.size.x * 0.5
	_texto_no_centro("TEMPO", cx, t.position.y + 0.06 * h, _f(0.03), cor)
	_texto_no_centro(texto_tempo(float(_c.get("tempo_restante", 0.0))), cx, t.position.y + 0.14 * h, _f(0.075), COR_TEXTO)
	var na_zona := bool(_c.get("na_zona", false))
	var ligado := bool(_c.get("ligado", false))
	var linha := "BASE INIMIGA a %s" % texto_distancia(float(_c.get("distancia_zona", 0.0)))
	var cor_linha := COR_TEXTO
	if na_zona and estado == ComboioVeiculo.Estado.LIGADO:
		linha = "NA BASE INIMIGA · motor ligado: vence!"
		cor_linha = COR_OK
	elif na_zona:
		linha = "NA BASE INIMIGA · ligue o motor"
		cor_linha = COR_CAMINHAO
	elif ligado:
		linha = "motor ligado · leve à base inimiga"
	_texto_no_centro(linha, cx, t.position.y + 0.19 * h, _f(0.03), cor_linha)

	# vida das zonas
	var z := Rect2(0.75 * w, 0.03 * h, 0.23 * w, 0.27 * h)
	_painel(z, cor)
	_texto(Vector2(z.position.x + 0.015 * w, z.position.y + 0.07 * h), "CAMINHÃO", _f(0.03), cor)
	var vida: Array = _c.get("vida", [100.0, 100.0, 100.0, 100.0])
	var reparando := int(_c.get("reparando", -1))
	for i in NOMES_ZONAS.size():
		var y := z.position.y + (0.11 + i * 0.04) * h
		var cor_linha_z := COR_OK if reparando == i else COR_TEXTO
		_texto(Vector2(z.position.x + 0.015 * w, y + 0.025 * h), NOMES_ZONAS[i], _f(0.026), cor_linha_z)
		var barra := Rect2(z.position.x + 0.13 * w, y + 0.008 * h, 0.07 * w, 0.02 * h)
		draw_rect(barra, Color(0.0, 0.0, 0.0, 0.5), true)
		var v := float(vida[i])
		draw_rect(Rect2(barra.position, Vector2(barra.size.x * clampf(v / 100.0, 0.0, 1.0), barra.size.y)), cor_vida(v), true)
		_texto(Vector2(barra.end.x + 0.008 * w, y + 0.025 * h), "%d" % roundi(v), _f(0.026), COR_TEXTO)

	# analógico e botões
	_desenhar_analogico("principal", lay["analogicos"]["principal"], "DIRIGIR · cima acelera, baixo freia", cor)
	var botoes: Dictionary = lay["botoes"]
	for id in botoes:
		_desenhar_botao(id, botoes[id], cor)

	# carga e aviso
	var carregando := String(_c.get("carregando", ""))
	if carregando != "":
		_texto_no_centro("carregando: %s" % carregando, 0.5 * w, 0.9 * h, _f(0.032), COR_TEXTO)


func _desenhar_drone() -> void:
	var w := size.x
	var h := size.y
	var cor := COR_DRONE
	var mira := Vector2(0.5 * w, 0.5 * h)
	# moldura fina de FPV e mira no centro
	draw_rect(Rect2(0.012 * w, 0.012 * h, 0.976 * w, 0.976 * h), _cor_a(cor, 0.35), false, 2.0)
	draw_arc(mira, 0.045 * h, 0.0, TAU, 40, _cor_a(cor, 0.9), 2.0)
	for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(mira + dir * 0.065 * h, mira + dir * 0.1 * h, _cor_a(cor, 0.9), 2.0)

	# bateria em anel, à esquerda
	var bateria := float(_d.get("bateria", 0.0))
	var bateria_total := maxf(0.001, float(_d.get("bateria_total", 60.0)))
	var frac := clampf(bateria / bateria_total, 0.0, 1.0)
	# bateria: ícone com a carga em porcentagem (no lugar do cronômetro de segundos)
	var bx := 0.035 * w
	var by := 0.11 * h
	var bw := 0.12 * w
	var bh := 0.06 * h
	draw_rect(Rect2(bx, by, bw, bh), _cor_a(cor, 0.6), false, 2.0)
	draw_rect(Rect2(bx + bw, by + bh * 0.3, 0.008 * w, bh * 0.4), _cor_a(cor, 0.6), true)
	var cor_bateria := cor if frac > 0.25 else COR_ALERTA
	draw_rect(Rect2(bx + 4.0, by + 4.0, (bw - 8.0) * frac, bh - 8.0), cor_bateria, true)
	_texto(Vector2(bx, by + bh + 0.04 * h), "BATERIA %d%%" % roundi(frac * 100.0), _f(0.03), cor_bateria)

	# sinal do enlace de vídeo (5.8 GHz): quatro barras que caem com a distância e com obstáculos; vínculo embaixo
	var sinal := clampf(float(_d.get("sinal", 1.0)), 0.0, 1.0)
	var vinculo := float(_d.get("vinculo", 0.0))
	var vinculo_total := maxf(0.001, float(_d.get("vinculo_total", 30.0)))
	var s := Rect2(0.74 * w, 0.03 * h, 0.24 * w, 0.15 * h)
	draw_rect(s, _cor_a(cor, 0.35), false, 2.0)
	_texto(Vector2(s.position.x + 0.015 * w, s.position.y + 0.05 * h), "5.8 GHz · CH 1", _f(0.03), cor)
	var cor_sinal := cor if sinal >= 0.35 else COR_ALERTA
	for i in 4:
		var barra_x := s.position.x + (0.015 + i * 0.03) * w
		var altura := (0.03 + i * 0.012) * h
		var base_y := s.position.y + 0.14 * h
		var acesa := sinal >= (i + 0.5) * 0.25
		draw_rect(Rect2(barra_x, base_y - altura, 0.02 * w, altura), cor_sinal if acesa else _cor_a(cor, 0.2), true)
	_texto(Vector2(s.position.x + 0.13 * w, s.position.y + 0.14 * h), "%d%%" % roundi(sinal * 100.0), _f(0.03), COR_TEXTO)
	_texto(Vector2(s.position.x, s.position.y + s.size.y + 0.03 * h), "VÍNCULO %d/%d" % [roundi(vinculo), roundi(vinculo_total)], _f(0.026), COR_TEXTO)
	# distância até o controle (OSD): some junto com o painel do sinal
	var distancia := float(_d.get("distancia", 0.0))
	_texto(Vector2(s.position.x, s.position.y + s.size.y + 0.075 * h), "DISTÂNCIA %d m" % roundi(distancia), _f(0.026), COR_TEXTO)

	# altitude, velocidade, carga
	var alt := float(_d.get("altitude", 0.0))
	var vel := float(_d.get("velocidade", 0.0))
	_texto_no_centro("ALTURA %.1f m · VELOCIDADE %.1f m/s" % [alt, vel], 0.5 * w, 0.07 * h, _f(0.032), cor)
	_texto_no_centro("CARGA de %.0f m de raio" % float(_d.get("raio", 3.0)), 0.5 * w, 0.115 * h, _f(0.026), _cor_a(cor, 0.8))
	if float(_d.get("sinal", 1.0)) < 0.05:
		_texto_no_centro("SEM SINAL", 0.5 * w, 0.2 * h, _f(0.05), COR_ALERTA)
	if not bool(_d.get("controle", true)):
		_texto_no_centro("SEM CONTROLE", 0.5 * w, 0.26 * h, _f(0.05), COR_ALERTA)

	# analógico e botões
	var lay := layout(Modo.DRONE, size)
	var analogicos: Dictionary = lay["analogicos"]
	_desenhar_analogico("voo", analogicos["voo"], "SUBIR · DESCER · DESLIZAR", cor)
	var botoes: Dictionary = lay["botoes"]
	for id in botoes:
		_desenhar_botao(id, botoes[id], COR_ALERTA if id == "detonar" else cor)

	# oponentes marcados: colchetes nos cantos de cada um que está na tela, com a distância
	for marca in _d.get("marcas", []):
		var pos: Vector2 = (marca["pos"] as Vector2) * size
		if pos.x < 0.0 or pos.y < 0.0 or pos.x > w or pos.y > h:
			continue
		var t := 0.035 * h
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var canto := pos + Vector2(sx * t, sy * t)
				draw_line(canto, canto + Vector2(-sx * 0.6 * t, 0.0), COR_MARCA, 3.0)
				draw_line(canto, canto + Vector2(0.0, -sy * 0.6 * t), COR_MARCA, 3.0)
		_texto_no_centro("OPONENTE · %d m" % roundi(float(marca["distancia"])), pos.x, pos.y - 1.6 * t, _f(0.026), COR_MARCA)

	if bool(_d.get("parado", false)):
		_texto_no_centro("PARADO · aperte um controle para voar", 0.5 * w, 0.33 * h, _f(0.04), COR_CAMINHAO)


func _desenhar_analogico(id: String, a: Dictionary, rotulo: String, cor: Color) -> void:
	var centro: Vector2 = a["centro"]
	var raio: float = a["raio"]
	draw_circle(centro, raio, COR_FUNDO)
	draw_arc(centro, raio, 0.0, TAU, 56, _cor_a(cor, 0.6), 3.0)
	var v: Vector2 = _valores.get(id, Vector2.ZERO)
	draw_circle(centro + Vector2(v.x, -v.y) * raio * 0.6, raio * 0.28, _cor_a(cor, 0.85))
	_texto_no_centro(rotulo, centro.x, centro.y + raio + 0.035 * size.y, _f(0.027), cor)


func _desenhar_botao(id: String, b: Dictionary, cor: Color) -> void:
	var centro: Vector2 = b["centro"]
	var raio: float = b["raio"]
	var apertado := _pressionados.has(id)
	draw_circle(centro, raio, _cor_a(cor, 0.6 if apertado else 0.18))
	draw_arc(centro, raio, 0.0, TAU, 48, _cor_a(cor, 0.9), 3.0)
	var fs := _f(0.024)
	_texto_no_centro(_rotulo(id), centro.x, centro.y + fs * 0.35, fs, COR_TEXTO)


func _rotulo(id: String) -> String:
	if id == "ligar":
		return "DESLIGAR" if bool(_c.get("ligado", false)) else "LIGAR"
	return ROTULOS.get(id, id.to_upper())


func _painel(r: Rect2, cor: Color) -> void:
	draw_rect(r, COR_FUNDO, true)
	draw_rect(r, _cor_a(cor, 0.8), false, 2.0)


func _cor_estado(estado: int) -> Color:
	if estado == ComboioVeiculo.Estado.LIGADO:
		return COR_OK
	if estado == ComboioVeiculo.Estado.LIGANDO:
		return COR_CAMINHAO
	if estado == ComboioVeiculo.Estado.DESTRUIDO:
		return COR_ALERTA
	return COR_APAGADA


func _cor_a(cor: Color, alfa: float) -> Color:
	return Color(cor.r, cor.g, cor.b, cor.a * alfa)


func _f(fracao: float) -> int:
	return maxi(10, roundi(size.y * fracao))


func _texto(pos: Vector2, s: String, fs: int, cor: Color) -> void:
	draw_string(_fonte, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, cor)


## Texto centrado em cx, com a linha de base em y.
func _texto_no_centro(s: String, cx: float, y: float, fs: int, cor: Color) -> void:
	draw_string(_fonte, Vector2(cx - 1000.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, 2000.0, fs, cor)


func _texto_no_centro_rect(s: String, r: Rect2, fs: int, cor: Color) -> void:
	_texto_no_centro(s, r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5 + fs * 0.35, fs, cor)
