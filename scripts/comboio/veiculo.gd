class_name ComboioVeiculo
extends RigidBody3D
## Carro do Comboio Fantasma. O visual é o modelo 3D do Kenney Car Kit (CC0, em assets/veiculos/): corpo e quatro rodas
## separadas. A física é feita aqui, roda por roda: um raio para baixo de cada ponto de fixação decide o contato com o
## chão, e a mola e o amortecedor dão a força vertical (K e C explícitos). Atrito lateral e longitudinal ficam dentro do
## círculo de atrito (μ × carga na roda). Motor e freio entram como força longitudinal na roda. O giro de cada roda do
## modelo vem da velocidade da roda no chão. (O VehicleBody3D do Godot ficou balançando e tombando com 1100 kg, medido
## no headless; por isso não é usado.)
## Regras do Comboio Fantasma:
## - ligar exige as cinco peças instaladas; a ignição leva 1,5 s;
## - quatro zonas de dano com vida. Uma zona zerada solta a peça que estava nela;
## - zerar a zona da traseira (tanque) explode o carro, e a explosão empurra e fere corpos próximos;
## - reparo só com o motor desligado e o carro abaixo de 0,5 m/s. Se ele andar, o reparo para;
## - peça solta volta ao carro só com o motor desligado e perto dele (3,5 m).

enum Estado { DESLIGADO, LIGANDO, LIGADO, DESTRUIDO }
enum Zona { FRENTE, TRASEIRA, ESQUERDA, DIREITA }

signal peca_ejetada(peca: ComboioPeca)
signal explodiu(centro: Vector3)
signal reparo_interrompido(zona: int)

const MODELO := "res://assets/veiculos/suv_kenney.glb"
# Textura CC0 (Poly Haven, Blue Metal Plate) na carroceria. Projeção triplanar: as UVs do modelo apontam para uma paleta
# pequena, então a textura seria esticada. As rodas mantêm o material original.
const TEXTURA_CARROCERIA := "res://assets/texturas/chapa_azul/blue_metal_plate_diff_1k.jpg"
const NORMAL_CARROCERIA := "res://assets/texturas/chapa_azul/blue_metal_plate_nor_gl_1k.jpg"
const ESCALA_TEXTURA_CARROCERIA := 0.6   # repetições por metro, no triplanar
# O modelo tem 2,7 unidades de comprimento e 1,5 de largura. Com 1,35 ele fica com cerca de 3,6 m de comprimento e
# 2 m de largura, perto de um jipe. A roda do modelo tem 0,6 unidade: 0,81 m de diâmetro.
const ESCALA_MODELO := 1.35
const RAIO_RODA := 0.405             # raio da roda em escala (m)
# Com o carro em repouso, o centro da roda fica na altura da origem do carro: o ponto de fixação (nas rodas do modelo)
# está RAIO_RODA acima dele. Assim a distância do ponto de fixação até o chão, em repouso, é 2 × RAIO_RODA.
const ALTURA_EIXO := 0.405           # ponto de fixação até o centro da roda, em repouso (m)
const CURSO_SUSPENSAO := 0.25        # curso da mola para cima e para baixo (m)
const PECAS_OBRIGATORIAS := ["bateria", "bobina", "combustivel", "alternador", "radiador"]
const ZONA_DA_PECA := {
	"bateria": Zona.FRENTE,
	"bobina": Zona.ESQUERDA,
	"combustivel": Zona.TRASEIRA,
	"alternador": Zona.DIREITA,
	"radiador": Zona.FRENTE,
}
const VIDA_ZONA := 100.0
const MASSA := 1100.0                # kg, peso de um jipe leve
const CENTRO_DE_MASSA := Vector3(0.0, 0.2, 0.135)   # m, a partir da origem: no meio do entre-eixos (rodas em z = 1,03 e -0,76)
const RIGIDEZ_RODA := 24000.0        # N/m da mola de cada roda: com 1100 kg a carroceria afunda cerca de 0,11 m
const AMORTECIMENTO_RODA := 3000.0   # N·s/m do amortecedor de cada roda (ζ ≈ 0,6 com 275 kg por roda)
const ATRITO := 1.1                  # μ entre pneu e asfalto
const ADERENCIA_LATERAL := 4.0       # 1/s: velocidade lateral que cada roda zera por segundo (limitada pelo atrito)
const RESISTENCIA_RODA := 20.0       # N·s/m por roda (rolamento), para o carro parar sozinho sem comando
const ARRASTO := 1.2                 # N·s²/m² (ar), força = ARRASTO × v²
## N por roda com o acelerador todo (4x4). Era 1000 N (teto de ~18 m/s, 64 km/h). Com 1600 N o teto medido fica perto de
## 27 m/s (100 km/h): a resistência do ar e de rodagem é que fecha a conta (ver comboio_velocidade_medicao.gd).
const FORCA_MOTOR := 1600.0
const FREIO_FORCA := 6000.0          # N no total com o pedal todo, dividido pelas quatro rodas
## Amortecimento linear do corpo (1/s). O padrão do Godot (0,1) segurava o carro em ~18 m/s com o acelerador todo
## (medido com comboio_velocidade_medicao.gd); a resistência do carro já vem das forças acima, então aqui fica zero.
const AMORTECIMENTO_LINEAR := 0.0
## Auto-desvirar: com o carro de lado ou de cabeça para baixo (eixo Y mais perto do chão que 60°), depois de um tempo ele
## recebe um torque que o põe de pé. Se ainda não endireitou em DESVIRAR_TEMPO_MAX, é posto de pé direto (sem física).
const VIRADO_LIMITE := 0.5           # cosseno de 60°: abaixo disso o carro está tombado
const TEMPO_ATE_DESVIRAR := 0.8      # s tombado antes de começar a desvirar (não reage a um quique)
const DESVIRAR_K := 5.0              # torque por radiano de tombamento, em massas do carro (× mass)
const DESVIRAR_D := 3.0              # amortecimento do giro enquanto desvira, em massas do carro (× mass): sem ele o carro passa do ponto
const DESVIRAR_TEMPO_MAX := 3.0      # s de torque antes de pôr o carro de pé direto
## Um binário puro não tira o carro do chão: apoiado na face do teto, o chão absorve o binário (medido). Por isso, nos
## primeiros DESVIRAR_ELEVAR_TEMPO segundos o carro recebe uma força para cima de DESVIRAR_ELEVACAO vezes o peso, e o
## torque gira o carro no ar.
const DESVIRAR_ELEVACAO := 1.6
const DESVIRAR_ELEVAR_TEMPO := 0.6   # s
const VOLANTE_LIMITE := 0.5          # rad, esterço máximo das rodas da frente
const VOLANTE_VEL := 2.0             # rad/s
const TEMPO_IGNICAO := 1.5
const VELOC_REPARO_MAX := 0.5        # m/s
const TAXA_REPARO := 10.0            # vida por segundo
const LIMIAR_IMPACTO := 6.0          # variação de velocidade (m/s) que conta como batida
const FATOR_IMPACTO := 4.0           # dano por m/s acima do limiar
const RAIO_EXPLOSAO := 6.0
const FORCA_EXPLOSAO := 300.0        # impulso no centro (N·s) que a explosão dá às peças soltas
const DANO_EXPLOSAO := 100.0
const ALCANCE_INSTALAR := 3.5
# Porta do motorista, no referencial do carro. O motorista fica do lado +X (o esquerdo, com o carro indo para +Z).
const PORTA_MOTORISTA := Vector3(1.0, 0.6, 0.4)
const RODAS := [
	["wheel-front-left", true],
	["wheel-front-right", true],
	["wheel-back-left", false],
	["wheel-back-right", false],
]

