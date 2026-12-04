class_name ComboioDrone
extends RigidBody3D
## Drone FPV do Comboio Fantasma. Um analógico só: para cima e para baixo sobe e desce; para os lados ele desliza, no
## referencial da câmera. Para frente há o botão FRENTE, segurado. Arrastar na tela gira a câmera, e o corpo do drone gira
## junto, para onde a câmera olha. A câmera fica embaixo do corpo, então as hélices aparecem na parte de cima do quadro.
## Bateria de 60 s. Carga explosiva: detona ao bater no mapa ou em um corpo com velocidade acima de LIMIAR_IMPACTO, ou ao
## receber detonar(). O raio é configurável (raio_explosao).
## Vínculo de controle: dano no drone reduz a vida do vínculo; com o vínculo zerado ele deixa de responder e cai.
## Parado: um drone lançado depois de uma explosão nasce parado e só voa depois de um comando (parar_ate_comando()).
## O limite de um drone por jogador por partida fica em ComboioLancadorDrone.

signal explodiu(centro: Vector3)
signal vinculo_perdido

const BATERIA_TOTAL := 60.0
const MASSA := 1.2
const VIDA_VINCULO := 30.0
## Teste: a bateria não descarrega (o drone fica no ar o tempo que for preciso). Mude para false para a regra de 60 s.
const BATERIA_INFINITA_PADRAO := true
## Enlace de vídeo 5.8 GHz: sinal cheio até SINAL_BOM_M do controle, zero a partir de SINAL_LIMITE_M (3 km). Atrás de
## terreno ou prédio o sinal cai a FATOR_OBSTRUIDO. Sem sinal por TEMPO_SEM_SINAL_QUEDA segundos, o drone perde o controle
## e cai.
const SINAL_BOM_M := 2000.0
const SINAL_LIMITE_M := 3000.0
const FATOR_OBSTRUIDO := 0.35
const TEMPO_SEM_SINAL_QUEDA := 3.0
const VEL_SUBIDA := 6.0             # m/s com o analógico todo para cima (ou para baixo, para descer)
const VEL_LATERAL := 10.0           # m/s com o analógico todo para um lado
const VEL_FRENTE := 25.0            # m/s com o botão FRENTE segurado
const ACEL_MAX := 15.0              # m/s²: a velocidade não muda de uma vez
const GANHO_VELOC := 3.0            # 1/s: quão depressa o drone alcança a velocidade pedida
const GANHO_RUMO := 10.0            # 1/s: quão depressa o corpo gira para o rumo da câmera
const VELOC_GIRO := 4.0             # rad/s, o giro máximo do corpo
const SENSIBILIDADE_OLHAR := 0.006  # rad por pixel de arrastar na tela
const INCLINACAO_MAX := 1.2         # rad: quanto a câmera pode olhar para cima ou para baixo
const LIMIAR_IMPACTO := 3.0         # m/s no choque que detona a carga
const FORCA_EXPLOSAO := 60.0
const DANO_CENTRO := 100.0
const RAIO_PADRAO := 3.0
## Modelo do drone: hexacóptero CC0 (assets/drones/hexacoptero_cc0/LICENCA.txt). A malha tem uns 3 unidades de
## envergadura; com ESCALA_MODELO 0,2 o drone fica com cerca de 0,6 m.
const MODELO := "res://assets/drones/hexacoptero_cc0/drone_hexacoptero.glb"
const ESCALA_MODELO := 0.2
const CENTRO_MODELO := Vector3(0.0, 0.465, 0.0)     # centro do corpo no modelo original; o drone gira em torno dele
## Câmera embaixo do plano das hélices (que ficam a 0,09 m acima do centro) e recuada: assim as duas hélices da frente,
## a 60° do nariz, entram no campo de visão, na parte de cima da tela.
const POSICAO_CAMERA := Vector3(0.0, -0.06, 0.12)
const VELOC_HELICE_MIN := 30.0                      # rad/s em marcha lenta
const VELOC_HELICE_MAX := 55.0                      # rad/s com o comando no máximo
const FATOR_INTERFERENCIA := 0.5                    # zona de interferência corta até metade do sinal
const DECAIMENTO_IMPACTO := 2.5                     # 1/s: o pulso de choque some em uns 0,4 s
const MARCAS_MAXIMAS := 8
const MEIA_VISAO_MARCA := 0.5                       # rad (uns 29°): o oponente marcado está perto do centro da câmera

