shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Superfícies do mapa estilo Dust 2, todas procedurais (sem texturas baixadas).
// modo: 0 grama, 1 terra, 2 concreto, 3 piso rachado, 4 azulejo, 5 madeira, 6 terra subterrânea, 7 tijolo, 8 preto.
// O relevo vem de uma altura calculada aqui, por diferenças finitas: a normal muda sem mapa de normais.

uniform int modo : hint_range(0, 8) = 2;
uniform vec3 cor_a : source_color = vec3(0.5, 0.5, 0.5);
uniform vec3 cor_b : source_color = vec3(0.6, 0.6, 0.6);
uniform float escala : hint_range(0.05, 6.0) = 2.0;   // metros por ciclo da textura
uniform float relevo : hint_range(0.0, 3.0) = 1.0;    // força do relevo (normal)
uniform float rugosidade : hint_range(0.0, 1.0) = 0.85;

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

// tijolo: fiadas de 0,25 m e tijolos de 0,5 m; a fiada ímpar desloca meio tijolo.
// Devolve (distância à junta em metros, id do tijolo, 1 na junta).
vec3 tijolo(vec2 p) {
	float fiada = floor(p.y / 0.25);
	vec2 q = vec2(p.x + 0.25 * mod(fiada, 2.0), p.y);
	vec2 cel = floor(q / vec2(0.5, 0.25));
	vec2 m = q - cel * vec2(0.5, 0.25);
	float e = min(min(m.x, 0.5 - m.x), min(m.y, 0.25 - m.y));
	float junta = 1.0 - smoothstep(0.0, 0.02, e);
	return vec3(e, hash(cel), junta);
}

float altura(vec2 p) {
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
	if (modo == 7) {
		// tijolo: peças levemente altas e juntas afundadas
		vec3 t = tijolo(p);
		return 0.5 * (1.0 - t.z) + 0.06 * t.y + 0.03 * vnoise(p * 8.0) - 0.4 * t.z;
	}
	if (modo == 8) {
		// preto: rachaduras finas e grão de concreto escuro
		vec3 v = voronoi(p * 0.6);
		float fenda = 1.0 - smoothstep(0.0, 0.04, v.y - v.x);
		return 0.5 * fbm(p * 2.5, 4) - 0.6 * fenda + 0.1 * vnoise(p * 14.0);
	}
	// concreto (2) e terra subterrânea (6): poros e irregularidades
	if (modo == 6) {
		return 0.7 * fbm(p * 2.0, 4) + 0.3 * vnoise(p * 15.0);
	}
	return 0.7 * fbm(p * 2.0, 4) + 0.3 * vnoise(p * 22.0);
}

vec3 cor(vec2 p, float h) {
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
	if (modo == 7) {
		// tijolo: cada peça tem um tom próprio; a junta é cinza-clara
		vec3 t = tijolo(p);
		vec3 peca = mix(cor_a, cor_b, t.y) * (0.9 + 0.12 * vnoise(p * 10.0));
		return mix(peca, vec3(0.6, 0.58, 0.54), t.z);
	}
	if (modo == 8) {
		// preto com textura: manchas, rachaduras que clareiam e grão
		vec3 v = voronoi(p * 0.6);
		float fenda = 1.0 - smoothstep(0.0, 0.04, v.y - v.x);
		vec3 base = mix(cor_a, cor_b, fbm(p * 2.0, 4));
		float grao = step(0.96, hash(floor(p * 60.0))) * 0.04;
		return mix(base, base * 0.35, fenda) + vec3(grao);
	}
	// concreto (2) e terra subterrânea (6): manchas e poros escuros
	vec3 base = mix(cor_a, cor_b, fbm(p * 1.5, 5));
	return base * (0.85 + 0.3 * h);
}

float rugo(vec2 p) {
	if (modo == 4) {
		vec2 q = fract(p);
		float e = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y));
		float junta = 1.0 - smoothstep(0.0, 0.035, e);
		return mix(0.12, 0.9, junta);
	}
	if (modo == 0) {
		return 0.95;
	}
	if (modo == 7) {
		return mix(0.8, 0.95, tijolo(p).z);
	}
	return rugosidade;
}

void fragment() {
	vec3 T;
	vec3 B;
	vec3 n = normalize(w_nor);
	vec2 p = uv_face(w_pos, n, T, B) / escala;
	float h = altura(p);
	float e = 0.02;
	float dhu = (altura(p + vec2(e, 0.0)) - h) / e;
	float dhv = (altura(p + vec2(0.0, e)) - h) / e;
	vec3 nb = normalize(n - (T * dhu + B * dhv) * (relevo * 0.08 / escala));
	NORMAL = normalize((VIEW_MATRIX * vec4(nb, 0.0)).xyz);
	ALBEDO = cor(p, h);
	ROUGHNESS = rugo(p);
	SPECULAR = 0.5;
}