var estado: int = Estado.DESLIGADO
var pecas: Array[String] = []
var ejetadas: Array[ComboioPeca] = []
var vida: Array[float] = [VIDA_ZONA, VIDA_ZONA, VIDA_ZONA, VIDA_ZONA]
var zona_reparo := -1
var modelo: Node3D
## Uma entrada por roda: {no, fixacao (no carro), direcao (bool), base (rotação do modelo), giro (rad), contato (bool)}.
var rodas: Array = []

var _acelerador := 0.0
var _freio := 0.0
var _volante := 0.0
var _volante_atual := 0.0
var _tempo_ignicao := 0.0
var _vel_anterior := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _virado_t := 0.0                 # s seguidos tombado (o auto-desvirar começa depois de TEMPO_ATE_DESVIRAR)
var _desvirar_t := 0.0               # s em que o torque de desvirar está agindo
var desvirou_direto := 0             # quantas vezes o carro foi posto de pé sem física (teste e diagnóstico)


func construir() -> void:
	mass = MASSA
	linear_damp = AMORTECIMENTO_LINEAR
	# sem isso o corpo adormece quando para e passa a ignorar o acelerador
	can_sleep = false
	# centro de massa baixo, na altura do eixo das rodas. Por padrão o Godot põe o centro de massa no centro da caixa
	# de colisão (1,15 m do chão), e um carro assim tomba.
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = CENTRO_DE_MASSA
	_rng.seed = 5
	modelo = (load(MODELO) as PackedScene).instantiate() as Node3D
	modelo.scale = Vector3.ONE * ESCALA_MODELO
	add_child(modelo)
	var carroceria := modelo.find_child("body", true, false) as MeshInstance3D
	if carroceria != null:
		carroceria.material_override = _material_carroceria()
	# colisão: a caixa do corpo, na escala do modelo
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(1.5, 1.3, 2.7) * ESCALA_MODELO
	forma.shape = caixa
	forma.position = Vector3(0.0, 0.85 * ESCALA_MODELO, 0.0)
	add_child(forma)
	# cada roda do modelo vira um ponto de fixação no carro; a roda visual sai do modelo e fica no carro
	for par in RODAS:
		var no := modelo.find_child(par[0], true, false) as Node3D
		assert(no != null, "roda %s ausente no modelo" % par[0])
		var base := no.transform.basis.orthonormalized()
		var fixacao := no.position * ESCALA_MODELO
		no.get_parent().remove_child(no)
		_soltar_dono(no)   # o dono do modelo (a cena do GLB) não pode ficar: a roda agora é filha do carro
		add_child(no)
		rodas.append({"no": no, "fixacao": fixacao, "direcao": par[1], "base": base, "giro": 0.0, "contato": false})


