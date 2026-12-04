class_name ComboioVeiculo
extends VehicleBody3D
## Caminhão do Comboio Fantasma. Física: VehicleBody3D com 4 rodas. Os valores de suspensão, atrito e direção vêm como
## referência da demo truck_town (MIT); nenhum código nem modelo foi copiado. A massa é de 20 kg (ver MASSA, com o
## motivo medido). Regras do Comboio Fantasma:
## - ligar exige as peças obrigatórias instaladas; a ignição leva 1,5 s;
## - quatro zonas de dano com vida. Uma zona zerada solta a peça que estava nela;
## - zerar a zona do combustível explode o caminhão, e a explosão empurra e fere corpos próximos;
## - reparo só com o motor desligado e o caminhão abaixo de 0,5 m/s. Se ele andar, o reparo para;
## - peça solta volta ao caminhão só com o motor desligado e perto dele (3,5 m).

enum Estado { DESLIGADO, LIGANDO, LIGADO, DESTRUIDO }
enum Zona { FRENTE, TRASEIRA, ESQUERDA, DIREITA }

signal peca_ejetada(peca: ComboioPeca)
signal explodiu(centro: Vector3)
signal reparo_interrompido(zona: int)

const PECAS_OBRIGATORIAS := ["bateria", "bobina", "combustivel"]
const ZONA_DA_PECA := {"bateria": Zona.FRENTE, "bobina": Zona.ESQUERDA, "combustivel": Zona.TRASEIRA}
const VIDA_ZONA := 100.0
# Massa de 20 kg. Medido no headless: com 50 kg ou mais o VehicleBody3D quica sem amortecer (100 kg e 1000 kg chegam a
# ±1 a ±3 m/s). Com 20 kg o caminhão assenta sem resíduo. A rigidez segue a razão da demo (40 por kg).
const MASSA := 20.0
const RIGIDEZ_POR_KG := 40.0      # suspension_stiffness = 40 x massa
const AMORTECIMENTO := 0.88       # damping_compression, da demo truck_town
const ATRITO := 2.0               # wheel_friction_slip (a demo usa 1,0; mais aderência para a força escolhida)
const FORCA_MOTOR := 20.0         # engine_force com acelerador total (N): com 20 kg, cerca de 1 m/s² por roda de tração
const FREIO_FORCA := 100.0        # freio com o pedal todo (N): 5 m/s² em 20 kg. Ver _aplicar_freio: o freio de roda do VehicleBody3D fazia o caminhão subir até 3,6 m (medido)
const VOLANTE_LIMITE := 0.4       # STEER_LIMIT da demo
const VOLANTE_VEL := 1.5          # STEER_SPEED da demo (rad/s)
const TEMPO_IGNICAO := 1.5
const VELOC_REPARO_MAX := 0.5     # m/s
const TAXA_REPARO := 10.0         # vida por segundo
const LIMIAR_IMPACTO := 6.0       # variação de velocidade (m/s) que conta como batida
const FATOR_IMPACTO := 4.0        # dano por m/s acima do limiar
const RAIO_EXPLOSAO := 6.0
const FORCA_EXPLOSAO := 300.0     # impulso no centro (N·s); peças de 20 kg saem a até 15 m/s
const DANO_EXPLOSAO := 100.0
const ALCANCE_INSTALAR := 3.5

var estado: int = Estado.DESLIGADO
var pecas: Array[String] = []
var ejetadas: Array[ComboioPeca] = []
var vida: Array[float] = [VIDA_ZONA, VIDA_ZONA, VIDA_ZONA, VIDA_ZONA]
var zona_reparo := -1

