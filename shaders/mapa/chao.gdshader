shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Chão do mapa: grama, terra, concreto e piso rachado, com degradê entre elas.
// O mapa de pesos (gera_splat.py) diz quanto de cada textura há em cada ponto (R grama, G terra, B concreto, A rachado).
// A borda é deslocada por ruído, então a transição não tem linha reta.

uniform sampler2D pesos : filter_linear, repeat_disable;
uniform sampler2D rastro : filter_linear, repeat_disable;   // pegadas: 1 onde alguém pisou (mesma área do mapa de pesos)
uniform vec2 origem = vec2(-60.0, -50.0);
uniform vec2 tamanho = vec2(120.0, 100.0);
uniform vec3 cor_a0 : source_color = vec3(0.11, 0.19, 0.07);
uniform vec3 cor_b0 : source_color = vec3(0.2, 0.28, 0.1);
uniform float escala0 = 1.4;
uniform float relevo0 = 0.8;
uniform vec3 cor_a1 : source_color = vec3(0.27, 0.21, 0.14);
uniform vec3 cor_b1 : source_color = vec3(0.4, 0.31, 0.21);
uniform float escala1 = 1.5;
uniform float relevo1 = 1.0;
uniform vec3 cor_a2 : source_color = vec3(0.4, 0.4, 0.39);
uniform vec3 cor_b2 : source_color = vec3(0.52, 0.52, 0.5);
uniform float escala2 = 2.0;
uniform float relevo2 = 0.6;
uniform vec3 cor_a3 : source_color = vec3(0.5, 0.48, 0.44);
uniform vec3 cor_b3 : source_color = vec3(0.6, 0.58, 0.53);
uniform float escala3 = 2.5;
uniform float relevo3 = 1.1;

varying vec3 w_pos;
varying vec3 w_nor;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p, int n) {
	float s = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 6; i++) {
		if (i < n) {
			s += a * vnoise(p);
			p = rot * p * 2.03 + vec2(11.7, 4.3);
			a *= 0.5;
		}
	}
	return s;
}

// x = distância à célula mais próxima, y = à segunda, z = identidade da célula
vec3 voronoi(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(hash(n + g), hash(n + g + vec2(37.1, 17.3)));
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash(n + g + vec2(5.2, 9.7));
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(sqrt(d1), sqrt(d2), id);
}

// uv 2D da face (triplanar sem mapa de UV) e os eixos do mundo que ela usa
vec2 uv_face(vec3 p, vec3 n, out vec3 T, out vec3 B) {
	vec3 a = abs(n);
	if (a.y >= a.x && a.y >= a.z) {
		T = vec3(1.0, 0.0, 0.0);
		B = vec3(0.0, 0.0, 1.0);
		return p.xz;
	}
	if (a.x >= a.z) {
		T = vec3(0.0, 0.0, 1.0);
		B = vec3(0.0, 1.0, 0.0);
		return p.zy;
	}
	T = vec3(1.0, 0.0, 0.0);
	B = vec3(0.0, 1.0, 0.0);
	return p.xy;
}

float altura_m(int modo, vec2 p) {
	if (modo == 0) {
		// grama: tufos finos sobre um relevo suave
		return 0.55 * fbm(p * 2.5, 4) + 0.45 * vnoise(p * 18.0);
	} else if (modo == 1) {
		// terra: torrões e pedrinhas
		vec3 v = voronoi(p * 6.0);
		float pedra = smoothstep(0.42, 0.1, v.x);
		return 0.6 * fbm(p * 3.0, 4) + 0.4 * pedra;
	} else if (modo == 3) {
		// piso rachado: fendas são as bordas entre células de Voronoi
		vec3 v = voronoi(p * 0.9);
		float fenda = 1.0 - smoothstep(0.0, 0.05, v.y - v.x);
		return 0.5 * fbm(p * 3.0, 4) - 0.9 * fenda;
	} else if (modo == 4) {
		// azulejo: juntas afundadas e vidrado levemente ondulado
		vec2 q = fract(p);
		float e = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y));
		float junta = 1.0 - smoothstep(0.0, 0.035, e);
		return -0.6 * junta + 0.04 * vnoise(p * 9.0);
	} else if (modo == 5) {
		// madeira: tábuas e veios
		float linha = fract(p.y * 4.0);
		float costura = smoothstep(0.0, 0.06, linha);
		return 0.3 * costura + 0.5 * fbm(vec2(p.x * 2.0, p.y * 30.0), 3);
	}
	// concreto (2) e terra subterrânea (6): poros e irregularidades
	if (modo == 6) {
		return 0.7 * fbm(p * 2.0, 4) + 0.3 * vnoise(p * 15.0);
	}
	return 0.7 * fbm(p * 2.0, 4) + 0.3 * vnoise(p * 22.0);
}