var raio_explosao := RAIO_PADRAO
var bateria := BATERIA_TOTAL
var bateria_infinita := BATERIA_INFINITA_PADRAO
var vinculo := VIDA_VINCULO
var sinal := 1.0                   # qualidade do enlace de vídeo, de 0 a 1 (atualizada por atualizar_radio)
var obstruido := false             # há terreno ou prédio entre o controle e o drone
var camera: Camera3D
## Rumo para onde a câmera aponta (rad, na mesma medida de rumo_atual()). O corpo gira até ele.
var rumo_alvo := PI
## Parado: nasceu depois de uma explosão e espera um comando para voar. Enquanto isso fica congelado no lugar.
var parado := false
var _sem_sinal_t := 0.0
var _caiu_sem_sinal := false

var _explodido := false
var _subida := 0.0
var _lateral := 0.0
var _frente := 0.0
var _gravidade := 9.8
var _detonar_pendente := false
var _velocidade_anterior := Vector3.ZERO   # velocidade antes do choque: quando body_entered chega, o solver já a reduziu
var distancia_controle := 0.0              # m entre o controle e o drone (atualizada por atualizar_radio)
var interferencia := 0.0                   # 0 a 1: zona de interferência no local do drone (vinda do jogo)
var impacto := 0.0                         # pulso de choque, de 1 a 0: o vídeo treme e chia por um instante
var _helices: Array[Node3D] = []
var _marcados: Array[Node3D] = []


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
	# câmera em primeira pessoa (o Godot olha para -Z, que é a frente do drone), embaixo do corpo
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
	if not tem_controle() or parado:
		return
	_seguir_camera()
	_voar()


## Gira o corpo até o rumo da câmera. Só gira em torno de Y, então o drone fica sempre na horizontal.
func _seguir_camera() -> void:
	var erro := wrapf(rumo_alvo - rumo_atual(), -PI, PI)
	var giro := clampf(erro * GANHO_RUMO, -VELOC_GIRO, VELOC_GIRO)
	angular_velocity = Vector3(0.0, giro, 0.0)


## Voo: a velocidade horizontal segue o analógico (no referencial da câmera) e o botão FRENTE; a vertical segue o
## analógico. Sem comando, a velocidade vai a zero e o drone paira, porque o empuxo compensa o peso.
func _voar() -> void:
	var plano_frente := Vector3(-global_transform.basis.z.x, 0.0, -global_transform.basis.z.z).normalized()
	var plano_direita := Vector3(global_transform.basis.x.x, 0.0, global_transform.basis.x.z).normalized()
	var v_alvo := plano_direita * (_lateral * VEL_LATERAL) + plano_frente * (_frente * VEL_FRENTE)
	var v := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var forca_h := (v_alvo - v) * mass * GANHO_VELOC
	apply_central_force(forca_h.limit_length(mass * ACEL_MAX))
	var vy_alvo := _subida * VEL_SUBIDA
	apply_central_force(Vector3.UP * (mass * _gravidade + (vy_alvo - linear_velocity.y) * mass * GANHO_VELOC))


## Rumo do corpo: ângulo em torno de Y, medido pela direção da frente (-Z). Na mesma medida de rumo_alvo.
func rumo_atual() -> float:
	var f := -global_transform.basis.z
	return atan2(f.x, f.z)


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


## Gira as hélices: a velocidade segue o comando de subida e de frente (marcha lenta sem comando). Hélices vizinhas giram
## em sentidos opostos, como num hexacóptero de verdade.
func girar_helices(delta: float) -> void:
	var esforco := 0.0
	if tem_controle() and not parado:
		esforco = clampf(_subida + 0.5 * _frente, -1.0, 1.0)
	var velocidade := lerpf(VELOC_HELICE_MIN, VELOC_HELICE_MAX, clampf(0.5 + 0.5 * esforco, 0.0, 1.0))
	for i in _helices.size():
		var sentido := 1.0 if i % 2 == 0 else -1.0
		_helices[i].rotate_y(sentido * velocidade * delta)


