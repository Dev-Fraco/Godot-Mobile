shader_type spatial;
// Prévia de construção no modo leve: sem blend. Parte dos pixels é descartada em padrão de pontos, então
// a prévia parece translúcida sem o custo de mistura (opaca no pass de profundidade, sem problemas de ordenação).
render_mode depth_draw_opaque, unshaded, cull_disabled;

uniform sampler2D pedra_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 cor_valido : source_color = vec3(0.3, 0.9, 0.4);
uniform vec3 cor_invalido : source_color = vec3(0.9, 0.3, 0.3);
uniform float alfa : hint_range(0.1, 1.0) = 0.55;
uniform float escala_uv = 0.6;
instance uniform float valido : hint_range(0.0, 1.0) = 1.0;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
	if (r > alfa) {
		discard;
	}
	vec3 tex = texture(pedra_albedo, w_pos.xz * escala_uv).rgb;
	float lum = (tex.r + tex.g + tex.b) / 3.0;
	vec3 tinta = mix(cor_invalido, cor_valido, valido);
	ALBEDO = tinta * (0.6 + 0.4 * lum);
}
