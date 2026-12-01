class_name ShaderFX
extends RefCounted
## Aplica os efeitos escolhidos no painel (ShaderCatalog) ao jogo.
## Materiais compartilhados e parâmetros de instância: nenhum personagem, parede ou arma recebe cópia própria do shader.
## Os materiais são criados uma vez (cache) e atualizados ao mudar o painel; nenhuma alocação por quadro.

const SH_REALCE := preload("res://shaders/personagem_realce.gdshader")
const SH_CONTORNO := preload("res://shaders/personagem_contorno.gdshader")
const SH_PAREDE := preload("res://shaders/parede_pedra.gdshader")
const SH_FANT_ALFA := preload("res://shaders/parede_fantasma_alpha.gdshader")
const SH_FANT_PONT := preload("res://shaders/parede_fantasma_pontilhado.gdshader")
const TEX_PEDRA := preload("res://assets/textures/pedra_medieval.png")
const TEX_NORMAL := preload("res://assets/textures/pedra_medieval_normal.png")
const TEX_RACHADURAS := preload("res://assets/textures/rachaduras.png")

## Dicionário de efeitos em uso (é o Settings.fx). Definido por aplicar().
static var cfg: Dictionary = {}
## Environment do jogo (para o brilho de tela). Definido por main.gd.
static var ambiente: Environment = null
## Nível de redução por carga alta: 0 normal, 1 rastros reduzidos, 2 também sem contornos.
static var reducao := 0
static var _mats := {}
static var _armas := {}
## Valores padrão calculados uma vez (evita montar o dicionário a cada leitura).
static var _padrao: Dictionary = ShaderCatalog.padroes()


## Aplica o dicionário de efeitos: atualiza materiais compartilhados, armas em cena e o brilho de tela.
static func aplicar(fx: Dictionary) -> void:
	cfg = fx
	for nome in _mats:
		_atualizar(nome)
	_armas.clear()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for n in tree.get_nodes_in_group("armas_fx"):
			_reaplicar_arma(n as MeshInstance3D)
	if ambiente != null:
		ambiente.glow_enabled = _b("glow_on")


static func _b(id: String) -> bool:
	return bool(cfg.get(id, _padrao.get(id, false)))


static func _f(id: String) -> float:
	return float(cfg.get(id, _padrao.get(id, 0.0)))


static func _c(id: String) -> Color:
	return cfg.get(id, _padrao.get(id, Color.WHITE)) as Color


## Material compartilhado pelo nome (cria uma vez).
static func material(nome: String) -> ShaderMaterial:
	if not _mats.has(nome):
		var m := ShaderMaterial.new()
		match nome:
			"realce":
				m.shader = SH_REALCE
				m.next_pass = material("contorno")
			"realce_sem_contorno":
				m.shader = SH_REALCE
			"contorno":
				m.shader = SH_CONTORNO
			"parede":
				m.shader = SH_PAREDE
				m.set_shader_parameter("pedra_albedo", TEX_PEDRA)
				m.set_shader_parameter("pedra_normal", TEX_NORMAL)
				m.set_shader_parameter("rachaduras", TEX_RACHADURAS)
			"fantasma_alfa":
				m.shader = SH_FANT_ALFA
				m.set_shader_parameter("pedra_albedo", TEX_PEDRA)
			"fantasma_pontilhado":
				m.shader = SH_FANT_PONT
				m.set_shader_parameter("pedra_albedo", TEX_PEDRA)
		_mats[nome] = m
		_atualizar(nome)
	return _mats[nome]


