class_name ComboioDrone
extends RigidBody3D
## Drone FPV do Comboio Fantasma. Modo acro: o jogador comanda subida (acelerador de -1 a 1; 0 = paira), guinada,
## arfagem e rolagem. Bateria de 60 s. Carga explosiva: detona ao bater no mapa ou em um corpo com velocidade acima de
## LIMIAR_IMPACTO, ou ao receber detonar(). O raio é configurável (raio_explosao).
## Vínculo de controle: dano no drone reduz a vida do vínculo; com o vínculo zerado ele deixa de responder e cai.
## O limite de um drone por jogador por partida fica em ComboioLancadorDrone.

signal explodiu(centro: Vector3)
signal vinculo_perdido

const BATERIA_TOTAL := 60.0
const MASSA := 1.2
const VIDA_VINCULO := 30.0
## Teste: a bateria não descarrega (o drone fica no ar o tempo que for preciso). Mude para false para a regra de 60 s.
const BATERIA_INFINITA_PADRAO := true
## Enlace de vídeo 5.8 GHz: sinal cheio até SINAL_BOM_M do controle, zero a partir de SINAL_LIMITE_M. Atrás de terreno ou
## prédio o sinal cai a FATOR_OBSTRUIDO. Sem sinal por TEMPO_SEM_SINAL_QUEDA segundos, o drone perde o controle e cai.
const SINAL_BOM_M := 120.0
const SINAL_LIMITE_M := 320.0
const FATOR_OBSTRUIDO := 0.35
const TEMPO_SEM_SINAL_QUEDA := 3.0
const VELOC_GIRO := 4.0            # rad/s com o comando de giro no máximo
const LIMIAR_IMPACTO := 3.0        # m/s no choque que detona a carga
const FORCA_EXPLOSAO := 60.0
const DANO_CENTRO := 100.0
const RAIO_PADRAO := 3.0
## Modelo do drone: hexacóptero CC0 (assets/drones/hexacoptero_cc0/LICENCA.txt). A malha tem uns 3 unidades de
## envergadura; com ESCALA_MODELO 0,2 o drone fica com cerca de 0,6 m.
const MODELO := "res://assets/drones/hexacoptero_cc0/drone_hexacoptero.glb"
const ESCALA_MODELO := 0.2
const CENTRO_MODELO := Vector3(0.0, 0.465, 0.0)     # centro do corpo no modelo original; o drone gira em torno dele
const POSICAO_CAMERA := Vector3(0.0, 0.12, 0.05)    # acima do quadro e um pouco atrás das hélices da frente
const VELOC_HELICE_MIN := 30.0                      # rad/s em marcha lenta
const VELOC_HELICE_MAX := 55.0                      # rad/s com o acelerador no máximo
const FATOR_INTERFERENCIA := 0.5                    # zona de interferência corta até metade do sinal
const DECAIMENTO_IMPACTO := 2.5                     # 1/s: o pulso de choque some em uns 0,4 s

var raio_explosao := RAIO_PADRAO
var bateria := BATERIA_TOTAL
var bateria_infinita := BATERIA_INFINITA_PADRAO
var vinculo := VIDA_VINCULO
var sinal := 1.0                   # qualidade do enlace de vídeo, de 0 a 1 (atualizada por atualizar_radio)
var obstruido := false             # há terreno ou prédio entre o controle e o drone
var camera: Camera3D
var _sem_sinal_t := 0.0
var _caiu_sem_sinal := false

var _explodido := false
var _acel := 0.0
var _guinada := 0.0
var _arfagem := 0.0
var _rolagem := 0.0
var _gravidade := 9.8
var _detonar_pendente := false
var _velocidade_anterior := Vector3.ZERO   # velocidade antes do choque: quando body_entered chega, o solver já a reduziu
var distancia_controle := 0.0              # m entre o controle e o drone (atualizada por atualizar_radio)
var interferencia := 0.0                   # 0 a 1: zona de interferência no local do drone (vinda do jogo)
var impacto := 0.0                         # pulso de choque, de 1 a 0: o vídeo treme e chia por um instante
var _helices: Array[Node3D] = []


func construir() -> void:
	mass = MASSA
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	_gravidade = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 0.18
	forma.shape = esfera
	add_child(forma)
	_montar_modelo()
	# câmera em primeira pessoa (o Godot olha para -Z, que é a frente do drone). Fica acima do quadro e um pouco atrás
	# das hélices da frente: assim as duas aparecem nos cantos de baixo da tela, como numa FPV de verdade.
	camera = Camera3D.new()
	camera.position = POSICAO_CAMERA
	camera.fov = 80.0
	add_child(camera)
	add_to_group(&"alvo_explosao")
	body_entered.connect(_ao_bater)


func _physics_process(delta: float) -> void:
	if _explodido:
		return
	_velocidade_anterior = linear_velocity
	if _detonar_pendente:
		detonar()
		return
	if not bateria_infinita:
		bateria = maxf(0.0, bateria - delta)
	decair_impacto(delta)
	girar_helices(delta)
	if not tem_controle():
		return
	# empuxo no eixo do drone; 0 de acelerador é o peso exato, então ele paira
	apply_central_force(global_transform.basis.y * mass * _gravidade * (1.0 + _acel))
	# modo acro: a velocidade de giro segue o comando, e sem comando o drone fica parado no ar
	angular_velocity = global_transform.basis * Vector3(_arfagem, _guinada, -_rolagem) * VELOC_GIRO


