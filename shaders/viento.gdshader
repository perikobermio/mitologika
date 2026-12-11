shader_type spatial;
// Estela de viento procedural de los ataques de Brute (el GLB no trae la malla
// `Estela` del pastor). Es una cinta ancha y suave, no una línea: el borde se
// difumina, la cola se apaga y el ruido/ondulación rompe el trazo rígido.
// UV.x = avance a lo largo del arco; UV.y = 0 radio interior, 1 borde exterior.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

// 0 = inicio del recorrido, 1 = final. Lo mueve cuerpo_3d.gd con el ataque.
uniform float progreso : hint_range(0.0, 1.0) = 0.0;
// Longitud de la cola visible, en fracción del recorrido.
uniform float cola : hint_range(0.05, 1.0) = 0.62;
// Apagado global (aparición y desaparición del golpe).
uniform float intensidad : hint_range(0.0, 1.0) = 0.0;
// Colores del centro de la cinta y de su borde difuminado. El alfa del centro
// es alto a propósito: con 0,22 la cinta desaparecía sobre el suelo oscuro.
uniform vec4 color_interior : source_color = vec4(0.74, 0.9, 1.0, 0.85);
uniform vec4 color_borde : source_color = vec4(0.94, 0.99, 1.0, 0.0);
// Cuánta ondulación/ruido se aplica a la silueta y al alpha.
uniform float ruido : hint_range(0.0, 1.0) = 0.38;
uniform float frecuencia_ruido : hint_range(1.0, 24.0) = 9.0;
// Anchura del degradado radial del borde.
uniform float suavizado_borde : hint_range(0.05, 0.9) = 0.55;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float valor_ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float head = progreso;
	// Cola: 1 en la punta, 0 al final de la cola. La caída es suave y deja un
	// resto visible en toda la cola: con una potencia alta solo quedaba un punto.
	float d = clamp((head - u) / max(cola, 0.001), 0.0, 1.0);
	float revelado = 0.28 + 0.72 * pow(1.0 - d, 0.6);
	revelado *= 1.0 - smoothstep(head, head + 0.015, u);

	// Ondulación y ruido suaves; no desplazan la silueta, solo el brillo y el
	// alpha, para que se lea como aire y no como una cinta rígida.
	float onda = 0.5 + 0.5 * sin((u * frecuencia_ruido + v * 3.5) * 2.2 + TIME * 1.7);
	float n = valor_ruido(vec2(u * frecuencia_ruido, v * 4.0 + TIME * 0.9));
	float variacion = mix(1.0, onda * 0.6 + n * 0.4, 0.25);

	// Borde difuminado: el centro de la cinta es más opaco y se apaga hacia
	// los radios. `suavizado_borde` controla la anchura del degradado.
	float centro = 1.0 - smoothstep(0.0, suavizado_borde, abs(v * 2.0 - 1.0));
	float alpha_radial = smoothstep(0.05, 0.22, v) * (1.0 - smoothstep(0.85, 0.98, v));
	float alpha = color_interior.a * alpha_radial;

	vec3 col = mix(color_borde.rgb, color_interior.rgb, centro);
	// Filo exterior: una banda algo más blanca y ancha que un trazo, para que
	// el corte se lea como el paso de la hoja y no como una mancha.
	float filo = smoothstep(0.7, 0.9, v) * (1.0 - smoothstep(0.96, 1.0, v));
	col = mix(col, vec3(1.0), filo * 0.85);
	ALBEDO = col;
	ALPHA = alpha * revelado * intensidad * variacion;
}
