shader_type spatial;
// Contorno de inimigo (casco invertido): desenha só a face de trás da malha expandida ao longo da normal.
// Barato (uma passada opaca) e funciona com malhas skinadas. Ligado trocando o overlay do personagem
// (com ou sem este contorno), o que evita parâmetro de instância atravessando a cadeia de materiais.
render_mode cull_front, unshaded, depth_draw_opaque;

uniform vec4 contorno_cor : source_color = vec4(1.0, 0.25, 0.2, 1.0);
uniform float espessura : hint_range(0.0, 0.05) = 0.008;

void vertex() {
	VERTEX += NORMAL * espessura;
}

void fragment() {
	ALBEDO = contorno_cor.rgb;
}
