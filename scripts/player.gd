class_name Player
extends CharacterBody3D
## Jogador: movimento relativo à câmera, corrida, posturas, pulo, tiro com mira e «subir mira» (atrito no torso),
## kit médico, EP, recarga automática e parede de gel.

signal stats_changed
signal damage_popup(screen_pos: Vector2, text: String, is_head: bool)
signal parede_atingida(screen_pos: Vector2, text: String)   # dano azul na muralha
signal arsenal_pedido          # o jogador apertou ARSENAL perto de uma estante de amostras

const MAX_HP := 200.0
## Até onde o raio do tiro procura alvo, em metros. A maior arena (dust2, 120 x 100 m) tem ~156 m de diagonal, então
## este valor não limita nenhum tiro do jogo: para as armas sem alcance efetivo, a distância é a do mapa. Espingardas
## perdem os acertos pela chance (WeaponConfig.chance_de_acerto), não pelo raio.
const ALCANCE_TIRO := 1000.0
const ACCEL := 22.0
const CORRIDA_GIRO := 8.0                # rad/s: a direção da corrida gira até ~460°/s (virar a câmera depressa não para o boneco)
const GIRO_CORPO := 8.0                  # rad/s: o corpo gira na mesma velocidade que a direção da corrida (sem deslizar)
const GRAVITY := 14.0
const MEDKIT_TIME := 5.0
const INHALE_TIME := 2.0
const KNOCK_TIME := 12.0          # tempo nocauteado antes de reaparecer (sem aliados para ajudar)
const SPAWN := Vector3(0.0, 0.0, 12.0)
const INHALE_HEAL := 20.0
const MEDKIT_HEAL := 75.0
const INFINITE_AMMO := true         # munição infinita: o tiro não gasta o pente nem a reserva
const ASSIST_CONE := 0.1745329   # 10 graus (4x os 2,5 de antes): cone do travamento magnético
const ENTRADA_IMA_S := 0.3       # o ímã entra aos poucos depois de apertar atirar: 0 até força total em 0,3 s
const SIGHT_NAMES := ["sem mira", "ponto vermelho", "2x", "4x", "8x"]
const SIGHT_2X := 2                # índice da mira 2x em SIGHT_NAMES: usa a foto da mira (hud.gd)
const SIGHT_4X := 3                # índice da mira 4x em SIGHT_NAMES: também usa a foto da mira
const SIGHT_8X := 4                # índice da mira 8x em SIGHT_NAMES: também usa a foto (a da sniper)
const SIGHT_FOV := [70.0, 62.0, 38.6, 19.86, 10.0]   # campo de visão por ampliação: 2x (38,6°), 4x (19,86°) e 8x (10°) exatos
const SIGHT_KEYS := ["general", "red_dot", "scope_2x", "scope_4x", "scope_8x"]
const SLOT_ESQUERDA := 0   # slots da HUD (armas longas): esquerda e meio
const SLOT_MEIO := 1
const SLOT_DIREITA := 2    # slot da pistola
const FATOR_CORRIDA_SEM_ARMA := 1.2  # corrida 20% mais rápida sem arma
const STEP_HEIGHT := 0.3            # m: degrau que o personagem sobe sem pular (os degraus da cidade têm 0,2 m)

var weapons: Array = []           # 3 slots da HUD: [0] esquerda (arma), [1] meio (arma), [2] direita (pistola); null = vazio
var weapon: WeaponConfig = null   # arma na mão (o topo da HUD); o PUNHO é um WeaponConfig como os outros
var _ultimo_slot := SLOT_DIREITA  # slot que recebeu a arma da mão por último (o botão TROCAR volta para ele)
var _ammo := {}                   # WeaponConfig -> [pente, reserva] de cada arma fora da mão
var posture: PostureConfig = load("res://resources/postura_padrao.tres") as PostureConfig
var inhalers := 2
var knocked := false
var _knock_t := 0.0
var renascimentos: Array = []     # pontos de renascer (as bases do mapa); vazio = SPAWN
var _onde_caiu := Vector3.ZERO    # onde o personagem caiu sem vida (renasce na base mais perto dali)
## Proteção: nível 0 (nada) a 4. A redução por região e a durabilidade são referências iniciais e configuráveis.
const HELMET_HEAD_REDUCTION := [0.0, 0.33, 0.45, 0.57, 0.69]
const VEST_BODY_REDUCTION := [0.0, 0.15, 0.25, 0.35, 0.45]
const ARMOR_DURABILITY := [0.0, 70.0, 155.0, 240.0, 325.0]
var helmet := 0
var helmet_dur := 0.0
var vest := 0
var vest_dur := 0.0
var _inhale_t := 0.0

