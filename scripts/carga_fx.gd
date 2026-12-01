class_name CargaFX
extends Node
## Ajuste automático de carga: se o FPS fica baixo por um tempo, reduz os efeitos de menor prioridade
## (rastros e contornos); volta quando o FPS melhora. Ligado/desligado no painel (ajuste_automatico).

const FPS_BAIXO := 40.0
const FPS_ALTO := 58.0

var _baixo := 0.0
var _alto := 0.0


func _process(delta: float) -> void:
	var fps := Engine.get_frames_per_second()
	if fps < FPS_BAIXO:
		_baixo += delta
		_alto = 0.0
	elif fps > FPS_ALTO:
		_alto += delta
		_baixo = 0.0
	else:
		_baixo = 0.0
		_alto = 0.0
	var auto_on := bool(ShaderFX.cfg.get("ajuste_automatico", true))
	var novo := ShaderFX.proximo_nivel(ShaderFX.reducao, fps, _baixo, _alto, auto_on)
	if novo != ShaderFX.reducao:
		ShaderFX.reducao = novo
		_baixo = 0.0
		_alto = 0.0
