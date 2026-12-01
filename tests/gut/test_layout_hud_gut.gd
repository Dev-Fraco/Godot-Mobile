extends GutTest
## Layout do HUD: ids únicos, posições dentro da tela e sem botões sobrepostos (celular 2340x1080).


func test_ids_dos_botoes_sao_unicos() -> void:
	var seen := {}
	var dup := []
	for b in Hud.BUTTONS:
		if seen.has(b[0]):
			dup.append(b[0])
		seen[b[0]] = true
	assert_true(dup.is_empty(), "duplicados: %s" % str(dup))


func test_botoes_dentro_da_tela() -> void:
	for b in Hud.BUTTONS:
		assert_between(float(b[1]), 0.0, 1.0, "x de %s" % b[0])
		assert_between(float(b[2]), 0.0, 1.0, "y de %s" % b[0])


func test_botoes_nao_se_sobrepoem_em_celular() -> void:
	var w := 2340.0
	var h := 1080.0
	var pts := []
	for b in Hud.BUTTONS:
		pts.append([b[0], float(b[1]) * w, float(b[2]) * h, float(b[3]) * h])
	var bad := []
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			var a = pts[i]
			var c = pts[j]
			if Vector2(a[1], a[2]).distance_to(Vector2(c[1], c[2])) < a[3] + c[3]:
				bad.append("%s/%s" % [a[0], c[0]])
	assert_true(bad.is_empty(), "sobreposições: %s" % str(bad))