var hp := MAX_HP
var ep := 40.0
var medkits := 2
var mag := 30
var reserve := 120
var reloading := false
var reload_left := 0.0
var fire_cd := 0.0
var move_vec := Vector2.ZERO
var shots_fired := 0          # tiros disparados (conta mesmo com munição infinita)
var sprint_held := false
var sprint_toggle := false   # CORRER liga/desliga
const AIR_ACCEL := 5.0              # quanto o analógico muda a direção no ar (devagar: sem analógico o pulo segue em linha reta)
const VAULT_TIME := 0.7             # duração do pulo pela janela (segundos)
const VAULT_HEIGHT := 1.6           # altura do arco do pulo pela janela, acima do chão
const VAULT_REACH := 2.0            # o pulo pela janela vale a até 2 m da janela
const LONG_PRESS_S := 0.4    # com a mira ligada: toque curto desliga; toque longo troca a ampliação
var _aim_holding := false    # botão MIRAR pressionado com a mira já ligada
var _aim_hold_t := 0.0
var _aim_cycled := false     # o toque longo desta pressão já trocou a ampliação
var _aim_t := 0.0             # tempo mirando (primeira pessoa só depois de 0,1 s)
var fire_held := false          # algum botão de tiro está apertado (ATIRAR ou TIRO)
var fire_main_held := false     # o botão ATIRAR está apertado: só ele liga o ímã da mira (câmera)
var tiro_held := false          # o botão TIRO está apertado: atira sem mexer na câmera
var _gatilho_t := 0.0         # segundos desde que o gatilho foi apertado (atraso inicial da arma)
var _ima_t := 0.0             # segundos com o gatilho apertado, para o ímã entrar aos poucos (ENTRADA_IMA_S)
var medkit_held := false
var medkit_t := 0.0
var jump_pending := false
var aim_on := false
var sight_index := 0
var posture_state := 0   # 0 em pé, 1 agachado, 2 deitado
var body_yaw := 0.0
var locked := false      # travamento magnético ativo sobre um alvo
var cam_rig: CameraRig
var gel_walls: Array = []
## Muralha em U (estilo gelo): implantadas (até MAX_MURALHAS; a nova tira a mais antiga) e a prévia antes de implantar.
const MAX_MURALHAS := 3
var muralhas: Array = []
var muralha_ghost: Muralha = null
var _muralha_xf := Transform3D.IDENTITY
var _muralha_ok := false
var _vault_t := 0.0             # >0 enquanto o personagem pula uma janela
var _vault_ini := Vector3.ZERO
var _vault_fim := Vector3.ZERO
var _vault_chao := 0.0

var _col: CollisionShape3D
var _shape: CapsuleShape3D
var _mesh: MeshInstance3D
var _anim: AnimCharacter


func _ready() -> void:
	add_to_group("jogadores")
	collision_layer = 2
	collision_mask = 1 | 16
	_shape = CapsuleShape3D.new()
	_shape.radius = 0.35
	_shape.height = posture.stand_height
	_col = CollisionShape3D.new()
	_col.shape = _shape
	add_child(_col)
	# o corpo visível é o personagem articulado; a cápsula fica só para colisão
	_mesh = MeshInstance3D.new()
	_mesh.visible = false
	add_child(_mesh)
	_anim = AnimCharacter.new()
	add_child(_anim)
	# carga inicial: AR-15 na mão; o punho na esquerda; a pistola na direita; o meio vazio
	weapon = _nova_arma("res://resources/armas/rifle_assalto.tres")
	weapons = [WeaponConfig.punho_item(), null, _nova_arma("res://resources/armas/pistola_compacta.tres")]
	_ammo[weapons[SLOT_DIREITA]] = [(weapons[SLOT_DIREITA] as WeaponConfig).magazine, (weapons[SLOT_DIREITA] as WeaponConfig).reserve]
	mag = weapon.magazine
	reserve = weapon.reserve
	sight_index = weapon.mira_atual
	_anim.set_weapon_config(weapon)
	set_posture(0)
	cam_rig = CameraRig.new()
	add_child(cam_rig)
	cam_rig.setup(self)
	cam_rig.yaw = rotation.y


func _physics_process(delta: float) -> void:
	_update_muralha_preview()
	fire_cd = maxf(0.0, fire_cd - delta)
	if reloading:
		reload_left -= delta
		if reload_left <= 0.0:
			_finish_reload()
	tick_knock(delta)
	if _vault_t > 0.0:
		_passo_vault(delta)
		stats_changed.emit()
		return
	if knocked:
		move_vec = Vector2.ZERO
		sprint_held = false
		sprint_toggle = false
		fire_held = false
		fire_main_held = false
		tiro_held = false
		jump_pending = false
	_update_medkit(delta)
	_update_inhaler(delta)
	_convert_ep(delta)
	if _aim_holding and aim_on and not _aim_cycled:
		_aim_hold_t += delta
		if _aim_hold_t >= LONG_PRESS_S:
			_aim_cycled = true
			_cycle_sight()

	# entrada: analógico da tela (y positivo = frente) somada às setas do teclado (para testes no computador)
	var kb := Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up")
	var inp := (move_vec + kb).limit_length(1.0)
	var moving := inp.length() > 0.08
	if moving:
		cancelar_corrida()      # o analógico só anda: mover o analógico desliga a corrida
	var yaw := cam_rig.yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))

	var can_run := posture_state == 0 and not aim_on and not fire_held
	# corrida só pelo botão CORRER; o analógico só anda. CORRER sem analógico: corre para a frente.
	var sprinting := can_run and sprint_held
	var auto_run := sprinting and not moving
	var inp_dir := Vector2(0.0, 1.0) if auto_run else inp
	var has_dir := moving or auto_run
	var wish := right * inp_dir.x + fwd * inp_dir.y
	var speed := posture.walk_speed
	if sprinting:
		speed = velocidade_corrida()
	elif posture_state == 1:
		speed = posture.walk_speed * posture.crouch_speed_factor
	elif posture_state == 2:
		speed = posture.walk_speed * posture.prone_speed_factor
	elif aim_on:
		speed = posture.walk_speed * 0.6

	var target_v := Vector3.ZERO
	if has_dir:
		target_v = wish.normalized() * inp_dir.length() * speed
	var no_ar := not is_on_floor()
	if not no_ar and sprinting:
		_girar_corrida(target_v, Vector2(-sin(body_yaw), -cos(body_yaw)), delta)     # corrida no chão: a direção gira, o módulo não zera no meio do giro
	elif not no_ar:
		velocity.x = move_toward(velocity.x, target_v.x, ACCEL * delta)
		velocity.z = move_toward(velocity.z, target_v.z, ACCEL * delta)
	elif moving:
		# no ar só o analógico muda a direção, devagar; sem analógico o pulo segue em linha reta
		velocity.x = move_toward(velocity.x, target_v.x, AIR_ACCEL * delta)
		velocity.z = move_toward(velocity.z, target_v.z, AIR_ACCEL * delta)
	if no_ar:
		velocity.y -= GRAVITY * delta
	elif jump_pending and posture_state == 0:
		velocity.y = posture.jump_velocity
		_anim.marcar_pulo()        # a animação começa pelo impulso (Jump_Start); quem cai de uma borda não passa por ele
		# o pulo vai para onde a câmera (ou o analógico) aponta no clique: a velocidade e o corpo já seguem essa direção
		# (sem isso, o pulo saía na direção antiga da corrida e o boneco deslizava)
		if has_dir:
			velocity.x = target_v.x
			velocity.z = target_v.z
			if not (aim_on or fire_held):
				body_yaw = atan2(-wish.x, -wish.z)
	jump_pending = false
	var andar := Vector3(velocity.x, 0.0, velocity.z) * delta   # o que o personagem quis andar neste quadro
	move_and_slide()
	# escada: uma parede baixa barrou o andar no chão; tenta subir o degrau e seguir em frente
	var subiu := false
	if not no_ar and is_on_wall() and andar.length() > 0.0005:
		subiu = _tentar_subir_degrau(andar, delta)
	# CORRER sem analógico para ao bater de frente numa superfície: o boneco volta a ficar parado (não corre preso nela)
	if not subiu and auto_run and is_on_wall() and Vector2(-sin(body_yaw), -cos(body_yaw)).dot(Vector2(wish.x, wish.z)) > 0.7:
		cancelar_corrida()
		velocity.x = 0.0
		velocity.z = 0.0

	# corpo: segue o movimento; ao mirar ou atirar, gira para a direção da mira
	var facing := body_yaw
	if no_ar:
		# no ar o corpo não segue a câmera: o analógico vira o boneco, e atirando ou mirando ele já gira para a mira
		# (assim, ao pousar, o corpo já está virado, sem giro de uma vez)
		if moving:
			facing = atan2(-wish.x, -wish.z)
		elif fire_held or aim_on:
			facing = yaw
	elif fire_held or aim_on:
		facing = yaw
	elif has_dir:
		facing = atan2(-wish.x, -wish.z)
	body_yaw = _girar_corpo(body_yaw, facing, delta)
	rotation.y = body_yaw

	_recuando = (aim_on or fire_held) and inp.y < -0.3     # mirando e andando para trás: pés no sentido contrário
	_update_visual(delta, sprinting)
	_aim_assist(delta)
	if fire_held:
		_gatilho_t += delta
		_try_fire()
	stats_changed.emit()