var _acelerador := 0.0
var _freio := 0.0
var _volante := 0.0
var _tempo_ignicao := 0.0
var _vel_anterior := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func construir() -> void:
	mass = MASSA
	# sem isso o corpo adormece quando para e passa a ignorar o acelerador (medido: parado, sem resposta ao motor)
	can_sleep = false
	_rng.seed = 5
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(2.0, 0.9, 3.6)
	forma.shape = caixa
	forma.position = Vector3(0.0, 0.75, 0.0)
	add_child(forma)
	var corpo := MeshInstance3D.new()
	var malha := BoxMesh.new()
	malha.size = caixa.size
	corpo.mesh = malha
	corpo.position = forma.position
	corpo.material_override = _material(Color(0.55, 0.3, 0.12), 0.7)
	add_child(corpo)
	# rodas: as da frente viram (direção); as de trás puxam (tração)
	var rodas := [
		[Vector3(-0.95, 0.0, -1.3), false, true],
		[Vector3(0.95, 0.0, -1.3), false, true],
		[Vector3(-0.95, 0.0, 1.3), true, false],
		[Vector3(0.95, 0.0, 1.3), true, false],
	]
	for r in rodas:
		var roda := VehicleWheel3D.new()
		roda.position = r[0]
		roda.use_as_traction = r[1]
		roda.use_as_steering = r[2]
		roda.wheel_radius = 0.25
		roda.wheel_roll_influence = 0.4
		roda.wheel_friction_slip = ATRITO
		roda.suspension_travel = 0.5
		roda.suspension_stiffness = RIGIDEZ_POR_KG * MASSA
		roda.damping_compression = AMORTECIMENTO
		var disco := MeshInstance3D.new()
		var cilindro := CylinderMesh.new()
		cilindro.top_radius = 0.25
		cilindro.bottom_radius = 0.25
		cilindro.height = 0.2
		disco.mesh = cilindro
		disco.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		disco.material_override = _material(Color(0.08, 0.08, 0.08), 0.9)
		roda.add_child(disco)
		add_child(roda)


func _physics_process(delta: float) -> void:
	engine_force = _acelerador * FORCA_MOTOR if estado == Estado.LIGADO else 0.0
	brake = 0.0
	if _freio > 0.0:
		_aplicar_freio(delta)
	steering = move_toward(steering, _volante * VOLANTE_LIMITE, VOLANTE_VEL * delta)
	if estado == Estado.LIGANDO:
		_tempo_ignicao -= delta
		if _tempo_ignicao <= 0.0:
			estado = Estado.LIGADO
	var dv: Vector3 = linear_velocity - _vel_anterior
	if dv.length() > LIMIAR_IMPACTO and estado != Estado.DESTRUIDO:
		_impacto(dv)
	_vel_anterior = linear_velocity
	if zona_reparo >= 0:
		if not reparo_permitido():
			_interromper()
		else:
			vida[zona_reparo] = minf(VIDA_ZONA, vida[zona_reparo] + TAXA_REPARO * delta)
			if vida[zona_reparo] >= VIDA_ZONA:
				zona_reparo = -1


## Freio como força no plano, oposta à velocidade horizontal. Limitada a m·v/dt, então não inverte o sentido num quadro.
func _aplicar_freio(delta: float) -> void:
	var horizontal := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var s := horizontal.length()
	if s < 0.001:
		return
	var forca := minf(FREIO_FORCA * _freio, MASSA * s / maxf(delta, 0.0001))
	apply_central_force(-horizontal / s * forca)


## Comando do jogador (ou da IA): acelerador e volante de -1 a 1, freio de 0 a 1.
func dirigir(acelerador: float, volante: float, freio: float) -> void:
	_acelerador = clampf(acelerador, -1.0, 1.0)
	_volante = clampf(volante, -1.0, 1.0)
	_freio = clampf(freio, 0.0, 1.0)


## Velocidade no plano do chão (m/s). Não conta o quique vertical da suspensão.
func velocidade() -> float:
	return Vector2(linear_velocity.x, linear_velocity.z).length()


func tem_pecas_obrigatorias() -> bool:
	for nome in PECAS_OBRIGATORIAS:
		if not pecas.has(nome):
			return false
	return true


func pode_ligar() -> bool:
	return estado == Estado.DESLIGADO and tem_pecas_obrigatorias()


func ligar() -> bool:
	if not pode_ligar():
		return false
	estado = Estado.LIGANDO
	_tempo_ignicao = TEMPO_IGNICAO
	return true


