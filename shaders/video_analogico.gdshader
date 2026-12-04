shader_type canvas_item;
// Vídeo analógico de FPV (5.8 GHz) por cima da imagem 3D, numa passada só: desfoque leve, lente grande-angular
// (barril), vinheta, cor "crua" com contraste, linhas de varredura, chuvisco, tremor de sincronismo, piscadas e tom
// ciano-quente. Os números vêm de ComboioVideoFpv.parametros(); aqui só se aplicam.

uniform sampler2D tela : hint_screen_texture, filter_linear;
uniform float desfoque : hint_range(0.0, 3.0) = 0.6;   // raio do desfoque em pixels: a imagem é suave, não afiada
uniform float barril : hint_range(0.0, 0.4) = 0.14;    // curvatura da lente grande-angular
uniform float vinheta : hint_range(0.0, 1.0) = 0.35;   // escurecimento dos cantos
uniform float contraste : hint_range(0.5, 2.0) = 1.25;
uniform float saturacao : hint_range(0.0, 1.0) = 0.9;  // cor: cai com sinal fraco e com interferência
uniform float pb : hint_range(0.0, 1.0) = 0.0;         // preto e branco: sinal fraco ou pouca luz
uniform float ruido : hint_range(0.0, 1.0) = 0.04;     // chuvisco sobre a imagem
uniform float scan : hint_range(0.0, 1.0) = 0.12;      // força das linhas de varredura
uniform float falha_p : hint_range(0.0, 1.0) = 0.0;    // chance, em cada janela, de o quadro cair em chuvisco
uniform float tremor : hint_range(0.0, 1.0) = 0.0;     // deslocamento horizontal das faixas (sincronismo ruim)
uniform float tom : hint_range(0.0, 1.0) = 0.5;        // tom ciano-quente das telas de FPV
uniform float tempo = 0.0;

float dispersao(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float cinza(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	// a curvatura e a vinheta medem-se com a proporção da tela, não em pixels
	float proporcao = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 c = (SCREEN_UV - 0.5) * vec2(proporcao, 1.0);
	float r2 = dot(c, c);
	float r2_canto = 0.25 * (proporcao * proporcao + 1.0);
	// barril: normalizado para os cantos ficarem onde estão; o meio fica um pouco menor e as bordas se curvam
	float escala = (1.0 + barril * r2) / (1.0 + barril * r2_canto);
	vec2 uv = 0.5 + c * escala / vec2(proporcao, 1.0);
	// tremor: cada faixa de linhas desloca-se um pouco, e a faixa muda a cada 1/30 s
	float faixa = floor(SCREEN_UV.y * 180.0);
	float janela = floor(tempo * 30.0);
	uv.x += (dispersao(vec2(faixa, janela)) - 0.5) * 0.03 * tremor;
	// desfoque leve: cinco amostras em cruz (custo baixo)
	vec2 passo = SCREEN_PIXEL_SIZE * desfoque;
	vec3 cor = texture(tela, uv).rgb * 0.4;
	cor += texture(tela, uv + vec2(passo.x, 0.0)).rgb * 0.15;
	cor += texture(tela, uv - vec2(passo.x, 0.0)).rgb * 0.15;
	cor += texture(tela, uv + vec2(0.0, passo.y)).rgb * 0.15;
	cor += texture(tela, uv - vec2(0.0, passo.y)).rgb * 0.15;
	// cor crua: saturação baixa, contraste puxado, tom ciano-quente; P&B com sinal fraco ou pouca luz
	cor = mix(vec3(cinza(cor)), cor, saturacao);
	cor = (cor - 0.5) * contraste + 0.5;
	cor = mix(cor, cor * vec3(0.85, 1.0, 1.05), tom);
	cor = mix(cor, vec3(cinza(cor)), pb);
	// vinheta
	cor *= 1.0 - vinheta * smoothstep(0.25, 0.9, r2 / r2_canto);
	// linhas de varredura: as linhas escuras perdem a força "scan"
	float linha = 0.5 + 0.5 * sin(SCREEN_UV.y * 900.0);
	cor *= 1.0 - scan * (1.0 - linha);
	// chuvisco: grão novo a cada quadro de vídeo
	float grao = dispersao(SCREEN_UV * vec2(1280.0, 720.0) + fract(tempo * 30.0) * 97.0);
	cor = mix(cor, vec3(grao), ruido * 0.9);
	// piscada: a janela de 1/8 s cai em chuvisco com a chance falha_p
	float piscada = dispersao(vec2(floor(tempo * 8.0), 3.7));
	if (piscada < falha_p) {
		cor = vec3(grao * 0.85);
	}
	COLOR = vec4(clamp(cor, 0.0, 1.0), 1.0);
}
