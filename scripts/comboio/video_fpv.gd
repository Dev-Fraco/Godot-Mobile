class_name ComboioVideoFpv
extends RefCounted
## Parâmetros do vídeo analógico de FPV (shaders/video_analogico.gdshader), calculados a partir do estado do enlace.
## Funções puras: o jogo lê o drone e aplica o dicionário no shader. Também guarda a zona de interferência do mapa.

const DISTANCIA_LIMITE := 3000.0   # igual a ComboioDrone.SINAL_LIMITE_M (o teste confere)
const ZONA_NUCLEO := 55.0         # m do centro da cidade: interferência cheia
const ZONA_FIM := 85.0            # m do centro da cidade: a interferência acaba aqui
const LUZ_ESCURO := 0.35          # luz do cenário abaixo disso a imagem cai para preto e branco


## Interferência de 0 a 1 num ponto do mapa: zona na cidade (rádios e torres), com borda suave.
static func interferencia_em(ponto: Vector3) -> float:
	var d := Vector2(ponto.x, ponto.z).distance_to(ComboioCidade.CENTRO)
	return 1.0 - smoothstep(ZONA_NUCLEO, ZONA_FIM, d)


## Valores do shader para o estado atual: sinal (0 a 1), distância do controle (m), interferência (0 a 1), pulso de
## choque (0 a 1) e luz do cenário (0 escuro a 1 dia). O tempo é do jogo, não entra aqui.
static func parametros(sinal: float, distancia: float, interferencia: float, impacto: float, luz: float) -> Dictionary:
	var s := clampf(sinal, 0.0, 1.0)
	var dn := clampf(distancia / DISTANCIA_LIMITE, 0.0, 1.0)
	var inter := clampf(interferencia, 0.0, 1.0)
	var pulso := clampf(impacto, 0.0, 1.0)
	var claridade := clampf(luz, 0.0, 1.0)
	var fraco := 1.0 - s
	return {
		"desfoque": 0.6 + 1.4 * fraco,
		"barril": 0.14,
		"vinheta": 0.35 + 0.25 * fraco,
		"contraste": 1.25,
		"saturacao": clampf(0.9 - 0.6 * fraco - 0.3 * inter, 0.0, 1.0),
		"pb": maxf(clampf((0.4 - s) * 2.5, 0.0, 1.0), clampf((LUZ_ESCURO - claridade) / LUZ_ESCURO, 0.0, 1.0)),
		"ruido": clampf(0.04 + 0.35 * fraco + 0.25 * dn + 0.3 * inter + 0.5 * pulso, 0.0, 1.0),
		"scan": 0.12 + 0.1 * fraco,
		"falha_p": 1.0 if s < 0.05 else clampf((0.5 - s) * 1.6, 0.0, 1.0),
		"tremor": clampf(maxf(0.0, 0.6 - s) * 2.0 + 0.5 * pulso, 0.0, 1.0),
		"tom": 0.5,
	}