func desligar() -> void:
	if estado == Estado.LIGADO or estado == Estado.LIGANDO:
		estado = Estado.DESLIGADO
		_acelerador = 0.0
		_tempo_ignicao = 0.0


func reparo_permitido() -> bool:
	return estado == Estado.DESLIGADO and velocidade() < VELOC_REPARO_MAX


func iniciar_reparo(zona: int) -> bool:
	if estado == Estado.DESTRUIDO or vida[zona] >= VIDA_ZONA or not reparo_permitido():
		return false
	zona_reparo = zona
	return true


func reparando() -> bool:
	return zona_reparo >= 0


## Solta o reparo em curso (o jogador tirou o dedo do botão). Sem reparo em curso não faz nada.
func parar_reparo() -> void:
	if zona_reparo >= 0:
		_interromper()


func aplicar_dano(zona: int, quantidade: float) -> void:
	if estado == Estado.DESTRUIDO or quantidade <= 0.0:
		return
	var antes: float = vida[zona]
	vida[zona] = maxf(0.0, antes - quantidade)
	if antes > 0.0 and vida[zona] <= 0.0:
		_zona_quebrou(zona)


## Instala uma peça solta que esteja perto, com o motor desligado. Retorna true se instalou.
func instalar_peca(peca: ComboioPeca) -> bool:
	if not is_instance_valid(peca) or estado != Estado.DESLIGADO or pecas.has(peca.nome):
		return false
	if peca.global_position.distance_to(global_position) > ALCANCE_INSTALAR:
		return false
	pecas.append(peca.nome)
	ejetadas.erase(peca)
	peca.queue_free()
	return true


func explodir() -> void:
	if estado == Estado.DESTRUIDO:
		return
	estado = Estado.DESTRUIDO
	_tempo_ignicao = 0.0
	_acelerador = 0.0
	zona_reparo = -1
	for nome in pecas.duplicate():
		_ejetar(nome)
	pecas.clear()
	ComboioExplosao.aplicar(get_tree(), self, global_position, RAIO_EXPLOSAO, FORCA_EXPLOSAO, DANO_EXPLOSAO)
	explodiu.emit(global_position)


func _zona_quebrou(zona: int) -> void:
	var nome := _peca_da_zona(zona)
	if nome != "":
		_ejetar(nome)
	if zona == Zona.TRASEIRA or _todas_zonas_quebradas():
		explodir()


func _peca_da_zona(zona: int) -> String:
	for nome in pecas:
		if ZONA_DA_PECA[nome] == zona:
			return nome
	return ""


func _todas_zonas_quebradas() -> bool:
	for v in vida:
		if v > 0.0:
			return false
	return true


func _ejetar(nome: String) -> void:
	pecas.erase(nome)
	var pai := get_parent()
	if pai == null:
		return
	var p := ComboioPeca.new()
	p.construir(nome)
	var pos: Vector3 = global_position + Vector3(0.0, 1.6, 0.0)
	var impulso: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), 1.5, _rng.randf_range(-1.0, 1.0)).normalized() * 6.0
	pai.add_child.call_deferred(p)
	p.call_deferred("soltar", pos, impulso)
	ejetadas.append(p)
	peca_ejetada.emit(p)


func _impacto(dv: Vector3) -> void:
	# a batida vem do lado oposto ao empurrão
	var local: Vector3 = global_transform.basis.inverse() * (-dv.normalized())
	var zona: int
	if absf(local.x) > absf(local.z):
		zona = Zona.ESQUERDA if local.x < 0.0 else Zona.DIREITA
	else:
		zona = Zona.FRENTE if local.z < 0.0 else Zona.TRASEIRA
	aplicar_dano(zona, (dv.length() - LIMIAR_IMPACTO) * FATOR_IMPACTO)


func _interromper() -> void:
	var zona := zona_reparo
	zona_reparo = -1
	reparo_interrompido.emit(zona)


static func _material(cor: Color, rugosidade: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	return m
