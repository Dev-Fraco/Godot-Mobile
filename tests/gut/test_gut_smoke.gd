extends GutTest
## Teste de fumaça do GUT: confirma que o addon roda com o Godot 4.3 do projeto.


func test_gut_roda_com_godot_do_projeto() -> void:
	assert_eq(Engine.get_version_info()["major"], 4, "Godot 4")
	assert_eq(Engine.get_version_info()["minor"], 3, "Godot 4.3")
