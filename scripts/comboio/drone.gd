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
	var malha := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.36, 0.08, 0.36)
	malha.mesh = caixa
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.15, 0.17)
	malha.material_override = mat
	add_child(malha)
	# câmera em primeira pessoa, olhando para a frente do drone (o Godot olha para -Z). Fica à frente da caixa do
	# corpo (face em z = -0.18) e acima dela: de dentro, a face da caixa tomava uma faixa escura da tela.
	camera = Camera3D.new()
	camera.position = Vector3(0.0, 0.1, -0.25)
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
	if not tem_controle():
		return
	# empuxo no eixo do drone; 0 de acelerador é o peso exato, então ele paira
	apply_central_force(global_transform.basis.y * mass * _gravidade * (1.0 + _acel))
	# modo acro: a velocidade de giro segue o comando, e sem comando o drone fica parado no ar
	angular_velocity = global_transform.basis * Vector3(_arfagem, _guinada, -_rolagem) * VELOC_GIRO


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
func atualizar_radio(origem: Vector3, delta: float) -> void:
	if _explodido:
		return
	var d := global_position.distance_to(origem)
	var q := clampf((SINAL_LIMITE_M - d) / (SINAL_LIMITE_M - SINAL_BOM_M), 0.0, 1.0)
	var consulta := PhysicsRayQueryParameters3D.create(origem, global_position)
	consulta.collision_mask = 1
	consulta.exclude = [get_rid()]
	obstruido = not get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()
	if obstruido:
		q *= FATOR_OBSTRUIDO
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
	if not _explodido and _velocidade_anterior.length() > LIMIAR_IMPACTO:
		_detonar_pendente = true