## Sobe um degrau. Se o andar foi barrado por uma parede baixa, sobe STEP_HEIGHT (ou até o teto), anda o mesmo trecho e
## desce até o chão do degrau. Só aceita um chão quase plano (normal quase vertical): parede e rampa íngreme não contam.
## Devolve true se subiu; nesse caso restaura a velocidade horizontal, para a corrida seguir pela escada.
func _tentar_subir_degrau(andar: Vector3, delta: float) -> bool:
	var xf0 := global_transform
	var sobe := Vector3.UP * STEP_HEIGHT
	var col := KinematicCollision3D.new()
	if test_move(xf0, sobe, col):
		sobe = col.get_travel()          # teto baixo: sobe só o que dá
	var xf1 := xf0.translated(sobe)
	if test_move(xf1, andar):            # ainda bate depois de subir: a parede é alta demais, não é degrau
		return false
	var xf2 := xf1.translated(andar)
	if not test_move(xf2, Vector3.DOWN * (STEP_HEIGHT + 0.05), col):
		return false                     # sem chão embaixo: não é degrau
	if col.get_normal().y < 0.5:
		return false                     # parede (normal horizontal) ou rampa muito inclinada; a quina do degrau dá ~0,6
	var alvo := xf2.translated(col.get_travel())
	var subida := alvo.origin.y - xf0.origin.y
	if subida <= 0.001 or subida > STEP_HEIGHT + 0.001:
		return false
	global_transform = alvo
	velocity.x = andar.x / delta
	velocity.z = andar.z / delta
	return true


# ---------- entrada vinda do HUD ----------

func on_button(id: String, down: bool) -> void:
	match id:
		"fire", "tiro":
			if down and muralha_ghost != null:
				_confirm_muralha()        # na prévia, atirar confirma a implantação (sem tiro)
			else:
				var ja_atirava := fire_held
				if id == "fire":
					fire_main_held = down
				else:
					tiro_held = down     # TIRO: não liga o ímã, então a câmera não se mexe sozinha
				fire_held = fire_main_held or tiro_held
				if fire_held and not ja_atirava:
					_gatilho_t = 0.0
					_ima_t = 0.0
		"sprint":
			if down:
				if posture_state == 2:
					# deitado: já fica de pé e corre, sem animação de levantar
					set_posture(0)
					_anim.stand_now()
				elif posture_state == 1:
					set_posture(0)          # agachado: levanta e corre
				sprint_toggle = not sprint_toggle
			sprint_held = sprint_toggle
		"jump":
			if down and not _iniciar_pulo_janela():
				if posture_state == 1:
					set_posture(0)          # agachado: levanta e pula
				jump_pending = true
		"crouch":
			if down:
				set_posture(0 if posture_state == 1 else 1)
		"prone":
			if down:
				set_posture(0 if posture_state == 2 else 2)
		"aim":
			if down and not arma_pode_mirar():
				pass    # espingarda: sem mira, o botão não faz nada
			elif down:
				if not aim_on:
					# mirar liga já ao pressionar (cancela a corrida)
					aim_on = true
					_aim_t = 0.0
					sprint_toggle = false
					sprint_held = false
					cam_rig.fov_target = fov_da_camera()
				else:
					# mira já ligada: decide ao soltar (curto desliga, longo troca a ampliação)
					_aim_holding = true
					_aim_hold_t = 0.0
					_aim_cycled = false
			else:
				if _aim_holding and not _aim_cycled:
					# toque curto com a mira ligada: desliga
					aim_on = false
					_aim_t = 0.0
					cam_rig.fov_target = 70.0
				_aim_holding = false
				_aim_cycled = false
		"reload":
			if down:
				start_reload()
		"medkit":
			medkit_held = down
		"swap":
			if down:
				swap_weapon()
		"estante":
			if down and estante_proxima() != null:
				arsenal_pedido.emit()
		"arma1", "arma2", "arma3":
			if down:
				if muralha_ghost != null:
					_toggle_muralha_preview()     # clicar numa arma desliga a prévia da muralha
				pegar_do_slot(int(id.substr(4)) - 1)
		"inhaler":
			if down and inhalers > 0 and _inhale_t <= 0.0:
				inhalers -= 1
				_inhale_t = INHALE_TIME
		"gel":
			if down:
				_toggle_muralha_preview()
		"janela":
			if down:
				_toggle_nearest_window()
		"freelook":
			cam_rig.set_freelook(down)
	stats_changed.emit()


