class_name Tatica
extends RefCounted
## Marcação tática (PING): o jogador marca uma região com um tipo. A marca aparece no radar e no esquadrão.
## Regras: cada marca dura DURACAO_S segundos; no máximo MAX_MARCAS ativas (entrando uma nova, sai a mais antiga).
## Guarda e expira as marcas; quem desenha é o HUD. O tempo entra de fora (segundos), então o teste não depende de relógio.

const DURACAO_S := 10.0
const MAX_MARCAS := 3
const TIPOS := ["ATACAR", "DEFENDER", "CUIDADO", "REAGRUPAR"]
## Regiões do menu de PING: nomes reais do mapa (os mesmos de AREAS). "AQUI" marca o lugar onde o jogador está.
const REGIOES := ["AQUI", "Base A", "Base B", "Praça Central", "Praça Norte", "Praça Sul", "Corredor Oeste",
	"Corredor Leste", "Túnel Central"]

var marcas: Array = []      # [{tipo, regiao, pos, expira}]


## Põe uma marca. Ignora tipo desconhecido e região vazia.
func marcar(tipo: String, regiao: String, pos: Vector3, agora: float) -> void:
	if not TIPOS.has(tipo) or regiao == "":
		return
	marcas.append({"tipo": tipo, "regiao": regiao, "pos": pos, "expira": agora + DURACAO_S})
	while marcas.size() > MAX_MARCAS:
		marcas.pop_front()


## Tira as marcas vencidas.
func atualiza(agora: float) -> void:
	marcas = marcas.filter(func(m: Dictionary) -> bool: return float(m["expira"]) > agora)


## Marcas ainda valendo em `agora` (sem alterar a lista).
func ativas(agora: float) -> Array:
	return marcas.filter(func(m: Dictionary) -> bool: return float(m["expira"]) > agora)


## Segundos que faltam para a marca vencer (0 se já venceu).
static func restante(m: Dictionary, agora: float) -> float:
	return maxf(0.0, float(m["expira"]) - agora)
