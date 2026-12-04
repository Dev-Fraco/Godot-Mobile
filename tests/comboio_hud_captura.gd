extends SceneTree
## Captura (precisa de tela) das duas telas do HUD do Comboio no formato de celular em paisagem, 2340x1080. Salva
## build/hud_caminhao.png e build/hud_drone.png. Rodar:
## xvfb-run -a -s "-screen 0 2400x1200x24" godot --path . --rendering-method gl_compatibility -s res://tests/comboio_hud_captura.gd

const CENA := "res://scenes/comboio.tscn"


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _salvar(nome: String) -> void:
	await RenderingServer.frame_post_draw
	var imagem := root.get_texture().get_image()
	var caminho := ProjectSettings.globalize_path("res://build/" + nome)
	imagem.save_png(caminho)
	print("CAPTURA %s (%dx%d)" % [caminho, imagem.get_width(), imagem.get_height()])


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(2340, 1080))
	await process_frame
	var jogo: ComboioJogo = load(CENA).instantiate()
	root.add_child(jogo)
	await _quadros(150)
	jogo._trocar_para_carro()   # mostra o painel do carro (no jogo real, isso acontece ao entrar)
	jogo.definir_analogico("principal", Vector2(0.4, 0.7))
	await _quadros(20)
	await _salvar("hud_caminhao.png")

	jogo.pressionar_acao("drone")
	await _quadros(60)
	jogo.definir_analogico("acelerador", Vector2(0.0, 0.5))
	jogo.definir_analogico("atitude", Vector2(0.3, -0.4))
	await _quadros(30)
	await _salvar("hud_drone.png")
	# diagnóstico: a mesma cena sem a interface, para separar a faixa escura da tela 3D da do HUD
	jogo.hud.visible = false
	await _salvar("hud_drone_sem_hud.png")
	quit(0)