func on_look_drag(rel: Vector2) -> void:
	# movimentação normal da câmera: Sensibilidade de movimento (ou a barra da mira / olhadinha em uso)
	cam_rig.look(rel, _settings().deg_per_px(current_sens_key()))


## Arrasto do botão de atirar: a câmera segue o dedo inteiro, mesmo com o alvo travado. O travamento só puxa a mira
## de volta para o torso (ímã); ele não come o movimento pequeno do dedo.
func on_fire_drag(rel: Vector2, _dt: float) -> void:
	# arrasto de tiro: Sens X (horizontal) e Sens Y (vertical), escaladas pela barra do contexto em uso
	var st := _settings()
	var key := current_sens_key()
	cam_rig.look_xy(rel, st.deg_per_axis("sens_x", key), st.deg_per_axis("sens_y", key))


## Campo de visão da câmera do jogador. Com foto (2x, 4x, 8x) fica em 70°: o zoom aparece só dentro da lente
## (vista de zoom em hud.gd), e por fora da lente o jogo segue sem zoom.
func fov_da_camera() -> float:
	return 70.0 if sight_index >= SIGHT_2X else SIGHT_FOV[sight_index]


## Troca a ampliação da mira (sem mira: 0; depois 1x vermelho, 2x, 4x, 8x).
func _cycle_sight() -> void:
	sight_index = (sight_index + 1) % SIGHT_NAMES.size()
	if not sem_arma():
		weapon.mira_atual = sight_index     # a mira fica montada na arma da mão
	if aim_on:
		cam_rig.fov_target = fov_da_camera()
	stats_changed.emit()


func _settings() -> Node:
	return get_node("/root/Settings")


func current_sens_key() -> String:
	if cam_rig.freelook:
		return "freelook"
	if aim_on:
		return SIGHT_KEYS[sight_index]
	return "general"


# ---------- mira, tiro e subir mira ----------

var _recuando := false

func _update_visual(delta: float, sprinting: bool) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var aiming := 1.0 if (aim_on or fire_held) else 0.0
	_aim_t = _aim_t + delta if aim_on else 0.0
	cam_rig.first_person = aim_on and _aim_t >= 0.1
	# tronco acompanha a mira vertical: o pitch da câmera é negativo para cima, então a elevação é o oposto
	_anim.definir_elevacao(-rad_to_deg(cam_rig.pitch))
	_anim.definir_inclinacao_ativa(posture_state != 2 and not knocked)
	_anim.visible = not cam_rig.first_person
	_anim.update(hspeed, not is_on_floor(), posture_state == 1, aiming, knocked, posture_state == 2, _recuando)


func _aim_assist(delta: float) -> void:
	locked = false
	if not fire_main_held or _settings().precision_mode == 2:
		return
	if _settings().precision_mode == 1 and aim_on:
		return
	_ima_t += delta
	var cam := cam_rig.camera
	var fwd := -cam.global_transform.basis.z
	var best := ASSIST_CONE
	var best_t: Target = null
	var espaco := get_world_3d().direct_space_state
	for node in get_tree().get_nodes_in_group("targets"):
		var t := node as Target
		if t == null or not t.visible:
			continue
		var dir := (t.torso_position() - cam.global_position).normalized()
		var ang := fwd.angle_to(dir)
		if ang < best:
			# atrás de parede ou muralha não gruda: a linha da câmera até o torso tem que estar livre
			if not EnemyVisibility.clear_line(espaco, cam.global_position, t.torso_position(), 1 | 16, [get_rid()]):
				continue
			best = ang
			best_t = t
	if best_t == null:
		return
	locked = true
	# travamento magnético: puxa a mira suavemente para o centro do torso
	var dir2 := (best_t.torso_position() - cam.global_position).normalized()
	var want_yaw := atan2(-dir2.x, -dir2.z)
	var want_pitch := -asin(clampf(dir2.y, -1.0, 1.0))
	# força: 2x a de antes (12 por segundo), entrando aos poucos desde o aperto do gatilho
	var entrada := clampf(_ima_t / ENTRADA_IMA_S, 0.0, 1.0)
	var k := clampf(delta * 12.0 * entrada, 0.0, 1.0)
	cam_rig.yaw = lerp_angle(cam_rig.yaw, want_yaw, k)
	cam_rig.pitch = lerpf(cam_rig.pitch, want_pitch, k)


func _try_fire() -> void:
	if sem_arma() or fire_cd > 0.0 or reloading or _gatilho_t < weapon.atraso_inicial:
		return
	if weapon.exige_mira and not aim_on:
		return          # sniper: só atira com a mira aberta
	if mag <= 0 and not weapon.recarga_apos_cada_tiro:
		start_reload()
		return
	fire_cd = weapon.fire_interval
	shots_fired += 1
	if not INFINITE_AMMO:
		mag -= 1
		if mag == 0 and reserve > 0:
			start_reload()          # recarga automática ao esvaziar o pente
	stats_changed.emit()
	if weapon.recarga_apos_cada_tiro:
		_iniciar_recarga_forcada()
	_anim.recuar(1.8 if weapon.projeteis > 1 else 0.9)     # coice visual: espingarda sobe mais
	_disparar()