## Choque com qualquer corpo: o vídeo treme e chia por um instante. Chamado por _ao_bater.
func registrar_impacto() -> void:
	impacto = 1.0


## O pulso de choque perde força com o tempo. Chamado a cada quadro de física.
func decair_impacto(delta: float) -> void:
	impacto = maxf(0.0, impacto - DECAIMENTO_IMPACTO * delta)


## Comando do jogador: subida de -1 a 1 (positivo sobe), lateral de -1 a 1 (positivo vai para a direita da câmera) e
## frente de 0 a 1 (botão FRENTE segurado). Qualquer comando diferente de zero tira o drone de parado.
func dirigir(subida: float, lateral: float, frente: float) -> void:
	_subida = clampf(subida, -1.0, 1.0)
	_lateral = clampf(lateral, -1.0, 1.0)
	_frente = clampf(frente, 0.0, 1.0)
	if not is_zero_approx(_subida) or not is_zero_approx(_lateral) or not is_zero_approx(_frente):
		liberar()


## Arrastar na tela gira a câmera: dyaw gira para a direita quando positivo, dpitch olha para cima quando positivo.
## O corpo segue o rumo da câmera. Tira o drone de parado, como qualquer comando.
func girar_camera(dyaw: float, dpitch: float) -> void:
	if not tem_controle() or (is_zero_approx(dyaw) and is_zero_approx(dpitch)):
		return
	liberar()
	rumo_alvo = wrapf(rumo_alvo + dyaw, -PI, PI)
	camera.rotation.x = clampf(camera.rotation.x + dpitch, -INCLINACAO_MAX, INCLINACAO_MAX)


## Depois de uma explosão, o drone que for lançado de novo nasce parado: congelado no lugar, até um comando.
func parar_ate_comando() -> void:
	parado = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true


func liberar() -> void:
	if not parado:
		return
	parado = false
	freeze = false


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


## Oponente mais no centro da câmera que está no alcance do enlace e sem parede no meio. null se não há nenhum.
func alvo_centralizado(candidatos: Array) -> Node3D:
	var melhor: Node3D = null
	var melhor_angulo := MEIA_VISAO_MARCA
	var origem := camera.global_position
	var frente := -camera.global_transform.basis.z
	for c in candidatos:
		if not is_instance_valid(c) or not (c is Node3D):
			continue
		var alvo := c as Node3D
		if not alvo.is_inside_tree():
			continue
		var ponto := alvo.global_position + Vector3.UP * 0.8
		var para := ponto - origem
		if para.length() > SINAL_LIMITE_M:
			continue
		var angulo := frente.angle_to(para)
		if angulo > melhor_angulo:
			continue
		if not _linha_livre(origem, ponto, alvo):
			continue
		melhor = alvo
		melhor_angulo = angulo
	return melhor


## Verdadeiro se nenhuma parede ou terreno bate entre a câmera e o ponto (o próprio alvo não conta como parede).
func _linha_livre(origem: Vector3, destino: Vector3, alvo: Node3D) -> bool:
	var consulta := PhysicsRayQueryParameters3D.create(origem, destino)
	consulta.collision_mask = 1
	consulta.exclude = [get_rid()]
	var batida := get_world_3d().direct_space_state.intersect_ray(consulta)
	if batida.is_empty():
		return true
	var colisor: Object = batida["collider"]
	return colisor == alvo or (colisor is Node and alvo.is_ancestor_of(colisor as Node))


## Marca um oponente: ele fica na lista de marcados enquanto existir (no máximo MARCAS_MAXIMAS).
func marcar(alvo: Node3D) -> void:
	if alvo == null or _marcados.has(alvo):
		return
	if _marcados.size() >= MARCAS_MAXIMAS:
		_marcados.pop_front()
	_marcados.append(alvo)


## Os oponentes marcados que ainda existem.
func marcados() -> Array[Node3D]:
	var vivos: Array[Node3D] = []
	for a in _marcados:
		if is_instance_valid(a):
			vivos.append(a)
	_marcados = vivos
	return vivos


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
