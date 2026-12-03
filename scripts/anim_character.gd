class_name AnimCharacter
extends Node3D
## Personagem animado: modelo Superhero masculino (CC0, Quaternius) com clipes da Universal Animation Library (CC0).
## Árvore de animação em código:
##  - "stand" / "crouch": mistura por velocidade (parado, andando, correndo, sprint);
##  - "air": pulo em loop; "down": caído (nocaute);
##  - camada de mira (Blend2): só a parte de cima do corpo vai para a pose de mirar, com o filtro de ossos.

const MODEL := "res://assets/characters/superhero_male/Superhero_Male_FullBody.gltf"
const ANIM_LIB := "res://assets/animations/UAL1.glb"   # Universal Animation Library (CC0), versão completa, sem movimento de raiz
const XFADE := 0.15
const RITMO_RASTEJAR := 0.28  # m/s que a mão/antebraço apoiado percorre no clipe Crawl_Fwd_Loop (escala 1), medido em tests/ritmo_diag.gd
const RITMO_CORRIDA := 8.5    # m/s que a ponta do pé apoiado percorre no clipe Sprint_Loop (escala 1), medido em tests/ritmo_diag.gd
const POS_CORRIDA := 7.0      # posição do clipe de corrida no espaço de mistura
const TROCA_CORRIDA := 5.5    # m/s: a partir daqui corre (Sprint_Loop); abaixo, trota (Jog_Fwd_Loop)
const VEL_DEITAR := 1.6       # o Crawl_Enter / Crawl_Exit (2 s) rodam mais depressa: deitar e levantar não podem demorar
## Locomoção sem mistura entre clipes: misturar andar e trote faz o pé deslizar (os passos têm fases diferentes).
## Cada velocidade toca um clipe só, com a escala que faz o pé ficar parado no chão (medido em tests/deslize_test.gd):
## o clipe Walk_Loop percorre 1,0 m/s nos pés e o Jog_Fwd 5,7 m/s. Abaixo de TROCA_TROTE anda; acima, trota.
const TROCA_TROTE := 2.75
const RITMO_ANDAR := 1.0      # m/s que os pés percorrem no clipe de andar (escala 1)
const RITMO_TROTE := 5.7      # m/s que os pés percorrem no clipe de trote (escala 1)
const RITMO_AGACHADO := 1.11  # m/s que os pés percorrem no clipe de andar agachado (escala 1), medido com tests/deslize_test.gd
const POS_ANDAR := 1.5        # posição do clipe de andar no espaço de mistura (só um clipe por vez)
const POS_TROTE := 4.0        # posição do clipe de trote
const UPPER_BONES := ["spine_01", "spine_02", "spine_03", "neck_01", "Head",
	"clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]

const GANHO_GIRO := 0.05       # s: quanto a arma fica para trás, por rad/s de giro da mira
const DESCE_CORRENDO := 0.22   # rad (~12,6°) que a arma desce quando corre sem mirar

var model: Node3D
var anim_player: AnimationPlayer
var tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _state := ""
var _gun: BoneAttachment3D
var _gun_holder: Node3D
var _torso: TorsoPitch    # inclinação do tronco para cima/baixo (aplicada depois das animações)
var _skel: Skeleton3D     # esqueleto onde a inclinação é escrita
var _muzzle_local := Vector3.ZERO   # ponta do cano no eixo local do suporte da arma
var _mola := ArmaMola.new()         # física da arma na mão: coice, atraso ao girar e descer ao correr
var _corrida := 0.0                 # 0 parado ou mirando; 1 correndo sem mirar (a arma desce)
var _yaw_ant := 0.0                 # mira do quadro anterior, para medir o giro
var _pitch_ant := 0.0
var _giro_pronto := false           # falso no primeiro quadro: ainda não há giro para medir
var _pulo_agora := false            # o jogador acabou de pular: a próxima fase no ar começa com o impulso (Jump_Start)
var _elev_pedida := 0.0             # graus: a mira vertical pedida pela câmera (positivo = para cima), sem limite


func _ready() -> void:
	model = (load(MODEL) as PackedScene).instantiate()
	model.rotation.y = PI   # o modelo olha para +Z; o corpo do jogador olha para -Z
	add_child(model)
	_bind_skin()
	ShaderFX.ativar_realce(model)
	# tronco: a inclinação é escrita no esqueleto a cada quadro, depois que a animação já pôs a pose (ver _process)
	_skel = _find(model, "Skeleton3D") as Skeleton3D
	if _skel != null:
		_torso = TorsoPitch.new()
		add_child(_torso)
	anim_player = AnimationPlayer.new()
	model.add_child(anim_player)
	anim_player.add_animation_library("", _load_clips())
	_build_tree()
	tree.active = true
	_playback = tree.get("parameters/sm/playback")
	_playback.start("stand")
	_state = "stand"


## Liga a malha ao esqueleto. Sem isso o corpo fica sempre na pose de repouso (T) e não acompanha a animação: o personagem desliza.
func _bind_skin() -> void:
	var skel := _find(model, "Skeleton3D") as Skeleton3D
	if skel == null:
		return
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.skeleton = m.get_path_to(skel)


## Copia todos os clipes do arquivo da biblioteca para o AnimationPlayer do modelo (mesmo esqueleto, mesma ordem de ossos).
func _load_clips() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var src_scene := (load(ANIM_LIB) as PackedScene).instantiate()
	var src := _find(src_scene, "AnimationPlayer") as AnimationPlayer
	if src != null:
		for n in src.get_animation_list():
			lib.add_animation(n, src.get_animation(n))
	src_scene.free()
	return lib


func _build_tree() -> void:
	var sm := AnimationNodeStateMachine.new()
	var stand := AnimationNodeBlendSpace1D.new()
	stand.add_blend_point(_clip("Idle_Loop"), 0.0)
	stand.add_blend_point(_clip("Walk_Loop"), 1.5)
	stand.add_blend_point(_clip("Jog_Fwd_Loop"), 4.0)
	stand.add_blend_point(_clip("Sprint_Loop"), 7.0)      # corrida: passada de sprint (Universal Animation Library, CC0)
	var crouch := AnimationNodeBlendSpace1D.new()
	crouch.add_blend_point(_clip("Crouch_Idle_Loop"), 0.0)
	crouch.add_blend_point(_clip("Crouch_Fwd_Loop"), 1.5)
	# andar/correr e agachar passam pelo "ritmo" (escala de tempo): o pé acompanha a velocidade do corpo
	sm.add_node("stand", _ritmo(stand))
	sm.add_node("crouch", _ritmo(crouch))
	# pulo em três fases: o impulso (Jump_Start) passa sozinho para o loop no ar; ao pousar toca Jump_Land e volta ao andar
	sm.add_node("air", _clip("Jump_Start"))
	sm.add_node("air_loop", _clip("Jump_Loop"))
	sm.add_node("land", _clip("Jump_Land"))
	sm.add_node("down", _clip("Death01"))
	# de bruços: Crawl_Idle_Loop (deitado de barriga para baixo, parado) e Crawl_Fwd_Loop (rastejando).
	# Sem elevação do modelo: o ponto mais baixo do corpo fica no chão (medido em tests/poses_medicao.gd)
	var prone_mistura := AnimationNodeBlendSpace1D.new()
	prone_mistura.add_blend_point(_clip("Crawl_Idle_Loop"), 0.0)
	prone_mistura.add_blend_point(_clip("Crawl_Fwd_Loop"), 1.0)
	sm.add_node("prone", _ritmo(prone_mistura))
	# deitar e levantar: os clipes de transição da biblioteca (Crawl_Enter / Crawl_Exit) descem e sobem o corpo sem
	# atravessar o chão; a mistura direta entre a pose em pé e a deitada atravessava (ver tests/chao_pose_test.gd)
	sm.add_node("prone_enter", _ritmo(_clip("Crawl_Enter")))
	sm.add_node("prone_exit", _ritmo(_clip("Crawl_Exit")))
	var names := ["stand", "crouch", "air", "air_loop", "land", "down", "prone", "prone_enter", "prone_exit"]
	# passagens automáticas (o clipe termina e segue sozinho): impulso -> loop, pouso -> andar, deitar -> de bruços, levantar -> andar
	var automaticas := {"air": "air_loop", "land": "stand", "prone_enter": "prone", "prone_exit": "stand"}
	for a in names:
		for b in names:
			if a != b and automaticas.get(a, "") != b:
				var t := AnimationNodeStateMachineTransition.new()
				t.xfade_time = XFADE
				sm.add_transition(a, b, t)
	for a in automaticas:
		var ao_terminar := AnimationNodeStateMachineTransition.new()
		ao_terminar.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
		ao_terminar.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
		sm.add_transition(a, automaticas[a], ao_terminar)

	var blend := AnimationNodeBlend2.new()
	blend.filter_enabled = true
	for b in UPPER_BONES:
		blend.set_filter_path(NodePath("Armature/Skeleton3D:" + b), true)

	var root := AnimationNodeBlendTree.new()
	root.add_node("sm", sm)
	root.add_node("aim_pose", _clip("Pistol_Aim_Neutral"))
	root.add_node("aim", blend)
	root.connect_node("aim", 0, "sm")
	root.connect_node("aim", 1, "aim_pose")
	root.connect_node("output", 0, "aim")

	tree = AnimationTree.new()
	# a animação roda na física (sempre antes do processo de quadro, onde a inclinação é aplicada por cima)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	add_child(tree)
	tree.tree_root = root
	tree.anim_player = tree.get_path_to(anim_player)


## O importador do Godot tira o sufixo "_Loop" dos nomes e marca o loop sozinho: aceita os dois nomes.
func _clip(clip_name: String) -> AnimationNodeAnimation:
	var n := AnimationNodeAnimation.new()
	n.animation = clip_name if anim_player.has_animation(clip_name) else clip_name.replace("_Loop", "")
	return n


## Atualiza a pose a cada quadro. speed em m/s (velocidade horizontal), aiming 0..1 (camada de mira).
## down: nocauteado (queda); prone: de bruços.
func update(speed: float, airborne: bool, crouching: bool, aiming: float, down: bool, prone: bool = false, reverso: bool = false) -> void:
	if _playback == null:
		return
	# a arma desce só quando corre sem mirar: 3,5 m/s começa, 6 m/s é corrida cheia
	_corrida = clampf((speed - 3.5) / 2.5, 0.0, 1.0) * (1.0 - clampf(aiming, 0.0, 1.0))
	var target := "stand"
	if down:
		target = "down"
	elif prone:
		target = "prone"
	elif airborne:
		target = "air"
	elif crouching:
		target = "crouch"
	if target != _state:
		if _state == "prone" and target == "stand":
			_playback.travel("prone_exit")   # levantar: Crawl_Exit, que volta sozinho ao andar
		elif _state == "prone" and target != "prone":
			_playback.start(target)          # caído ou agachado: sem animação de levantar
		elif target == "prone":
			_playback.travel("prone_enter")  # deitar: Crawl_Enter, que passa sozinho para o loop de bruços
		elif _state == "air" and target == "stand":
			# pousou: parado toca a aterrissagem (Jump_Land); andando ou correndo vai direto para o andar, porque o clipe
			# de aterrissagem é parado e o pé deslizaria no chão (medido em tests/queda_correndo_test.gd)
			_playback.travel("land" if speed < 1.0 else "stand")
		elif target == "air":
			# pulo: começa com o impulso (Jump_Start); cair de uma borda vai direto para o loop de ar
			_playback.travel("air" if _pulo_agora else "air_loop")
		else:
			_playback.travel(target)
		_pulo_agora = false
		_state = target
	# a altura do modelo não é zerada aqui: _encostar_no_chao (em _process) decide quanto ele sobe
	# deitado não usa a pose de mira de pé: ela levava as mãos para baixo do chão e o modelo inteiro subia (flutuava)
	tree.set("parameters/aim/blend_amount", 0.0 if prone else clampf(aiming, 0.0, 1.0))
	# um clipe por vez (sem mistura): parado = pose de espera; andando = andar, trote ou corrida, na escala dos pés
	var parado := speed < 0.2
	var pos := 0.0 if parado else (POS_ANDAR if speed < TROCA_TROTE else (POS_TROTE if speed < TROCA_CORRIDA else POS_CORRIDA))
	var ideal := RITMO_ANDAR if speed < TROCA_TROTE else (RITMO_TROTE if speed < TROCA_CORRIDA else RITMO_CORRIDA)
	var escala := 1.0 if parado else clampf(speed / ideal, 0.25, 3.0)
	var escala_agachado := 1.0 if parado else clampf(speed / RITMO_AGACHADO, 0.25, 3.0)
	if reverso and not parado:
		escala = -escala         # andando para trás (mirando): o clipe toca de trás para frente
		escala_agachado = -escala_agachado
	tree.set("parameters/sm/stand/bs/blend_position", pos)
	tree.set("parameters/sm/crouch/bs/blend_position", pos)
	tree.set("parameters/sm/stand/ritmo/scale", escala)
	tree.set("parameters/sm/crouch/ritmo/scale", escala_agachado)
	# de bruços: parado = Crawl_Idle_Loop; rastejando = Crawl_Fwd_Loop, na escala dos pés
	tree.set("parameters/sm/prone/bs/blend_position", 0.0 if parado else 1.0)
	tree.set("parameters/sm/prone/ritmo/scale", 1.0 if parado else clampf(speed / RITMO_RASTEJAR, 0.25, 3.0))
	tree.set("parameters/sm/prone_enter/ritmo/scale", VEL_DEITAR)
	tree.set("parameters/sm/prone_exit/ritmo/scale", VEL_DEITAR)


## Envolve um espaço de mistura num nó de escala de tempo ("ritmo").
func _ritmo(mistura: AnimationNode) -> AnimationNodeBlendTree:
	var arvore := AnimationNodeBlendTree.new()
	arvore.add_node("bs", mistura)
	arvore.add_node("ritmo", AnimationNodeTimeScale.new())
	arvore.connect_node("ritmo", 0, "bs")
	arvore.connect_node("output", 0, "ritmo")
	return arvore


## Fica de pé agora, sem animação de levantar (usado ao apertar CORRER deitado).
func stand_now() -> void:
	if _playback == null:
		return
	_playback.start("stand")
	_state = "stand"
	model.position.y = 0.0


func _process(delta: float) -> void:
	# 1) a inclinação do tronco, somada por cima da pose que a animação acabou de escrever na física
	if _torso != null:
		_torso.aplicar(_skel, delta)
	# 1b) nenhum osso abaixo do pé: se a pose (aterrissagem, transição) empurrar algum osso para baixo do chão, o modelo sobe
	_encostar_no_chao(delta)
	# 2) a arma aponta para onde o tronco aponta: a frente do corpo, inclinada pela elevação atual da coluna
	if _gun_holder != null and model != null:
		var fwd := model.global_transform.basis.z.normalized()
		var ang := _elevacao_arma()
		var dir := fwd * cos(ang) + Vector3.UP * sin(ang)
		_gun_holder.global_basis = Basis.looking_at(-dir, Vector3.UP) * _passo_arma(dir, delta)


## Física da arma: a mira vai para `dir`; por cima dela, a mola da arma atrasa quando a mira gira, desce quando corre e
## volta do coice. Devolve a rotação (em relação à mira) que a arma tem neste quadro.
func _passo_arma(dir: Vector3, delta: float) -> Basis:
	var yaw := atan2(dir.x, dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	var alvo := Vector3(_corrida * DESCE_CORRENDO, 0.0, 0.0)
	if _giro_pronto and delta > 0.0:
		var dyaw := wrapf(yaw - _yaw_ant, -PI, PI) / delta
		var dpitch := (pitch - _pitch_ant) / delta
		# x positivo abaixa o cano e y positivo o vira para +X: a arma fica para trás do giro, então o sinal é oposto
		alvo.x += dpitch * GANHO_GIRO
		alvo.y = -dyaw * GANHO_GIRO
	_yaw_ant = yaw
	_pitch_ant = pitch
	_giro_pronto = true
	_mola.passo(delta, alvo)
	return Basis.from_euler(_mola.angulo)


## Coice de um tiro (rad/s de impulso): o cano sobe e balança um pouco de lado. Espingarda manda um impulso maior.
func recuar(forca: float) -> void:
	_mola.empurrar(Vector3(-forca, randf_range(-0.3, 0.3) * forca, 0.0))


## Sobe o modelo se algum osso ficar abaixo do pé (a origem do personagem, que está no chão). No ar não mexe: pernas
## esticadas para baixo na fase de voo são normais. Suavizado, para não tremer. Medido em tests/chao_pose_test.gd.
func _encostar_no_chao(delta: float) -> void:
	if _skel == null or model == null or _state == "air":
		return
	var menor := 1e9
	for i in _skel.get_bone_count():
		if _skel.get_bone_name(i) == "root":
			continue          # o osso raiz fica sempre na origem: não é o corpo
		menor = minf(menor, (_skel.global_transform * _skel.get_bone_global_pose(i).origin).y)
	var base := menor - model.position.y             # o ponto mais baixo sem a elevação atual
	var alvo := maxf(0.0, global_position.y - base)  # quanto o modelo precisa subir para o ponto mais baixo ficar no pé
	model.position.y = lerpf(model.position.y, alvo, clampf(delta * 20.0, 0.0, 1.0))


## O jogador pulou (chamado pelo Player no instante do impulso): a fase no ar começa com o Jump_Start.
func marcar_pulo() -> void:
	_pulo_agora = true


## Elevação do tronco em graus (positivo = olhar para cima). O TorsoPitch limita (-60 a +75) e suaviza.
func definir_elevacao(graus: float) -> void:
	_elev_pedida = graus
	if _torso != null:
		_torso.definir_elevacao(graus)


## Elevação da arma, em radianos. De pé, a arma segue a coluna. Deitado a coluna não se inclina (o TorsoPitch fica
## desligado), então a arma segue a mira da câmera, com os mesmos limites do tronco: o cano aponta para onde o tiro vai.
func _elevacao_arma() -> float:
	if _state == "prone" and _torso != null:
		return deg_to_rad(clampf(_elev_pedida, _torso.limite_para_baixo_graus, _torso.limite_para_cima_graus))
	return _torso.elevacao_atual() if _torso != null else 0.0


## Liga ou desliga a inclinação do tronco (desligada em deitado e nocauteado).
func definir_inclinacao_ativa(on: bool) -> void:
	if _torso != null:
		_torso.definir_ativo(on)


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null


## Arma na mão direita: o modelo 3D da arma (GLB) preso ao osso da mão. O modelo do pacote aponta o cano para -Z;
## no suporte a frente é +Z, então gira 180° em Y. A empunhadura (35% da altura, 30% do comprimento a partir da coronha) fica na palma.
func set_weapon_config(cfg: WeaponConfig) -> void:
	var skel := _find(model, "Skeleton3D") as Skeleton3D
	if skel == null:
		return
	if _gun == null:
		_gun = BoneAttachment3D.new()
		_gun.bone_name = "hand_r"
		skel.add_child(_gun)
	for c in _gun.get_children():
		c.queue_free()
	_gun_holder = Node3D.new()
	_mola.zerar()
	# o cano aponta para a frente do personagem: a direção "frente" (+Z do esqueleto) vista pelo osso da mão
	var bone_basis := skel.get_bone_global_rest(skel.find_bone("hand_r")).basis
	var forward_in_bone := (bone_basis.inverse() * Vector3(0, 0, 1)).normalized()
	_gun_holder.quaternion = Quaternion(Vector3.BACK, forward_in_bone)
	_gun.add_child(_gun_holder)
	_muzzle_local = Vector3(0.0, 0.0, 0.2)
	if cfg == null or cfg.model == null:
		return
	var arma := cfg.model.instantiate() as Node3D
	arma.rotation.y = PI
	_gun_holder.add_child(arma)
	ShaderFX.aplicar_arma(arma, cfg.model.resource_path.get_file().get_basename())
	var caixa := WeaponConfig.caixa_no_espaco(arma, _gun_holder)
	var pega := Vector3(0.0, caixa.position.y + caixa.size.y * 0.35, caixa.position.z + caixa.size.z * 0.3)
	arma.position = -pega
	caixa.position -= pega
	_muzzle_local = Vector3(0.0, caixa.get_center().y, caixa.end.z)


## Ponto de saída da bala: a ponta do cano. Sem arma, a altura do peito.
func muzzle_position() -> Vector3:
	if _gun_holder == null:
		return global_position + Vector3(0, 1.4, 0)
	return _gun_holder.global_transform * _muzzle_local