## Uma rodada: cada projétil é um raio independente. Bala única = 1 raio; espingarda = vários dentro do cone.
func _disparar() -> void:
	var cam := cam_rig.camera
	var origem := cam.global_position
	var frente := -cam.global_transform.basis.z
	for i in maxi(1, weapon.projeteis):
		var dir := frente
		if weapon.dispersao_graus > 0.0:
			dir = direcao_espalhada(frente, cam.global_transform.basis, weapon.dispersao_graus)
		_projetil(origem, origem + dir * ALCANCE_TIRO, cam)


func _projetil(origem: Vector3, ate: Vector3, cam: Camera3D) -> void:
	var q := PhysicsRayQueryParameters3D.create(origem, ate, 1 | 4 | 8 | 16)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	Tracer.spawn(get_parent(), _anim.muzzle_position(), ate if hit.is_empty() else hit.position)
	if hit.is_empty():
		return
	var col := hit.collider as CollisionObject3D
	if col == null:
		return
	if col.has_meta("muralha"):
		# a muralha bloqueia o tiro (a janela aberta não tem colisão) e perde vida; o dano aparece em azul
		var parede := col.get_meta("muralha") as Muralha
		if parede != null:
			parede.take_damage(weapon.damage)
			parede_atingida.emit(cam.unproject_position(hit.position), str(int(round(weapon.damage))))
		return
	if col.has_meta("gel"):
		(col as GelWall).take_damage(weapon.damage)
		return
	if col.has_meta("target"):
		# espingarda: a distância é a do personagem (a câmera fica atrás dele). Quanto mais longe, menos projéteis
		# acertam; além do alcance efetivo, nenhum acerta
		if randf() > weapon.chance_de_acerto(global_position.distance_to(hit.position)):
			return
		var tgt := col.get_meta("target") as Target
		var region: String = col.get_meta("region")
		var dmg := dano_da_regiao(region)
		tgt.take_damage(dmg)
		damage_popup.emit(cam.unproject_position(hit.position), str(int(round(dmg))), region == "head")


## Direção de um projétil dentro do cone de abertura 'graus' (meio-ângulo): sorteio uniforme sobre o disco,
## para o padrão de impactos ficar redondo e não concentrado no centro. A mira é o eixo do cone.
static func direcao_espalhada(frente: Vector3, base: Basis, graus: float) -> Vector3:
	var raio := tan(deg_to_rad(graus)) * sqrt(randf())
	var ang := randf() * TAU
	return (frente + base.x * (raio * cos(ang)) + base.y * (raio * sin(ang))).normalized()


## Dano de um projétil numa região. Cabeça pode sortear entre dano_cabeca e dano_cabeca_max.
func dano_da_regiao(region: String) -> float:
	if region == "head":
		var cab := weapon.dano_cabeca if weapon.dano_cabeca > 0.0 else weapon.damage * weapon.head_multiplier
		if weapon.dano_cabeca_max > cab:
			return randf_range(cab, weapon.dano_cabeca_max)
		return cab
	if region == "limb":
		return weapon.dano_membros if weapon.dano_membros > 0.0 else weapon.damage * weapon.limb_multiplier
	return weapon.damage * weapon.torso_multiplier


## Dano recebido. Capacete reduz o dano na cabeça e colete reduz o dano no corpo, até a durabilidade acabar.
## Devolve o dano efetivo. (Ainda não há inimigo que atire no jogador; esta é a regra de cálculo.)
func take_damage(amount: float, region: String) -> float:
	if amount > 0.0:
		ShaderFX.hit_flash(_anim)     # só o visual: a piscada de dano não muda o cálculo
	var dmg := amount
	if region == "head" and helmet > 0 and helmet_dur > 0.0:
		dmg *= 1.0 - HELMET_HEAD_REDUCTION[helmet]
		helmet_dur = maxf(0.0, helmet_dur - amount)
	elif region == "body" and vest > 0 and vest_dur > 0.0:
		dmg *= 1.0 - VEST_BODY_REDUCTION[vest]
		vest_dur = maxf(0.0, vest_dur - amount)
	hp = maxf(0.0, hp - dmg)
	if hp <= 0.0 and not knocked:
		_knock()
	stats_changed.emit()
	return dmg


## Nocaute: sem vida, o personagem cai e fica parado por KNOCK_TIME. Sem aliados, ninguém vem ajudar.
func _knock() -> void:
	knocked = true
	_knock_t = KNOCK_TIME
	_onde_caiu = global_position
	set_posture(2)


## Avança o tempo de nocaute; ao acabar, reaparece com a vida cheia no ponto de partida.
func tick_knock(delta: float) -> void:
	if not knocked:
		return
	_knock_t -= delta
	if _knock_t <= 0.0:
		knocked = false
		hp = MAX_HP
		global_position = _ponto_de_renascer()
		set_posture(0)
		stats_changed.emit()


## Ponto de renascer: a base mais perto de onde o personagem caiu; sem bases do mapa, o ponto de partida.
func _ponto_de_renascer() -> Vector3:
	if renascimentos.is_empty():
		return SPAWN
	var melhor: Vector3 = renascimentos[0]
	for p in renascimentos:
		if (p as Vector3).distance_squared_to(_onde_caiu) < melhor.distance_squared_to(_onde_caiu):
			melhor = p
	return melhor


func knock_time_left() -> float:
	return maxf(0.0, _knock_t)


func equip_armor(kind: String, level: int) -> void:
	level = clampi(level, 0, 4)
	if kind == "helmet":
		helmet = level
		helmet_dur = ARMOR_DURABILITY[level]
	else:
		vest = level
		vest_dur = ARMOR_DURABILITY[level]
	stats_changed.emit()


## Cópia de uma arma do catálogo, com a mira que vem montada (snipers: 8x).
func _nova_arma(caminho: String) -> WeaponConfig:
	var c := (load(caminho) as WeaponConfig).duplicate() as WeaponConfig
	c.mira_atual = c.mira_padrao
	return c