func _material_carroceria() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TEXTURA_CARROCERIA) as Texture2D
	mat.normal_enabled = true
	mat.normal_texture = load(NORMAL_CARROCERIA) as Texture2D
	mat.metallic = 0.35
	mat.roughness = 0.5
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * ESCALA_TEXTURA_CARROCERIA
	return mat


func _soltar_dono(n: Node) -> void:
	n.owner = null
	for f in n.get_children():
		_soltar_dono(f)


func _physics_process(delta: float) -> void:
	_volante_atual = move_toward(_volante_atual, _volante * VOLANTE_LIMITE, VOLANTE_VEL * delta)
	if estado == Estado.LIGANDO:
		_tempo_ignicao -= delta
		if _tempo_ignicao <= 0.0:
			estado = Estado.LIGADO
	var motor := _acelerador * FORCA_MOTOR if estado == Estado.LIGADO else 0.0
	_aplicar_rodas(delta, motor)
	_cuidar_virado(delta)
	var horizontal := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	apply_central_force(-horizontal * horizontal.length() * ARRASTO)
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


## Suspensão, atrito, motor e freio, roda por roda. Cada roda faz um raio para baixo a partir do seu ponto de fixação.
func _aplicar_rodas(delta: float, motor: float) -> void:
	var espaco := get_world_3d().direct_space_state
	var cima := global_transform.basis.y
	var frente_carro := global_transform.basis.z
	var massa_roda := MASSA / float(rodas.size())
	var alcance := ALTURA_EIXO + RAIO_RODA + CURSO_SUSPENSAO
	for r in rodas:
		var ponto := to_global(r.fixacao)
		var consulta := PhysicsRayQueryParameters3D.create(ponto, ponto - cima * alcance)
		consulta.exclude = [get_rid()]
		var hit := espaco.intersect_ray(consulta)
		var compressao := 0.0
		r.contato = not hit.is_empty()
		var esterco := _volante_atual if r.direcao else 0.0
		if r.contato:
			# a roda está no chão: a mola empurra pela compressão, e o amortecedor se opõe à velocidade vertical
			var d := ponto.distance_to(hit.position as Vector3)
			compressao = clampf((ALTURA_EIXO + RAIO_RODA) - d, -CURSO_SUSPENSAO, CURSO_SUSPENSAO)
			var deslocamento: Vector3 = (hit.position as Vector3) - global_position
			var vel := linear_velocity + angular_velocity.cross(deslocamento)
			var normal := maxf(0.0, RIGIDEZ_RODA * compressao - AMORTECIMENTO_RODA * vel.dot(cima))
			apply_force(cima * normal, deslocamento)
			# direções da roda no chão: a da frente (com o esterço) e a lateral
			var fw := frente_carro.rotated(cima, esterco)
			var lat := cima.cross(fw).normalized()
			var v_long := vel.dot(fw)
			var v_lat := vel.dot(lat)
			var f_long := -v_long * RESISTENCIA_RODA + motor
			if _freio > 0.0:
				var freio_roda := FREIO_FORCA / float(rodas.size()) * _freio
				var limite := absf(v_long) * massa_roda / maxf(delta, 0.0001)
				f_long -= signf(v_long) * minf(freio_roda, limite)
			var f_lat := clampf(-v_lat * massa_roda * ADERENCIA_LATERAL, -ATRITO * normal, ATRITO * normal)
			var f := fw * f_long + lat * f_lat
			var teto := ATRITO * normal
			if f.length() > teto:
				f = f.normalized() * teto
			apply_force(f, deslocamento)
			r.giro += v_long * delta / RAIO_RODA
		# a roda visual acompanha a suspensão (centro da roda), o esterço e o giro
		var centro := clampf(ALTURA_EIXO - compressao, ALTURA_EIXO - CURSO_SUSPENSAO, ALTURA_EIXO + CURSO_SUSPENSAO)
		if not r.contato:
			centro = ALTURA_EIXO + CURSO_SUSPENSAO
		var no: Node3D = r.no
		var rot := Basis(Vector3.UP, esterco) * Basis(Vector3.RIGHT, r.giro) * (r.base as Basis)
		no.transform = Transform3D(rot.scaled_local(Vector3.ONE * ESCALA_MODELO), (r.fixacao as Vector3) - Vector3.UP * centro)


