class_name ArmaMola
extends RefCounted
## Física da arma na mão: uma mola amortecida em três eixos (x: inclinação, y: guinada, z: rolagem), em radianos.
## A mola puxa a arma de volta ao alvo e tem inércia: quando o corpo gira, a arma fica para trás; quando atira, recebe
## um coice e volta sozinha; quando corre sem mirar, o alvo desce e a arma desce junto. Só o visual: o tiro sai da câmera.
## Padrão de mola e coice inspirado em AceSpectre/GodotProceduralRecoil e Jeh3no/Godot-simple-FPS-weapon-system (ambos MIT).
## O código é escrito do zero; veja docs/creditos_fisica.md.

const RIGIDEZ := 140.0        # rad/s²: quão forte a mola puxa de volta ao alvo
const AMORTECIMENTO := 14.0   # razão de amortecimento ~0,6: volta com uma leve oscilação, como arma real
const LIMITE := 0.35          # rad (~20°) por eixo: a arma nunca sai da mão por mais que isso

var angulo := Vector3.ZERO    # deslocamento atual (rad)
var velocidade := Vector3.ZERO


## Avança a mola um quadro em direção ao alvo (rad). O passo é limitado a 50 ms para um quadro lento não estourar a mola.
func passo(delta: float, alvo: Vector3) -> void:
	var dt := minf(delta, 0.05)
	if dt <= 0.0:
		return
	var aceleracao := -RIGIDEZ * (angulo - alvo) - AMORTECIMENTO * velocidade
	velocidade += aceleracao * dt
	angulo += velocidade * dt
	angulo = Vector3(clampf(angulo.x, -LIMITE, LIMITE), clampf(angulo.y, -LIMITE, LIMITE), clampf(angulo.z, -LIMITE, LIMITE))


## Impulso (rad/s) somado à velocidade da mola: o coice de um tiro.
func empurrar(impulso: Vector3) -> void:
	velocidade += impulso


## Volta à posição de repouso, sem movimento (troca de arma).
func zerar() -> void:
	angulo = Vector3.ZERO
	velocidade = Vector3.ZERO