## Botão TROCAR: alterna a arma da mão com a anterior (a que foi trocada por último).
func swap_weapon() -> void:
	pegar_do_slot(_ultimo_slot)


## Clicar num slot da HUD: a arma do slot vai para a mão e a que estava na mão volta para o lugar dela.
## Slot vazio não faz nada.
func pegar_do_slot(i: int) -> void:
	if i < 0 or i >= weapons.size() or weapons[i] == null:
		return
	var nova := weapons[i] as WeaponConfig
	weapons[i] = weapon
	_ultimo_slot = i
	_trocar_mao(nova)


## Troca a arma da mão: a que sai guarda a munição, a que entra traz a dela. Sem arma (PUNHO), não há tiro.
func _trocar_mao(nova: WeaponConfig) -> void:
	if nova == weapon:
		return
	_ammo[weapon] = [mag, reserve]
	weapon = nova
	var am: Array = _ammo.get(nova, [nova.magazine, nova.reserve])
	mag = am[0]
	reserve = am[1]
	sight_index = 0 if weapon.punho else weapon.mira_atual
	if aim_on and not weapon.pode_mirar:
		aim_on = false          # arma sem mira (espingarda): a mira sai junto com a arma da mão
		_aim_holding = false
		_aim_cycled = false
		cam_rig.fov_target = fov_da_camera()
	reloading = false
	fire_cd = 0.3     # tempo para sacar a arma (ou guardar)
	if aim_on:
		cam_rig.fov_target = fov_da_camera()
	_anim.set_weapon_config(null if weapon.punho else weapon)
	stats_changed.emit()


## Sem arma (PUNHO na mão): não atira nem recarrega.
func sem_arma() -> bool:
	return weapon != null and weapon.punho


## Se a arma da mão aceita mira (espingardas não: o botão MIRAR some e atiram só pelo quadril).
func arma_pode_mirar() -> bool:
	return weapon != null and weapon.pode_mirar


## O corpo gira em direção ao alvo com velocidade angular limitada (GIRO_CORPO rad/s): um giro de 180° leva ~0,4 s,
## sem salto. O salto de antes (um lerp de 20% por quadro) aparecia como um giro de uma vez ao pousar.
func _girar_corpo(atual: float, alvo: float, delta: float) -> float:
	var passo := clampf(wrapf(alvo - atual, -PI, PI), -GIRO_CORPO * delta, GIRO_CORPO * delta)
	return atual + passo


## Corrida no chão: a direção da velocidade gira aos poucos (CORRIDA_GIRO) e só o módulo vai ao alvo. Antes, cada eixo
## andava com ACCEL: um giro de 180° da câmera passava por velocidade zero e o boneco parava de correr.
## Parado (ou quase), a corrida começa para onde o corpo está virado (`frente`), não para a câmera: a velocidade e o corpo
## giram juntos até a câmera. Antes, a velocidade já ia para a câmera enquanto o corpo, a 8 rad/s, ainda olhava para a
## parede: o boneco corria de costas por ~0,2 s depois de virar.
func _girar_corrida(alvo_v: Vector3, frente: Vector2, delta: float) -> void:
	var alvo := Vector2(alvo_v.x, alvo_v.z)
	var atual := Vector2(velocity.x, velocity.z)
	if alvo.length_squared() < 0.000001:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta)
		return
	var modulo := move_toward(atual.length(), alvo.length(), ACCEL * delta)
	var dir := atual.normalized() if atual.length_squared() > 0.0001 else frente.normalized()
	var passo := clampf(dir.angle_to(alvo.normalized()), -CORRIDA_GIRO * delta, CORRIDA_GIRO * delta)
	dir = dir.rotated(passo)
	velocity.x = dir.x * modulo
	velocity.z = dir.y * modulo


## Velocidade da corrida: 20% maior sem arma.
func velocidade_corrida() -> float:
	return posture.sprint_speed * (FATOR_CORRIDA_SEM_ARMA if sem_arma() else 1.0)


## Equipa uma arma do arsenal: cópia nova, com pente e reserva cheios e a mira padrão. Pistola vai para o slot da
## direita; arma longa vai para o meio ou a esquerda (o vazio primeiro). A arma vai para a mão, e a que estava lá
## volta para o slot.
func equipar(arma: WeaponConfig) -> void:
	if arma == null:
		return
	if muralha_ghost != null:
		_toggle_muralha_preview()     # uma arma escolhida no arsenal tira a prévia da parede
	var nova := arma.duplicate() as WeaponConfig
	nova.mira_atual = nova.mira_padrao
	var alvo := SLOT_DIREITA if nova.is_pistol else _slot_arma_longa()
	weapons[alvo] = null                 # a arma que estava nesse slot sai: a nova toma o lugar dela
	var velha := weapon
	_ammo[nova] = [nova.magazine, nova.reserve]
	_trocar_mao(nova)
	_guardar(velha)                      # a arma que estava na mão vai para o slot da sua categoria


## Guarda uma arma que saiu da mão: pistola na direita, arma longa na esquerda ou no meio;
## o punho vai para o primeiro slot vazio.
func _guardar(item: WeaponConfig) -> void:
	if item == null:
		return
	if item.punho:
		for i in weapons.size():
			if weapons[i] == null:
				weapons[i] = item
				return
		return
	weapons[SLOT_DIREITA if item.is_pistol else _slot_arma_longa()] = item


## Slot para uma arma longa: o vazio primeiro; depois o que não é o PUNHO (o punho não é trocado fora).
func _slot_arma_longa() -> int:
	for i in [SLOT_ESQUERDA, SLOT_MEIO]:
		if weapons[i] == null:
			return i
	for i in [SLOT_ESQUERDA, SLOT_MEIO]:
		if not (weapons[i] as WeaponConfig).punho:
			return i
	return SLOT_MEIO