static func _atualizar(nome: String) -> void:
	if not _mats.has(nome):
		return
	var m := _mats[nome] as ShaderMaterial
	match nome:
		"realce":
			m.set_shader_parameter("rim_on", _b("rim_on"))
			m.set_shader_parameter("rim_cor", _c("rim_cor"))
			m.set_shader_parameter("rim_intensidade", _f("rim_intensidade"))
			m.set_shader_parameter("rim_potencia", lerpf(6.0, 1.5, _f("rim_espessura")))
			m.set_shader_parameter("flash_cor", _c("flash_cor"))
			m.set_shader_parameter("flash_intensidade", _f("flash_intensidade"))
		"contorno":
			m.set_shader_parameter("contorno_cor", _c("contorno_cor"))
			m.set_shader_parameter("espessura", lerpf(0.002, 0.02, _f("contorno_espessura")))
		"parede":
			m.set_shader_parameter("escala_uv", 0.6)
			m.set_shader_parameter("intensidade_pedra", _f("pedra_intensidade"))
			m.set_shader_parameter("pedra_metalico", _f("pedra_metalico"))
			m.set_shader_parameter("pedra_rugosidade", _f("pedra_rugosidade"))
			m.set_shader_parameter("normal_on", _b("normal_on"))
			m.set_shader_parameter("normal_forca", _f("normal_forca"))
			m.set_shader_parameter("musgo_on", _b("musgo_on"))
			m.set_shader_parameter("musgo_cor", _c("musgo_cor"))
			m.set_shader_parameter("musgo_intensidade", _f("musgo_intensidade"))
			m.set_shader_parameter("rachadura_on", _b("rachadura_on"))
			m.set_shader_parameter("rachadura_intensidade", _f("rachadura_intensidade"))
			m.set_shader_parameter("dano_on", _b("dano_on"))
			m.set_shader_parameter("dano_intensidade", _f("dano_intensidade"))
		"fantasma_alfa", "fantasma_pontilhado":
			m.set_shader_parameter("alfa", _f("preview_alfa"))
			# sem o efeito de validade, a prévia fica neutra (cinza-claro) em vez de verde/vermelha
			if _b("preview_on"):
				m.set_shader_parameter("cor_valido", Color(0.3, 0.9, 0.4))
				m.set_shader_parameter("cor_invalido", Color(0.9, 0.3, 0.3))
			else:
				m.set_shader_parameter("cor_valido", Color(0.85, 0.85, 0.9))
				m.set_shader_parameter("cor_invalido", Color(0.85, 0.85, 0.9))


## Malhas de um nó (todas as MeshInstance3D descendentes com malha).
static func malhas(no: Node) -> Array:
	var saida: Array = []
	_coletar(no, saida)
	return saida


