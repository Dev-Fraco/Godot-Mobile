shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Grama em lâminas espetadas (MultiMesh). VERTEX.y e UV.y vão de 0 (raiz) a 1 (ponta) em cada lâmina.
// A lâmina se dobra e encurta onde há pisada (rastro das pegadas) e quando o jogador passa perto dela.

uniform sampler2D rastro : filter_linear, repeat_disable;   // mesma área e escala do mapa de pegadas
uniform vec2 origem = vec2(-60.0, -50.0);
uniform vec2 tamanho = vec2(120.0, 100.0);
uniform vec3 jogador = vec3(0.0, -50.0, 0.0);                // posição do jogador, atualizada pelo script
uniform vec3 cor_raiz : source_color = vec3(0.07, 0.13, 0.04);
uniform vec3 cor_ponta : source_color = vec3(0.34, 0.5, 0.16);

varying float v_tom;

void vertex() {
	mat4 m = MODEL_MATRIX;
	vec3 raiz = m[3].xyz;
	float h = length(m[1].xyz);          // altura da lâmina no mundo
	float t = VERTEX.y;                  // 0 na raiz, 1 na ponta
	vec3 w = (m * vec4(VERTEX, 1.0)).xyz;

	float semente = fract(sin(dot(raiz.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float angulo = semente * 6.2831853;
	vec2 dir = vec2(cos(angulo), sin(angulo));   // para onde a lâmina tomba numa pisada

	float pisada = textureLod(rastro, (raiz.xz - origem) / tamanho, 0.0).r;
	vec2 de = raiz.xz - jogador.xz;
	float perto = 1.0 - smoothstep(0.15, 0.6, length(de));
	if (perto > 0.0 && length(de) > 0.001) {
		dir = normalize(de);                     // perto do jogador, a lâmina se afasta dele
	}

	// pisada deita a lâmina quase no chão: o pé fica visível e o chão de terra aparece por baixo
	float dobra = clamp(max(pisada, perto), 0.0, 0.95);
	w.xz += dir * dobra * t * h * 0.9;
	w.y = raiz.y + (w.y - raiz.y) * (1.0 - dobra * 0.9);

	VERTEX = (inverse(m) * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_tom = semente;
}

void fragment() {
	float t = UV.y;
	vec3 c = mix(cor_raiz, cor_ponta, smoothstep(0.0, 1.0, t));
	ALBEDO = c * (0.85 + 0.3 * v_tom);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
