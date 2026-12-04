shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Folhas e galhos de uma árvore. O vento são rajadas de seno com fase por árvore (a posição dela no mundo), para as
// árvores não balançarem em sincronia. Quanto mais alto o vértice, mais ele se move, até altura_copa. O tronco usa outro
// material e não se mexe. A máscara de folha (PNG em tons de cinza) recorta as folhas: o que fica abaixo do corte some.
uniform sampler2D textura_cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mascara_folha : filter_linear_mipmap, repeat_enable;
uniform float forca_vento : hint_range(0.0, 1.0) = 0.25;      // m, deslocamento máximo no topo da copa
uniform float velocidade_vento : hint_range(0.0, 6.0) = 1.4;
uniform float altura_copa : hint_range(0.5, 10.0) = 4.5;      // m, altura em que o movimento chega ao máximo
uniform float corte_alfa : hint_range(0.0, 1.0) = 0.5;

void vertex() {
	vec3 origem = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float escala = length(MODEL_MATRIX[1].xyz);
	float t = TIME * velocidade_vento + origem.x * 0.41 + origem.z * 0.27;
	float rajada = 0.6 * sin(t) + 0.4 * sin(t * 2.3 + VERTEX.y * 1.7);
	float altura = VERTEX.y * escala;
	float peso = clamp(altura / altura_copa, 0.0, 1.0);
	peso *= peso;
	// o deslocamento é em metros do mundo; o VERTEX está no espaço do modelo, então divide pela escala
	VERTEX.x += rajada * forca_vento * peso / escala;
	VERTEX.z += 0.5 * rajada * forca_vento * peso / escala;
}

void fragment() {
	float a = texture(mascara_folha, UV).r;
	if (a < corte_alfa) {
		discard;
	}
	ALBEDO = texture(textura_cor, UV).rgb;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
}
