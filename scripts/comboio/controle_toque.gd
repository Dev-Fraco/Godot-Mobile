class_name ComboioControleToque
extends RefCounted
## Regras de toque do Comboio Fantasma, sem tela: o vetor de um analógico a partir do toque, e a área que conta como
## toque em cada analógico e botão. O HUD (hud_comboio.gd) usa estas funções, e os testes conferem aqui, sem precisar
## desenhar nada.

const ZONA_MORTA := 0.12                # fração do raio em que o analógico ainda vale zero
const FATOR_CAPTURA_ANALOGICO := 1.3    # o dedo pega o analógico a partir de 1,3 vez o raio desenhado
const FATOR_CAPTURA_BOTAO := 1.15       # e pega o botão a partir de 1,15 vez o raio desenhado


## Vetor do analógico, entre -1 e 1. X cresce para a direita; Y cresce para cima (na tela o Y cresce para baixo, então
## invertemos). Passando do raio, o vetor fica com comprimento 1. Dentro da zona morta vale zero.
static func vetor_analogico(toque: Vector2, centro: Vector2, raio: float) -> Vector2:
	if raio <= 0.0:
		return Vector2.ZERO
	var v := (toque - centro) / raio
	v.y = -v.y
	var m := v.length()
	if m < ZONA_MORTA:
		return Vector2.ZERO
	var forca := (minf(m, 1.0) - ZONA_MORTA) / (1.0 - ZONA_MORTA)
	return v / m * forca


## Se o ponto cai dentro do disco de raio dado.
static func dentro_do_disco(ponto: Vector2, centro: Vector2, raio: float) -> bool:
	return ponto.distance_to(centro) <= raio
