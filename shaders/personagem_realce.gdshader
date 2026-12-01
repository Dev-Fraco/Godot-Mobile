shader_type spatial;
// Realce do personagem (overlay aditivo, sem alterar a textura original): Rim Light nas bordas e flash de dano.
// O flash é parâmetro de instância: cada personagem tem o seu, sem duplicar o material.
render_mode blend_add, unshaded, cull_back, depth_draw_never;

uniform bool rim_on = true;
uniform vec4 rim_cor : source_color = vec4(0.55, 0.8, 1.0, 1.0);
uniform float rim_intensidade : hint_range(0.0, 1.0) = 0.45;
// potência do fresnel: maior = borda mais fina
uniform float rim_potencia : hint_range(1.0, 8.0) = 3.0;
uniform vec4 flash_cor : source_color = vec4(1.0, 0.1, 0.1, 1.0);
uniform float flash_intensidade : hint_range(0.0, 1.0) = 0.75;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	vec3 cor = vec3(0.0);
	if (rim_on) {
		cor += rim_cor.rgb * (pow(fresnel, rim_potencia) * rim_intensidade);
	}
	cor += flash_cor.rgb * (flash * flash_intensidade);
	ALBEDO = cor;
	ALPHA = 1.0;
}
