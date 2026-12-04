class_name ComboioBotCerebro
extends RefCounted
## Cérebro dos bots do Comboio Fantasma: escolhe o que fazer agora com base no que o bot percebe (vida, peça na mão, carro,
## inimigo à vista, tiro ouvido, memória do time). É uma função pura, sem nós: o teste roda sem cena.
## Prioridades, de cima para baixo: 1) ferido e o inimigo à vista: se abriga; 2) é o motorista com o carro ligado: dirige;
## 3) carro pronto e nosso: o motorista liga, os outros protegem; 4) inimigo à vista e coragem: ataca; 5) carrega peça:
## leva ao carro; 6) inimigo perto do carro: defende; 7) peça livre no chão: pega; 8) lembra ou ouviu o inimigo: procura;
## 9) senão, patrulha perto da base. Cada bot tem personalidade própria (coragem, reação e precisão), sorteada na criação.

enum Acao { PATRULHAR, PEGAR_PECA, LEVAR_PECA, LIGAR_CARRO, DIRIGIR, ATACAR, PROTEGER_CARRO, COBERTURA, PROCURAR }

const NOMES := ["Patrulhar", "Pegar peça", "Levar peça", "Ligar carro", "Dirigir", "Atacar", "Proteger carro", "Cobertura", "Procurar"]


## Personalidade de um bot, sorteada com a semente dele. coragem: 0 (medroso) a 1 (vai para cima). reacao: segundos até
## atirar depois de ver o inimigo. precisao: 0 a 1, quanto acerta.
static func personalidade(rng: RandomNumberGenerator) -> Dictionary:
	return {
		"coragem": rng.randf_range(0.2, 0.9),
		"reacao": rng.randf_range(0.3, 0.75),
		"precisao": rng.randf_range(0.5, 0.9),
	}


## Decide a ação. p é um dicionário com: vida (0 a 1), coragem, carregando (bool), dist_peca (m até a peça livre mais perto),
## carro_nosso (bool: o carro é deste time ou ainda não tem dono), pecas_no_carro (int), carro_ligado (bool),
## motorista (bool), inimigo_visivel (bool), dist_inimigo (m), inimigo_perto_do_carro (bool), ouviu (bool),
## lembrado (bool: viu o inimigo há pouco, pela memória do time).
static func decidir(p: Dictionary) -> int:
	var coragem: float = p.get("coragem", 0.5)
	var vida: float = p.get("vida", 1.0)
	var visivel: bool = p.get("inimigo_visivel", false)
	var carro_nosso: bool = p.get("carro_nosso", true)
	var carregando: bool = p.get("carregando", false)
	var limite_ferido := 0.35 - 0.15 * coragem
	if vida < limite_ferido and visivel:
		return Acao.COBERTURA
	if p.get("carro_ligado", false) and p.get("motorista", false):
		return Acao.DIRIGIR
	if carro_nosso and int(p.get("pecas_no_carro", 0)) >= 5 and not p.get("carro_ligado", false):
		return Acao.LIGAR_CARRO if p.get("motorista", false) else Acao.PROTEGER_CARRO
	if visivel and coragem >= 0.3 and (float(p.get("dist_inimigo", INF)) < 40.0 or not carregando):
		return Acao.ATACAR
	if carregando and carro_nosso:
		return Acao.LEVAR_PECA
	if p.get("inimigo_perto_do_carro", false) and carro_nosso:
		return Acao.PROTEGER_CARRO
	if not carregando and carro_nosso and float(p.get("dist_peca", INF)) < INF:
		return Acao.PEGAR_PECA
	if p.get("lembrado", false):
		return Acao.PROCURAR if coragem >= 0.5 else Acao.PROTEGER_CARRO
	if p.get("ouviu", false):
		return Acao.PROCURAR
	if carro_nosso and int(p.get("pecas_no_carro", 0)) > 0:
		return Acao.PROTEGER_CARRO
	return Acao.PATRULHAR


## Nome legível de uma ação (para o teste e a interface).
static func nome(acao: int) -> String:
	return NOMES[clampi(acao, 0, NOMES.size() - 1)]