## Monta uma mira (2x, 4x ou 8x) na arma da mão. Com a mão vazia (PUNHO), não monta.
func equipar_mira(mira: ScopeConfig) -> bool:
	if mira == null or sem_arma() or not weapon.pode_mirar:
		return false
	weapon.mira_atual = mira.ampliacao
	sight_index = mira.ampliacao
	if aim_on:
		cam_rig.fov_target = fov_da_camera()
	stats_changed.emit()
	return true


## Estante de amostras a até 2,6 m do jogador (na horizontal), ou null.
func estante_proxima() -> Prateleira:
	var melhor: Prateleira = null
	var menor := 2.6
	for n in get_tree().get_nodes_in_group("estantes"):
		var e := n as Prateleira
		if e == null:
			continue
		var d := Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
		if d < menor:
			menor = d
			melhor = e
	return melhor


## Pente e reserva da arma na mão (PUNHO: zero).
func ammo_da_mao() -> Array:
	return [mag, reserve]


func start_reload() -> void:
	if sem_arma() or reloading or reserve <= 0 or mag >= weapon.magazine:
		return
	reloading = true
	reload_left = weapon.tempo_recarga


## Recarga que começa logo depois do tiro (sniper de ferrolho). Se a arma sai da mira, a câmera volta ao normal.
func _iniciar_recarga_forcada() -> void:
	reloading = true
	reload_left = weapon.tempo_recarga
	if weapon.sai_da_mira_na_recarga:
		aim_on = false
		_aim_holding = false
		_aim_cycled = false
		_aim_t = 0.0
		cam_rig.fov_target = 70.0


func _finish_reload() -> void:
	var take := mini(weapon.magazine - mag, reserve)
	mag += take
	reserve -= take
	reloading = false
	reload_left = 0.0


# ---------- muralha em U: prévia, implantação e janela ----------

func _toggle_muralha_preview() -> void:
	if muralha_ghost != null:
		muralha_ghost.queue_free()
		muralha_ghost = null
		return
	muralha_ghost = Muralha.new()
	muralha_ghost.setup(true)
	get_parent().add_child(muralha_ghost)
	_tira_arma_da_mao()           # parede na mão: sem arma (a arma da mão vai para o slot)


## Posição da muralha: o raio da câmera (centro da tela) até a parede ou o chão, com a distância limitada entre o mínimo
## e o máximo. Olhando para baixo, a muralha nasce perto do jogador; olhando para o horizonte, na distância máxima.
func _muralha_aim() -> Transform3D:
	var yaw := cam_rig.yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var cam := cam_rig.camera
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	# a mira atinge o chão e o ambiente, não outras muralhas: assim dá para colocar perto de uma já colocada
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * Muralha.MAX_DIST, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var flat := 0.0
	if not hit.is_empty():
		flat = Vector2(hit.position.x - global_position.x, hit.position.z - global_position.z).length()
	var d := Muralha.placement_distance(not hit.is_empty(), flat)
	var base := global_position + fwd * d
	var gq := PhysicsRayQueryParameters3D.create(base + Vector3(0.0, 3.0, 0.0), base + Vector3(0.0, -3.0, 0.0), 1)
	var gh := get_world_3d().direct_space_state.intersect_ray(gq)
	base.y = gh.position.y if not gh.is_empty() else global_position.y
	return Transform3D(Basis(Vector3.UP, Muralha.yaw_facing_player(fwd)), base)


func _update_muralha_preview() -> void:
	if muralha_ghost == null:
		return
	_muralha_xf = _afastar_das_muralhas(_muralha_aim())
	muralha_ghost.global_transform = _muralha_xf
	# com MAX_MURALHAS de pé, a nova troca a mais antiga: a prévia só depende de caber no lugar
	_muralha_ok = _muralha_can_place(_muralha_xf)
	muralha_ghost.set_valid(_muralha_ok)


## Cabe se nenhum bloco da muralha bate em obstáculo, em outra muralha ou no próprio jogador.
func _muralha_can_place(xf: Transform3D) -> bool:
	var space := get_world_3d().direct_space_state
	for p in muralha_ghost.collision_pieces(xf):
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = p["shape"]
		# a base encosta no chão: sobe 5 cm para o contato com o chão não contar como obstáculo
		sq.transform = Transform3D(p["xf"].basis, p["xf"].origin + Vector3(0.0, 0.05, 0.0))
		sq.collision_mask = 1 | 2     # as muralhas podem ficar uma dentro da outra (não bloqueiam a prévia)
		sq.exclude = [get_rid()]
		if not space.intersect_shape(sq, 1).is_empty():
			return false
	return true


func _confirm_muralha() -> void:
	if not _muralha_ok:
		return
	# com MAX_MURALHAS de pé, a quarta tira a primeira (a mais antiga) e ela desaparece
	while muralhas.size() >= MAX_MURALHAS:
		var antiga := muralhas.pop_front() as Muralha
		if is_instance_valid(antiga):
			antiga.queue_free()
	var m := Muralha.new()
	m.setup(false)
	m.global_transform = _muralha_xf
	get_parent().add_child(m)
	muralhas.append(m)
	m.destruida.connect(_muralha_quebrou)
	# a prévia continua selecionada: a próxima colocação sai sem tocar em MURO de novo (MURO desliga)


## Muralhas podem ser empilhadas: a nova nasce a 0,40 m da mais próxima, afastada na direção de quem coloca.
func _afastar_das_muralhas(xf: Transform3D) -> Transform3D:
	var p := xf.origin
	var longe := -xf.basis.z          # o +Z da muralha aponta para o jogador: -Z aponta para longe dele
	longe.y = 0.0
	if longe.length() < 0.001:
		longe = Vector3(0.0, 0.0, -1.0)
	longe = longe.normalized()
	for _k in 20:
		var perto: Muralha = null
		var dmin := Muralha.FOLGA_EMPILHAR
		for m in muralhas:
			var mm := m as Muralha
			if mm == null:
				continue
			var d := Vector2(p.x - mm.global_position.x, p.z - mm.global_position.z).length()
			if d < dmin:
				dmin = d
				perto = mm
		if perto == null:
			break
		var de := Vector3(p.x - perto.global_position.x, 0.0, p.z - perto.global_position.z)
		var dir := de.normalized() if de.length() > 0.001 else longe
		p = Vector3(perto.global_position.x, p.y, perto.global_position.z) + dir * Muralha.FOLGA_EMPILHAR
	return Transform3D(xf.basis, p)


