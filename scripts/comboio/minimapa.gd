class_name ComboioMinimapa
extends Control
## Minimapa do Comboio Fantasma: o mapa de 512 m com a estrada, as duas bases, os dois carros e os jogadores. Cada time
## tem uma cor; o jogador local tem um anel branco. As peças não aparecem no minimapa (o enunciado não pede).
## O norte fica para cima e a base A fica embaixo, do lado esquerdo, como na vista de cima do mapa.

const LADO := 512.0                       # lado do mapa (m)
const TAM_PX := 220.0                     # lado do minimapa na tela (px)
const COR_FUNDO := Color(0.03, 0.035, 0.04, 0.72)
const COR_ESTRADA := Color(0.82, 0.82, 0.78, 0.85)
const COR_TEXTO := Color(0.96, 0.96, 0.96, 0.95)

## Cada item é um Dictionary: "pos" (Vector2: x e z no mundo), "cor" (Color), "rotulo" (String); carros têm "rumo" (rad);
## jogadores têm "local" (bool).
var bases: Array = []
var carros: Array = []
var jogadores: Array = []


func _init() -> void:
	custom_minimum_size = Vector2(TAM_PX, TAM_PX)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func atualizar(novas_bases: Array, novos_carros: Array, novos_jogadores: Array) -> void:
	bases = novas_bases
	carros = novos_carros
	jogadores = novos_jogadores
	queue_redraw()


## Ponto do mundo (x, z) para a tela. Z cresce para cima.
func ponto_na_tela(pos: Vector2) -> Vector2:
	var escala := size.x / LADO
	return Vector2(pos.x * escala, size.y - pos.y * escala)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COR_FUNDO)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.6, 0.8, 0.8, 0.5), false, 2.0)
	var fonte := ThemeDB.fallback_font
	for i in range(ComboioEstrada.PONTOS.size() - 1):
		draw_line(ponto_na_tela(ComboioEstrada.PONTOS[i]), ponto_na_tela(ComboioEstrada.PONTOS[i + 1]), COR_ESTRADA, 2.0)
	for b in bases:
		var c := ponto_na_tela(b["pos"])
		draw_circle(c, 9.0, (b["cor"] as Color).darkened(0.35))
		draw_arc(c, 9.0, 0.0, TAU, 32, b["cor"], 2.0)
		draw_string(fonte, c + Vector2(-5.0, 5.0), str(b["rotulo"]), HORIZONTAL_ALIGNMENT_CENTER, 12.0, 12, COR_TEXTO)
	for k in carros.size():
		var car: Dictionary = carros[k]
		var c := ponto_na_tela(car["pos"])
		var rumo: float = car["rumo"]
		var frente := Vector2(sin(rumo), -cos(rumo)) * 9.0
		var lado := Vector2(-frente.y, frente.x) * 0.55
		draw_colored_polygon(PackedVector2Array([c + frente, c - frente * 0.6 + lado, c - frente * 0.6 - lado]), car["cor"])
	for j in jogadores:
		var c := ponto_na_tela(j["pos"])
		draw_circle(c, 5.0, j["cor"])
		if bool(j.get("local", false)):
			draw_arc(c, 8.5, 0.0, TAU, 24, Color.WHITE, 2.0)
