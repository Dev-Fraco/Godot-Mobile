extends SceneTree
## Medição do Comboio Fantasma por nível de qualidade: tempo de quadro e chamadas de desenho. Precisa de renderização
## (não roda em --headless). Rodar: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility
## -s res://tests/comboio_qualidade_medicao.gd
## O resultado é de renderização por software (Xvfb, sem GPU): não é medida de aparelho Android.

const QUADROS_AQUECER := 60
const QUADROS_MEDIR := 300


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cen := ComboioCenario.new()
	cen.construir(1234, true)
	root.add_child(cen)
	await process_frame
	await physics_frame
	var cam := Camera3D.new()
	cen.add_child(cam)
	cam.position = Vector3(300.0, 40.0, 250.0)
	cam.current = true
	cam.look_at(Vector3(330.0, 22.0, 300.0), Vector3.UP)

	for n in ComboioQualidade.NOMES.size():
		ComboioQualidade.aplicar(cen, n, root)
		for i in QUADROS_AQUECER:
			await process_frame
		var tempos: Array[float] = []
		var chamadas := 0.0
		for i in QUADROS_MEDIR:
			var t0 := Time.get_ticks_usec()
			await process_frame
			tempos.append(float(Time.get_ticks_usec() - t0) / 1000.0)
			chamadas += float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		tempos.sort()
		var media := 0.0
		for t in tempos:
			media += t
		media /= float(tempos.size())
		var p95: float = tempos[int(float(tempos.size()) * 0.95)]
		print("MEDICAO %-6s quadro médio %.1f ms, p95 %.1f ms, chamadas de desenho %.0f, instâncias %d, triângulos %d" % [
			ComboioQualidade.NOMES[n], media, p95, chamadas / float(QUADROS_MEDIR),
			ComboioQualidade.instancias_visiveis(cen), ComboioQualidade.triangulos_visiveis(cen)])

	print("MEDICAO: renderização por software (Xvfb). Não é medida de aparelho Android.")
	quit(0)
