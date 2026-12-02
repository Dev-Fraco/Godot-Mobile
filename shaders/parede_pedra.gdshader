shader_type spatial;
// Parede de pedra medieval: PBR (albedo + normal map + metálico/rugosidade), musgo nas partes baixas,
// rachaduras que aparecem com o dano e desgaste/sujeira proporcionais à vida restante.
// Um único material é compartilhado por todas as paredes; o dano de cada uma é parâmetro de instância.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D pedra_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D pedra_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rachaduras : filter_linear_mipmap, repeat_enable;
uniform float escala_uv = 0.6;
uniform float intensidade_pedra : hint_range(0.0, 1.0) = 0.85;
uniform float pedra_metalico : hint_range(0.0, 1.0) = 0.0;
uniform float pedra_rugosidade : hint_range(0.0, 1.0) = 0.9;
uniform bool normal_on = true;
uniform float normal_forca : hint_range(0.0, 2.0) = 1.0;
uniform bool musgo_on = true;
uniform vec3 musgo_cor : source_color = vec3(0.36, 0.46, 0.18);
uniform float musgo_intensidade : hint_range(0.0, 1.0) = 0.6;
uniform bool rachadura_on = true;
uniform float rachadura_intensidade : hint_range(0.0, 1.0) = 0.7;
uniform bool dano_on = true;
uniform float dano_intensidade : hint_range(0.0, 1.0) = 0.7;
instance uniform float dano : hint_range(0.0, 1.0) = 0.0;

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// projeção pela face dominante (uma amostra por pixel; as faces da parede são retas)
	vec3 a = abs(w_nrm);
	vec2 uv;
	vec3 tu;
	vec3 tv;
	if (a.y > a.x && a.y > a.z) {
		uv = w_pos.xz; tu = vec3(1.0, 0.0, 0.0); tv = vec3(0.0, 0.0, 1.0);
	} else if (a.x > a.z) {
		uv = vec2(w_pos.z, w_pos.y); tu = vec3(0.0, 0.0, 1.0); tv = vec3(0.0, 1.0, 0.0);
	} else {
		uv = w_pos.xy; tu = vec3(1.0, 0.0, 0.0); tv = vec3(0.0, 1.0, 0.0);
	}
	uv *= escala_uv;

	vec3 tex = texture(pedra_albedo, uv).rgb;
	float lum = (tex.r + tex.g + tex.b) / 3.0;
	vec3 cor = mix(vec3(lum), tex, intensidade_pedra);

	vec3 n = normalize(w_nrm);
	if (normal_on) {
		vec3 tn = texture(pedra_normal, uv).xyz * 2.0 - 1.0;
		tn.xy *= normal_forca;
		n = normalize(tu * tn.x + tv * tn.y + normalize(w_nrm) * tn.z);
	}

	// musgo: mais embaixo, em manchas irregulares (não cobre a parede inteira)
	float ruido = texture(pedra_albedo, uv * 0.37).g;
	if (musgo_on) {
		float altura = clamp(1.0 - w_pos.y / 2.4, 0.0, 1.0);
		float mancha = smoothstep(0.55, 0.8, altura * 0.85 + ruido * 0.5 - 0.1) * musgo_intensidade;
		cor = mix(cor, musgo_cor * (0.7 + 0.6 * ruido), mancha);
	}

	// rachaduras: cada trinca aparece quando o dano passa do limiar dela (propagação progressiva)
	vec4 rach = texture(rachaduras, uv * 0.5);
	if (rachadura_on) {
		// trincas mais grossas com o dano; as que acabam de aparecer brilham e pulsam (animadas)
		float corte = mix(0.5, 0.2, dano);
		float linha = smoothstep(corte, corte + 0.3, rach.g) * step(rach.r, dano) * rachadura_intensidade;
		float recente = step(dano - 0.12, rach.r) * step(rach.r, dano);
		float pulso = 0.6 + 0.4 * sin(TIME * 5.0 + rach.r * 30.0);
		cor *= 1.0 - linha * 0.9;
		cor += vec3(0.55, 0.12, 0.04) * linha * recente * pulso * rachadura_intensidade;
	}

	// desgaste: escurecimento, sujeira e lascas proporcionais à vida perdida
	if (dano_on) {
		float sujo = dano * dano_intensidade * (0.35 + 0.65 * ruido);
		cor = mix(cor, vec3(0.16, 0.14, 0.12), sujo * 0.7);
		cor *= 1.0 - dano * dano_intensidade * 0.5;
		float lasca = step(0.92, ruido) * dano * dano_intensidade;
		cor *= 1.0 - lasca * 0.5;
	}

	ALBEDO = cor;
	ROUGHNESS = pedra_rugosidade;
	METALLIC = pedra_metalico;
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
}