## Parede na mão: a arma da mão vai para o seu slot e o PUNHO fica na mão (sem arma).
func _tira_arma_da_mao() -> void:
	if sem_arma():
		return
	for i in weapons.size():
		var w := weapons[i] as WeaponConfig
		if w != null and w.punho:
			pegar_do_slot(i)
			return


## Pular janela: perto da janela de uma muralha (inclusive a parede de proteção), o pulo passa por cima do peitoril
## e cai do outro lado. Se a janela está fechada, ela abre. Devolve true se o pulo pela janela começou.
func _iniciar_pulo_janela() -> bool:
	if _vault_t > 0.0 or not is_on_floor() or knocked or posture_state == 2:
		return false
	var melhor: Muralha = null
	var melhor_z := VAULT_REACH
	var local_melhor := Vector3.ZERO
	for m in muralhas:
		var mm := m as Muralha
		if mm == null:
			continue
		var local := mm.global_transform.affine_inverse() * global_position
		if absf(local.x) > Muralha.WINDOW_W / 2.0 + 0.6 or absf(local.z) > melhor_z:
			continue
		melhor = mm
		melhor_z = absf(local.z)
		local_melhor = local
	if melhor == null:
		return false
	var lado := 1.0 if local_melhor.z >= 0.0 else -1.0     # de que lado da parede está o jogador (+Z = lado de dentro da curva)
	var x_pulo := clampf(local_melhor.x, -Muralha.WINDOW_W / 2.0, Muralha.WINDOW_W / 2.0)
	var outro := melhor.global_transform * Vector3(x_pulo, 0.0, -lado * 1.4)
	_vault_ini = global_position
	_vault_fim = Vector3(outro.x, global_position.y, outro.z)
	_vault_chao = global_position.y
	if not melhor.window_open():
		melhor.toggle_window()
	velocity = Vector3.ZERO
	jump_pending = false
	_vault_t = 0.0001
	return true


## Um quadro do pulo pela janela: anda do início ao fim e sobe num arco de VAULT_HEIGHT, com a animação de pulo.
func _passo_vault(delta: float) -> void:
	_vault_t += delta
	var k := clampf(_vault_t / VAULT_TIME, 0.0, 1.0)
	var pos := _vault_ini.lerp(_vault_fim, k)
	pos.y = _vault_chao + 4.0 * VAULT_HEIGHT * k * (1.0 - k)
	global_position = pos
	velocity = Vector3.ZERO
	var dir := Vector3(_vault_fim.x - _vault_ini.x, 0.0, _vault_fim.z - _vault_ini.z)
	if dir.length() > 0.001:
		body_yaw = atan2(-dir.x, -dir.z)
		rotation.y = body_yaw
	_anim.visible = not cam_rig.first_person
	_anim.update(0.0, true, false, 0.0, false, false, false)
	if k >= 1.0:
		_vault_t = 0.0
		velocity = Vector3.ZERO


func _muralha_quebrou(m: Muralha) -> void:
	muralhas.erase(m)


## Analógico tocado ou movido: a corrida (botão CORRER) desliga e o personagem só anda.
func cancelar_corrida() -> void:
	sprint_toggle = false
	sprint_held = false


## Abre ou fecha a janela da muralha mais próxima (até INTERACT_RANGE).
func _toggle_nearest_window() -> void:
	var best: Muralha = null
	var best_d := Muralha.INTERACT_RANGE
	for m in muralhas:
		var d := Vector2(m.global_position.x - global_position.x, m.global_position.z - global_position.z).length()
		if d <= best_d:
			best_d = d
			best = m
	if best != null:
		best.toggle_window()


# ---------- posturas, cura, EP e parede de gel ----------

func set_posture(s: int) -> void:
	posture_state = s
	var h := posture.stand_height
	_col.rotation_degrees = Vector3.ZERO
	if s == 1:
		h = posture.stand_height * posture.crouch_height_factor
	elif s == 2:
		h = posture.stand_height
		_col.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_shape.height = h
	var center := Vector3(0.0, 0.35, 0.0) if s == 2 else Vector3(0.0, h * 0.5, 0.0)
	_col.position = center


func _update_medkit(delta: float) -> void:
	var still := move_vec.length() < 0.05 and not fire_held and not aim_on
	if medkit_held and still and medkits > 0 and hp < MAX_HP:
		medkit_t += delta
		if medkit_t >= MEDKIT_TIME:
			hp = minf(MAX_HP, hp + MEDKIT_HEAL)
			medkits -= 1
			medkit_t = 0.0
	else:
		medkit_t = 0.0


func _update_inhaler(delta: float) -> void:
	if _inhale_t > 0.0:
		_inhale_t = maxf(0.0, _inhale_t - delta)
		hp = minf(MAX_HP, hp + INHALE_HEAL * delta / INHALE_TIME)


func _convert_ep(delta: float) -> void:
	if ep > 0.0 and hp < MAX_HP:
		var m := minf(ep, 6.0 * delta)
		ep -= m
		hp = minf(MAX_HP, hp + m)


func place_gel() -> void:
	var yaw := cam_rig.yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var p := global_position + fwd * 2.5
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3, 0), p + Vector3(0, -3, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var ground := global_position.y
	if not r.is_empty():
		ground = r.position.y
	var wall := GelWall.new()
	wall.position = Vector3(p.x, ground, p.z)
	wall.rotation.y = yaw
	get_parent().add_child(wall)
	gel_walls.append(wall)
	if gel_walls.size() > 3:
		var old = gel_walls.pop_front()
		if is_instance_valid(old):
			old.queue_free()
