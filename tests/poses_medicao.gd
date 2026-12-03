extends SceneTree
## Diagnóstico (headless, sem física): mede a pose de cada clipe no boneco. Para cada clipe, varre o tempo e registra o
## osso mais baixo em relação à origem do personagem (pé em pé = 0). Serve para escolher o clipe de deitar sem afundar
## e para calibrar a altura (PRONE_LIFT) de cada pose.
## Rodar: godot --headless --path . -s res://tests/poses_medicao.gd

const CLIPES := ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Enter", "Sprint_Loop", "Sprint_Exit",
	"Jump_Start", "Jump_Loop", "Jump_Land", "Crouch_Idle_Loop", "Crawl_Enter", "Crawl_Idle_Loop", "Crawl_Fwd_Loop",
	"Crawl_Exit", "Swim_Idle_Loop", "Death01"]


func _initialize() -> void:
	_run()


func _nome(anim: AnimCharacter, nome: String) -> String:
	return nome if anim.anim_player.has_animation(nome) else nome.replace("_Loop", "")


func _run() -> void:
	await process_frame
	var anim := AnimCharacter.new()
	root.add_child(anim)
	await process_frame
	await process_frame
	anim.tree.active = false
	anim.model.position.y = 0.0
	var skel := anim._find(anim.model, "Skeleton3D") as Skeleton3D
	var pelve := skel.find_bone("pelvis")
	var cabeca := skel.find_bone("Head")
	print("ossos: %d; pelve=%d cabeça=%d" % [skel.get_bone_count(), pelve, cabeca])
	print("clipe                duração  ponto mais baixo (min / média / max)   pelve   cabeça  osso mais baixo")
	for nome in CLIPES:
		var n := _nome(anim, nome)
		if not anim.anim_player.has_animation(n):
			print("%-20s (não existe no arquivo)" % nome)
			continue
		anim.anim_player.play(n)
		var dur := anim.anim_player.current_animation_length
		var mais_baixo_min := 1e9
		var mais_baixo_max := -1e9
		var soma := 0.0
		var amostras := 0
		var pelve_soma := 0.0
		var cabeca_soma := 0.0
		var osso_baixo := ""
		var t := 0.0
		while t <= dur:
			anim.anim_player.seek(t, true)
			var menor := 1e9
			var menor_i := -1
			for i in skel.get_bone_count():
				if skel.get_bone_name(i) == "root":
					continue      # o osso raiz fica sempre na origem: mascararia o ponto mais baixo do corpo
				var y := (skel.global_transform * skel.get_bone_global_pose(i).origin).y - anim.global_position.y
				if y < menor:
					menor = y
					menor_i = i
			mais_baixo_min = minf(mais_baixo_min, menor)
			mais_baixo_max = maxf(mais_baixo_max, menor)
			soma += menor
			amostras += 1
			pelve_soma += (skel.global_transform * skel.get_bone_global_pose(pelve).origin).y - anim.global_position.y
			cabeca_soma += (skel.global_transform * skel.get_bone_global_pose(cabeca).origin).y - anim.global_position.y
			if t >= dur * 0.5 and osso_baixo == "":
				osso_baixo = skel.get_bone_name(menor_i)
			t += 0.05
		print("%-20s %6.2f   %+.3f / %+.3f / %+.3f                  %+.3f  %+.3f  %s" % [
			nome, dur, mais_baixo_min, soma / amostras, mais_baixo_max,
			pelve_soma / amostras, cabeca_soma / amostras, osso_baixo])
	quit(0)