static func _coletar(n: Node, saida: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		saida.append(n)
	for c in n.get_children():
		_coletar(c, saida)


## Realce de personagem: overlay compartilhado (Rim Light e flash) nas malhas, sem tocar na textura original.
## Armas ficam de fora (têm o próprio tratamento de material).
static func ativar_realce(no: Node) -> void:
	for mi in malhas(no):
		var m := mi as MeshInstance3D
		if m.is_in_group("armas_fx"):
			continue
		m.material_overlay = material("realce_sem_contorno")
		m.set_instance_shader_parameter("flash", 0.0)


## Piscada de dano: a intensidade vai de 1 a 0 com um retorno suave, em cada malha do personagem.
static func hit_flash(no: Node) -> void:
	if not _b("flash_on") or no == null or not no.is_inside_tree():
		return
	var dur := _f("flash_duracao")
	for mi in malhas(no):
		var m := mi as MeshInstance3D
		if m.material_overlay == null:
			continue
		m.set_instance_shader_parameter("flash", 1.0)
		var t := m.create_tween()
		t.tween_method(func(v: float) -> void: m.set_instance_shader_parameter("flash", v), 1.0, 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Contorno de inimigo: ligado só quando o inimigo está à vista (decisão de quem chama) e se o efeito está ligado.
## Ligar troca o overlay para a versão com contorno; desligar volta para a versão sem.
static func contorno(no: Node, em_vista: bool) -> void:
	var ligado := em_vista and _b("contorno_on") and reducao < 2
	var alvo: ShaderMaterial = material("realce") if ligado else material("realce_sem_contorno")
	for mi in malhas(no):
		var m := mi as MeshInstance3D
		if m.material_overlay != null:
			m.material_overlay = alvo


## Material da parede de pedra (compartilhado por todas as paredes).
static func parede_material() -> ShaderMaterial:
	return material("parede")


## Material de madeira (portinholas da muralha): um só para todas as muralhas.
static func madeira_material() -> StandardMaterial3D:
	if not _mats.has("madeira"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.27, 0.14)
		m.roughness = 0.85
		_mats["madeira"] = m
	return _mats["madeira"]


## Material da prévia da parede: pontilhado (leve) ou translúcido, conforme o perfil.
static func fantasma_material() -> ShaderMaterial:
	return material("fantasma_pontilhado" if _b("preview_pontilhado") else "fantasma_alfa")


## Dano da parede: fração 0 (inteira) a 1 (quase destruída), por instância.
static func aplicar_dano(no: Node, fracao: float) -> void:
	for mi in malhas(no):
		var m := mi as MeshInstance3D
		if m.material_override is ShaderMaterial:
			m.set_instance_shader_parameter("dano", clampf(fracao, 0.0, 1.0))


## Validade da prévia: 1 verde (pode construir), 0 vermelha (inválida).
static func aplicar_valido(no: Node, ok: bool) -> void:
	for mi in malhas(no):
		var m := mi as MeshInstance3D
		if m.material_override is ShaderMaterial:
			m.set_instance_shader_parameter("valido", 1.0 if ok else 0.0)


## Arma: materiais PBR por superfície (metal onde a cor é cinza, não metálico nas demais) e brilho opcional.
## arma_id é o nome do modelo (ver ShaderCatalog.ARMAS_IDS).
static func aplicar_arma(no: Node, arma_id: String) -> void:
	for mi in malhas(no):
		var m := mi as MeshInstance3D
		m.add_to_group("armas_fx")
		m.set_meta("arma_id", arma_id)
		_reaplicar_arma(m)


static func _reaplicar_arma(m: MeshInstance3D) -> void:
	if m == null or m.mesh == null:
		return
	var arma_id := str(m.get_meta("arma_id", ""))
	for s in m.mesh.get_surface_count():
		m.set_surface_override_material(s, arma_material(m.mesh.surface_get_material(s), arma_id))


## Material de uma superfície de arma, cacheado por (material de origem, arma).
static func arma_material(base: Material, arma_id: String) -> Material:
	if not (base is StandardMaterial3D):
		return base
	var chave := "%d|%s" % [base.get_instance_id(), arma_id]
	if _armas.has(chave):
		return _armas[chave]
	var src := base as StandardMaterial3D
	var m := src.duplicate() as StandardMaterial3D
	var c := src.albedo_color
	var saturacao := maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
	var luminancia := (c.r + c.g + c.b) / 3.0
	if _b("metal_on"):
		m.metallic_specular = 0.25 + 0.5 * _f("metal_reflexo")
		if saturacao < 0.15:
			# cinza: metal
			m.metallic = _f("metal_metalico")
			m.roughness = _f("metal_rugosidade")
		else:
			# madeira e polímero (cores): não metálico e mais fosco
			m.metallic = 0.0
			m.roughness = 0.6
	if _b("emissivo_on") and _b("emissivo_" + arma_id) and luminancia > 0.7:
		m.emission_enabled = true
		m.emission = _c("emissivo_cor")
		m.emission_energy_multiplier = _f("emissivo_intensidade") * 3.0
	_armas[chave] = m
	return m


## Limite de rastros de tiro simultâneos (reduzido em carga alta).
static func rastros_max() -> int:
	var n := int(cfg.get("rastros_max", 10))
	if reducao >= 1:
		n = maxi(2, n / 2)
	return n


## Próximo nível de redução a partir do FPS observado. Reduz depois de 3 s abaixo de 40 FPS; volta depois de 5 s acima de 58.
## Só age quando o ajuste automático está ligado. Função pura: testável sem o jogo rodando.
static func proximo_nivel(atual: int, fps: float, tempo_baixo: float, tempo_alto: float, auto_on: bool) -> int:
	if not auto_on:
		return 0
	if tempo_baixo >= 3.0 and atual < 2:
		return atual + 1
	if tempo_alto >= 5.0 and atual > 0:
		return atual - 1
	return atual
