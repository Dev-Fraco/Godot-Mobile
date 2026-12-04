shader_type canvas_item;
// Vídeo analógico de FPV (5.8 GHz) por cima da imagem 3D: chuvisco com o sinal fraco, quadros perdidos (piscadas),
// tremor de sincronismo nas linhas e linhas de varredura. Com sinal bom, quase não aparece nada.

uniform sampler2D tela : hint_screen_texture, filter_linear;
uniform float ruido : hint_range(0.0, 1.0) = 0.0;       // chuvisco sobre a imagem (0 = nenhum, 1 = só chuvisco)
uniform float falha_p : hint_range(0.0, 1.0) = 0.0;     // chance, em cada janela de tempo, de o quadro cair em chuvisco
uniform float tremor : hint_range(0.0, 1.0) = 0.0;      // deslocamento horizontal das linhas (sincronismo ruim)
uniform float tempo = 0.0;

float dispersao(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// tremor: cada faixa de linhas desloca-se um pouco, e a faixa muda a cada 1/30 s
	float faixa = floor(uv.y * 180.0);
	float janela = floor(tempo * 30.0);
	uv.x += (dispersao(vec2(faixa, janela)) - 0.5) * 0.03 * tremor;
	vec3 cor = texture(tela, uv).rgb;
	// linhas de varredura
	cor *= 0.88 + 0.12 * sin(uv.y * 900.0);
	// chuvisco: grão novo a cada quadro de vídeo
	float grao = dispersao(SCREEN_UV * vec2(1280.0, 720.0) + fract(tempo * 30.0) * 97.0);
	cor = mix(cor, vec3(grao), ruido * 0.9);
	// piscada: a janela de 1/8 s cai em chuvisco com a chance falha_p
	float piscada = dispersao(vec2(floor(tempo * 8.0), 3.7));
	if (piscada < falha_p) {
		cor = vec3(grao * 0.85);
	}
	// tom levemente ciano-quente, como as telas de FPV
	cor = mix(cor, cor * vec3(0.85, 1.0, 1.05), 0.5);
	COLOR = vec4(cor, 1.0);
}