## Auto-desvirar. Tombado (eixo Y abaixo de 60° da vertical) por TEMPO_ATE_DESVIRAR segundos, aplica um torque que gira o
## carro de volta para cima, em torno do eixo que leva o topo do carro até o céu. Passado DESVIRAR_TEMPO_MAX sem
## endireitar, é posto de pé direto, mantendo o rumo e a posição (sem empurrão nem velocidade).
func _cuidar_virado(delta: float) -> void:
	if estado == Estado.DESTRUIDO:
		return
	var topo := global_transform.basis.y
	if topo.y >= VIRADO_LIMITE:
		_virado_t = 0.0
		_desvirar_t = 0.0
		return
	_virado_t += delta
	if _virado_t < TEMPO_ATE_DESVIRAR:
		return
	_desvirar_t += delta
	if _desvirar_t > DESVIRAR_TEMPO_MAX:
		_por_de_pe()
		return
	var eixo := topo.cross(Vector3.UP)
	if eixo.length_squared() < 0.0001:
		eixo = Vector3.RIGHT   # exatamente de cabeça para baixo: qualquer eixo horizontal serve
	eixo = eixo.normalized()
	if _desvirar_t < DESVIRAR_ELEVAR_TEMPO:
		var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
		apply_central_force(Vector3.UP * (DESVIRAR_ELEVACAO * mass * g))
	var angulo := topo.angle_to(Vector3.UP)
	apply_torque(eixo * (angulo * DESVIRAR_K * mass) - angular_velocity * (DESVIRAR_D * mass))


## Põe o carro de pé no mesmo rumo e no mesmo ponto (um pouco acima), sem velocidade.
func _por_de_pe() -> void:
	var frente := global_transform.basis.z
	frente.y = 0.0
	if frente.length_squared() < 0.0001:
		frente = Vector3.FORWARD
	# Basis.looking_at aponta -Z; a frente do carro é +Z, então o alvo é o oposto
	var base := Basis.looking_at(-frente.normalized(), Vector3.UP)
	global_transform = Transform3D(base, global_position + Vector3.UP * 1.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_virado_t = 0.0
	_desvirar_t = 0.0
	desvirou_direto += 1


## Zona de dano pela direção, no referencial do carro, de onde veio a pancada ou o tiro (do centro para o ponto de impacto).
## O lado +X é o esquerdo do carro (ver PORTA_MOTORISTA).
func zona_do_local(local: Vector3) -> int:
	if absf(local.x) > absf(local.z):
		return Zona.ESQUERDA if local.x > 0.0 else Zona.DIREITA
	return Zona.FRENTE if local.z > 0.0 else Zona.TRASEIRA


## Dano de um tiro num ponto do mundo: a zona mais perto de onde a bala acertou. Usado pelos tiros dos bots no carro.
func receber_tiro(ponto: Vector3, dano: float) -> void:
	var local: Vector3 = global_transform.basis.inverse() * (ponto - global_position)
	aplicar_dano(zona_do_local(local), dano)


## Comando do jogador (ou da IA): acelerador e volante de -1 a 1, freio de 0 a 1.
func dirigir(acelerador: float, volante: float, freio: float) -> void:
	_acelerador = clampf(acelerador, -1.0, 1.0)
	_volante = clampf(volante, -1.0, 1.0)
	_freio = clampf(freio, 0.0, 1.0)


## Velocidade no plano do chão (m/s). Não conta o quique vertical da suspensão.
func velocidade() -> float:
	return Vector2(linear_velocity.x, linear_velocity.z).length()


## Posição no mundo da porta do motorista: onde o personagem começa a entrar.
func porta_motorista() -> Vector3:
	return to_global(PORTA_MOTORISTA)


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
	# a batida vem do lado oposto ao empurrão. O lado +X é o esquerdo do carro (ver PORTA_MOTORISTA)
	var local: Vector3 = global_transform.basis.inverse() * (-dv.normalized())
	aplicar_dano(zona_do_local(local), (dv.length() - LIMIAR_IMPACTO) * FATOR_IMPACTO)


func _interromper() -> void:
	var zona := zona_reparo
	zona_reparo = -1
	reparo_interrompido.emit(zona)