vec3 cor_m(int modo, vec2 p, float h, vec3 cor_a, vec3 cor_b) {
	if (modo == 0) {
		// grama com manchas de terra e variação de tom
		float mancha = smoothstep(0.55, 0.7, fbm(p * 0.6, 3));
		vec3 verde = mix(cor_a, cor_b, fbm(p * 1.2, 4));
		vec3 terra = vec3(0.24, 0.18, 0.11);
		return mix(verde, terra, mancha * 0.8) * (0.85 + 0.3 * h);
	} else if (modo == 1) {
		vec3 v = voronoi(p * 6.0);
		vec3 base = mix(cor_a, cor_b, fbm(p * 2.0, 4));
		return mix(base, base * 1.15, smoothstep(0.42, 0.1, v.x) * 0.5);
	} else if (modo == 3) {
		vec3 v = voronoi(p * 0.9);
		float fenda = 1.0 - smoothstep(0.0, 0.05, v.y - v.x);
		vec3 base = mix(cor_a, cor_b, fbm(p * 1.5, 5));
		base *= 0.9 + 0.2 * vnoise(p * 30.0);
		return mix(base, base * 0.25, fenda);
	} else if (modo == 4) {
		// azulejo: cada peça tem um tom próprio; a junta é clara
		vec2 q = fract(p);
		float e = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y));
		float junta = 1.0 - smoothstep(0.0, 0.035, e);
		float id = hash(floor(p));
		vec3 peca = cor_a * (0.93 + 0.1 * id) * (0.97 + 0.06 * vnoise(p * 4.0));
		return mix(peca, cor_b, junta);
	} else if (modo == 5) {
		float tabua = floor(p.y * 4.0);
		float tom = 0.9 + 0.2 * hash(vec2(tabua, 3.0));
		return mix(cor_a, cor_b, fbm(vec2(p.x * 2.0, p.y * 30.0), 3)) * tom;
	}
	// concreto (2) e terra subterrânea (6): manchas e poros escuros
	vec3 base = mix(cor_a, cor_b, fbm(p * 1.5, 5));
	return base * (0.85 + 0.3 * h);
}

float rugo_m(int modo, vec2 p) {
	if (modo == 4) {
		vec2 q = fract(p);
		float e = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y));
		float junta = 1.0 - smoothstep(0.0, 0.035, e);
		return mix(0.12, 0.9, junta);
	}
	if (modo == 0) {
		return 0.95;
	}
	return 0.85;
}

// soma a contribuição de uma textura (modo m) com peso w, no albedo, na rugosidade e na normal
void somar(int m, float w, vec3 T, vec3 B, vec2 uvf, float escala, vec3 a, vec3 b, float relevo,
		inout vec3 col, inout float rug, inout vec3 nor) {
	vec2 p = uvf / escala;
	float h = altura_m(m, p);
	float e = 0.02;
	float dhu = (altura_m(m, p + vec2(e, 0.0)) - h) / e;
	float dhv = (altura_m(m, p + vec2(0.0, e)) - h) / e;
	vec3 n0 = normalize(w_nor);
	vec3 n = normalize(n0 - (T * dhu + B * dhv) * (relevo * 0.08 / escala));
	col += w * cor_m(m, p, h, a, b);
	rug += w * rugo_m(m, p);
	nor += w * n;
}

void fragment() {
	vec3 n = normalize(w_nor);
	vec3 T;
	vec3 B;
	vec2 uvf = uv_face(w_pos, n, T, B);
	vec2 uvz = (w_pos.xz - origem) / tamanho;
	vec2 ruido = vec2(vnoise(w_pos.xz * 0.7), vnoise(w_pos.xz * 0.7 + vec2(19.3, 7.1))) - 0.5;
	vec4 w = texture(pesos, uvz + ruido * 1.6 / tamanho);
	w /= max(dot(w, vec4(1.0)), 1e-4);
	vec3 col = vec3(0.0);
	float rug = 0.0;
	vec3 nor = vec3(0.0);
	if (w.r > 0.001) { somar(0, w.r, T, B, uvf, escala0, cor_a0, cor_b0, relevo0, col, rug, nor); }
	if (w.g > 0.001) { somar(1, w.g, T, B, uvf, escala1, cor_a1, cor_b1, relevo1, col, rug, nor); }
	if (w.b > 0.001) { somar(2, w.b, T, B, uvf, escala2, cor_a2, cor_b2, relevo2, col, rug, nor); }
	if (w.a > 0.001) { somar(3, w.a, T, B, uvf, escala3, cor_a3, cor_b3, relevo3, col, rug, nor); }
	// pisada: a grama vira terra no pé; terra e concreto escurecem onde foram pisados
	float pe = texture(rastro, uvz).r;
	col = mix(col, cor_a1 * 0.85, pe * w.r * 0.9);
	col *= 1.0 - pe * (0.35 * w.g + 0.2 * (w.b + w.a));
	ALBEDO = col;
	ROUGHNESS = rug;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nor), 0.0)).xyz);
	SPECULAR = 0.5;
}
