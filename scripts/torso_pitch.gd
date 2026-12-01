class_name TorsoPitch
extends Node
## Inclina o tronco para cima ou para baixo, como quem olha para o alto (tronco para trás) ou para o chão (tronco para a frente).
##
## COMO NÃO É SOBRESCRITO PELAS ANIMAÇÕES
##   O AnimationTree (que roda na física) escreve a pose de todos os ossos, inclusive os da coluna, a cada passo de física.
##   Este nó não tenta competir com ele: o AnimCharacter chama aplicar() no processo de quadro, DEPOIS que a animação
##   já escreveu a pose. A inclinação é somada por cima da pose da animação (correr, andar ou atirar).
##   Como a animação pode mudar um osso a qualquer passo de física, o script guarda a última pose "limpa" (a da
##   animação) e a última pose que escreveu: se a pose atual não for a que escreveu, a animação mexeu nela e a
##   nova base é a da animação. Assim a inclinação não se acumula quadro a quadro.
##
## POR QUE NÃO É UM SkeletonModifier3D
##   Testado no Godot 4.6: as escritas de um SkeletonModifier3D feitas durante o quadro não ficavam na pose do esqueleto;
##   a mesma conta, feita pelo código depois da animação, fica. Por isso a aplicação é explícita, no AnimCharacter.
##
## O QUE MEXE
##   Só nos ossos da coluna (spine_01, spine_02, spine_03). A pelve e as pernas são pais da coluna, não filhos:
##   girar a coluna não tira os pés do chão. Braços, mãos e arma são filhos da coluna, então acompanham sozinhos.

## Limite para baixo, em graus (negativo): o tronco se dobra para a frente. -60 = o máximo de olhar para o chão.
@export_range(-90.0, 0.0) var limite_para_baixo_graus := -60.0
## Limite para cima, em graus (positivo): o tronco se inclina para trás. +75 = o máximo de olhar para o céu.
@export_range(0.0, 90.0) var limite_para_cima_graus := 75.0

@export_group("Distribuição")
## Ossos da coluna, do quadril para o pescoço.
@export var ossos := PackedStringArray(["spine_01", "spine_02", "spine_03"])
## Parte da inclinação que cada osso recebe (a soma deve dar 1.0).
@export var pesos := PackedFloat32Array([0.3, 0.35, 0.35])
## Sentido do giro: -1 faz o tronco ir para trás ao olhar para cima. Confirmado pelo teste tests/tronco_test.gd.
@export var sentido := -1.0

@export_group("Suavização")
## Quão depressa o tronco segue o alvo. Maior = mais rápido. A transição usa lerp_angle: sem estalo nem volta de 360°.
@export_range(0.5, 40.0) var velocidade := 12.0

var _alvo := 0.0          # radianos, já limitado: o valor que o tronco quer alcançar
var _atual := 0.0         # radianos, suavizado: o valor realmente aplicado
var _ativo := true       # false (ex.: deitado, nocauteado): o tronco volta ao normal
var _indices: Array = []  # índice de cada osso no Skeleton3D
var _eixos: Array = []    # eixo de giro de cada osso, no sistema local do próprio osso
var _base: Array = []     # última pose "limpa" de cada osso (a da animação, sem a inclinação)
var _aplicado: Array = [] # última pose escrita em cada osso


## Define a elevação desejada do tronco, em graus (positivo = olhar para cima). O valor é limitado aos limites.
func definir_elevacao(graus: float) -> void:
	_alvo = deg_to_rad(clampf(graus, limite_para_baixo_graus, limite_para_cima_graus))


## Liga ou desliga a inclinação. Desligada, o tronco volta suavemente à pose da animação.
func definir_ativo(on: bool) -> void:
	_ativo = on


## Elevação atual (suavizada), em radianos. A arma usa este valor para acompanhar o tronco.
func elevacao_atual() -> float:
	return _atual


func alvo_graus() -> float:
	return rad_to_deg(_alvo)


## Aplica a inclinação no esqueleto `sk`. Chamar a cada quadro, depois que a animação já escreveu a pose.
## `delta` é o tempo do quadro, usado na suavização.
func aplicar(sk: Skeleton3D, delta: float) -> void:
	if sk == null:
		return
	if _indices.is_empty():
		_preparar(sk)
	# suavização exponencial até o alvo; lerp_angle contorna a volta de -PI a PI sem dar salto
	var alvo_efetivo := _alvo if _ativo else 0.0
	var k := 1.0 - exp(-velocidade * delta)
	_atual = lerp_angle(_atual, alvo_efetivo, k)
	for j in _indices.size():
		var idx: int = _indices[j]
		var pose := sk.get_bone_pose_rotation(idx)
		# se a animação não mexeu no osso desde a última escrita, parte da pose-base guardada (sem acumular)
		var base: Quaternion = _base[j] if pose.is_equal_approx(_aplicado[j]) else pose
		var ang := _atual * sentido * float(pesos[j])
		var nova := base * Quaternion(_eixos[j], ang)
		sk.set_bone_pose_rotation(idx, nova)
		_base[j] = base
		_aplicado[j] = nova


## Acha os ossos e o eixo de giro de cada um. O eixo X do mundo, escrito no sistema do próprio osso,
## é o eixo "de lado" de cada vértebra, que é o eixo certo para inclinar para frente e para trás.
func _preparar(sk: Skeleton3D) -> void:
	for nome in ossos:
		var idx := sk.find_bone(nome)
		if idx < 0:
			push_warning("TorsoPitch: osso '%s' não existe neste Skeleton3D" % nome)
			continue
		_indices.append(idx)
		_eixos.append((sk.get_bone_global_rest(idx).basis.inverse() * Vector3.RIGHT).normalized())
		_base.append(Quaternion())
		_aplicado.append(Quaternion())