## Monta o modelo: o nariz do modelo aponta para +Z, então ele gira PI para ficar virado para -Z (a frente do jogo).
## As hélices vêm como nós helice_0 a helice_5, cada uma com a origem no motor.
func _montar_modelo() -> void:
	var cena := load(MODELO) as PackedScene
	if cena == null:
		push_error("Modelo do drone não carregou: " + MODELO)
		return
	var modelo := cena.instantiate() as Node3D
	modelo.name = "Modelo"
	modelo.scale = Vector3.ONE * ESCALA_MODELO
	modelo.rotation.y = PI
	# o centro do corpo está sobre o eixo Y, então o giro não o desloca: basta levá-lo para a origem
	modelo.position = -CENTRO_MODELO * ESCALA_MODELO
	add_child(modelo)
	_coletar_helices(modelo)
	_helices.sort_custom(func(a: Node3D, b: Node3D) -> bool: return String(a.name) < String(b.name))


func _coletar_helices(no: Node) -> void:
	for filho in no.get_children():
		if filho is Node3D and String(filho.name).begins_with("helice_"):
			_helices.append(filho)
		_coletar_helices(filho)


## As hélices do modelo, ordenadas por nome (helice_0 a helice_5).
func helices() -> Array[Node3D]:
	return _helices


## Gira as hélices: a velocidade segue o acelerador (marcha lenta sem comando, parada quando perde o controle). Hélices
## vizinhas giram em sentidos opostos, como num hexacóptero de verdade.
func girar_helices(delta: float) -> void:
	var acel := _acel if tem_controle() else 0.0
	var velocidade := lerpf(VELOC_HELICE_MIN, VELOC_HELICE_MAX, clampf(0.5 + 0.5 * acel, 0.0, 1.0))
	for i in _helices.size():
		var sentido := 1.0 if i % 2 == 0 else -1.0
		_helices[i].rotate_y(sentido * velocidade * delta)


## Choque com qualquer corpo: o vídeo treme e chia por um instante. Chamado por _ao_bater.
func registrar_impacto() -> void:
	impacto = 1.0


## O pulso de choque perde força com o tempo. Chamado a cada quadro de física.
func decair_impacto(delta: float) -> void:
	impacto = maxf(0.0, impacto - DECAIMENTO_IMPACTO * delta)


## Comando do jogador: acelerador de -1 a 1 (0 paira), guinada, arfagem e rolagem de -1 a 1.
func dirigir(acel: float, guinada: float, arfagem: float, rolagem: float) -> void:
	_acel = clampf(acel, -1.0, 1.0)
	_guinada = clampf(guinada, -1.0, 1.0)
	_arfagem = clampf(arfagem, -1.0, 1.0)
	_rolagem = clampf(rolagem, -1.0, 1.0)


func tem_controle() -> bool:
	return not _explodido and (bateria_infinita or bateria > 0.0) and vinculo > 0.0 and not _caiu_sem_sinal


## Qualidade do enlace de vídeo a partir da posição do controle (origem). Cai com a distância e cai mais ainda se há
## terreno ou prédio entre os dois. Sem sinal por TEMPO_SEM_SINAL_QUEDA segundos seguidos, o controle se perde (o drone
## cai e não responde mais). Chamar a cada quadro de física.
## zona_interferencia (0 a 1) vem do jogo: zonas de interferência cortam parte do sinal.
func atualizar_radio(origem: Vector3, delta: float, zona_interferencia: float = 0.0) -> void:
	if _explodido:
		return
	var d := global_position.distance_to(origem)
	distancia_controle = d
	interferencia = clampf(zona_interferencia, 0.0, 1.0)
	var q := clampf((SINAL_LIMITE_M - d) / (SINAL_LIMITE_M - SINAL_BOM_M), 0.0, 1.0)
	var consulta := PhysicsRayQueryParameters3D.create(origem, global_position)
	consulta.collision_mask = 1
	consulta.exclude = [get_rid()]
	obstruido = not get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()
	if obstruido:
		q *= FATOR_OBSTRUIDO
	q *= 1.0 - FATOR_INTERFERENCIA * interferencia
	sinal = q
	if sinal < 0.05:
		_sem_sinal_t += delta
		if _sem_sinal_t >= TEMPO_SEM_SINAL_QUEDA and not _caiu_sem_sinal:
			_caiu_sem_sinal = true
			vinculo_perdido.emit()
	else:
		_sem_sinal_t = 0.0


## Dano vindo de explosões e tiros: reduz a vida do vínculo de controle.
func receber_dano(quantidade: float) -> void:
	if _explodido or quantidade <= 0.0:
		return
	var antes := vinculo
	vinculo = maxf(0.0, vinculo - quantidade)
	if antes > 0.0 and vinculo <= 0.0:
		vinculo_perdido.emit()


## Detona a carga. Chamar de _physics_process (ou com call_deferred), pois usa consulta de física para a cobertura.
func detonar() -> void:
	if _explodido:
		return
	_explodido = true
	_detonar_pendente = false
	var centro := global_position
	ComboioExplosao.aplicar(get_tree(), self, centro, raio_explosao, FORCA_EXPLOSAO, DANO_CENTRO)
	explodiu.emit(centro)
	remove_from_group(&"alvo_explosao")
	freeze = true
	visible = false
	set_physics_process(false)


func _ao_bater(_corpo: Node) -> void:
	if _explodido:
		return
	registrar_impacto()
	if _velocidade_anterior.length() > LIMIAR_IMPACTO:
		_detonar_pendente = true
