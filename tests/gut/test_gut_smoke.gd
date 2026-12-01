extends GutTest
## Teste de fumaça do GUT: confirma que o addon roda e que o Godot do projeto é 4.4 ou mais novo (requisito do Godot MCP).


func test_gut_roda_com_godot_4_4_ou_mais_novo() -> void:
	var v := Engine.get_version_info()
	assert_eq(v["major"], 4, "Godot 4")
	assert_gte(v["minor"], 4, "Godot 4.4 ou mais novo")
