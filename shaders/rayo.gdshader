shader_type canvas_item;
render_mode blend_add, unshaded;
// Rayo mágico: varios hilos de energía que serpentean a lo largo del
// rectángulo (UV.x = a lo largo, UV.y = a lo ancho), con núcleo blanco y halo.

uniform vec4 color_halo : source_color = vec4(0.35, 0.65, 1.0, 1.0);
uniform vec4 color_nucleo : source_color = vec4(0.9, 0.97, 1.0, 1.0);
uniform float alcance = 1.0;     // 0..1: hasta dónde ha llegado el rayo
uniform float intensidad = 1.0;  // fuerza general
uniform float retirada = 0.0;    // frente de apagado: lo que queda por debajo ya se ha ido
uniform float semilla = 0.0;
uniform float hilos = 3.0;
uniform float ramas = 0.0;       // ramificaciones fractales del hilo principal
uniform float aspecto = 7.0;     // largo / ancho del haz (para el ángulo de las ramas)
uniform float margen = 1.0;      // el rectángulo es "margen" veces más ancho que el haz
uniform float desvio = 0.0;      // desplazamiento lateral del haz (en anchos)
uniform float objetivo = 1.0;    // punto (0..1) en el que el haz alcanza el desvío
uniform float curva_inicio = 0.0; // punto (0..1) en el que empieza a girar
uniform float fin_rayo = 1.0;    // punto (0..1) en el que impacta y termina el haz

float hash(float n) { return fract(sin(n) * 43758.5453); }

float ruido(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f) * 2.0 - 1.0;
}

// ruido fractal de 4 octavas: quiebros grandes y chisporroteo fino
float zigzag(float x) {
	return ruido(x) * 0.55 + ruido(x * 2.7 + 13.0) * 0.26 + ruido(x * 7.1 + 41.0) * 0.12
		+ ruido(x * 17.3 + 77.0) * 0.07;
}

// más estrecho junto a la mano, abierto en el centro
float anchura(float x) {
	return smoothstep(0.0, 0.18, x) * (0.75 + 0.25 * sin(x * 3.1416));
}

float camino(float i, float x, float s, float t) {
	return zigzag(x * 9.0 + s + t * (0.4 + i * 0.15)) * 0.32 * anchura(x);
}

// una rama: sale de (x0, y0) con pendiente "pend" (en píxeles) y largo lb;
// devuelve (núcleo, luz)
vec2 rama(float x, float y, float x0, float y0, float lb, float pend, float sb, float grueso) {
	if (x < x0 || x > x0 + lb) return vec2(0.0);
	float u = (x - x0) / lb;
	float yb = y0 + pend * (x - x0) * aspecto + zigzag(x * 45.0 + sb) * 0.05 * u;
	float d = abs(y - yb);
	float g = grueso * (1.0 - u * 0.8);
	float vida = 1.0 - u;
	return vec2(smoothstep(g, 0.0, d) * vida, exp(-d * 30.0) * 0.45 * vida);
}

void fragment() {
	float x = UV.x;
	float y = (UV.y - 0.5) * margen;
	// el haz va recto y sólo gira en su tramo final hacia el enemigo imantado;
	// la curva es quintica (derivadas primera y segunda nulas en los extremos)
	// para que el giro tenga un radio grande y no se note ningún quiebro
	float u = clamp((x - curva_inicio) / max(objetivo - curva_inicio, 0.001), 0.0, 1.0);
	float curva = u * u * u * (u * (u * 6.0 - 15.0) + 10.0);
	y -= desvio * curva;
	float ancho = anchura(x);
	float t = TIME * 9.0;
	float tick = floor(TIME * 24.0);   // los quiebros cambian a saltos, como un relámpago
	float luz = 0.0;
	float nucleo = 0.0;
	for (float i = 0.0; i < 4.0; i += 1.0) {
		if (i >= hilos) break;
		float s = semilla + i * 17.3 + tick * 0.37;
		// cada hilo se apaga a su distancia: sólo el principal llega al final
		float fin = i == 0.0 ? 1.0 : 0.55 + 0.35 * hash(semilla + i * 5.1);
		float vida = smoothstep(fin, fin * 0.55, x);
		float c = camino(i, x, s, t);
		float d = abs(y - c);
		// cada vez más fino hacia la punta
		float grosor = mix(0.012, 0.03, hash(s + 2.0)) * mix(1.0, 0.2, x);
		nucleo += smoothstep(grosor, 0.0, d) * (i == 0.0 ? 1.0 : 0.6) * vida;
		luz += exp(-d * mix(22.0, 45.0, x)) * 0.55 * vida;
	}
	// ramas fractales: salen del hilo principal, se abren hacia fuera y vuelven
	// a partirse; cada una parpadea a su ritmo
	float s0 = semilla + tick * 0.37;
	for (float k = 0.0; k < 8.0; k += 1.0) {
		if (k >= ramas) break;
		float sb = semilla + k * 7.7 + floor(TIME * 14.0 + hash(semilla + k) * 5.0) * 0.53;
		float x0 = 0.1 + 0.72 * hash(sb);
		float lb = 0.07 + 0.13 * hash(sb + 1.0);
		float lado = hash(sb + 2.0) < 0.5 ? -1.0 : 1.0;
		float pend = (0.35 + 0.9 * hash(sb + 3.0)) * lado;
		float y0 = camino(0.0, x0, s0, t);
		vec2 r = rama(x, y, x0, y0, lb, pend, sb, 0.026);
		// sub-rama
		float x1 = x0 + lb * (0.3 + 0.4 * hash(sb + 4.0));
		float y1 = y0 + pend * (x1 - x0) * aspecto + zigzag(x1 * 45.0 + sb) * 0.05 * (x1 - x0) / lb;
		float pend2 = pend + lado * (0.4 + 0.8 * hash(sb + 5.0)) * (hash(sb + 6.0) < 0.3 ? -2.0 : 1.0);
		r += rama(x, y, x1, y1, lb * 0.55, pend2, sb + 9.0, 0.019) * 0.8;
		float vida0 = smoothstep(1.0, 0.55, x0);
		nucleo += r.x * 0.8 * vida0;
		luz += r.y * vida0;
	}
	// halo general alrededor del haz
	luz += exp(-abs(y) * 9.0) * 0.25 * ancho * (1.0 - x * 0.85);
	// cabeza del rayo: se corta en el alcance con un borde que chisporrotea
	float corte = alcance + ruido(y * 30.0 + t * 3.0) * 0.03;
	float frente = smoothstep(corte, corte - 0.06, x);
	// si el rayo está imantado, termina justo en el impacto
	float golpe = 0.0;
	if (fin_rayo < 0.999) {
		frente *= smoothstep(fin_rayo + 0.02, fin_rayo - 0.02, x);
		golpe = exp(-length(vec2((x - fin_rayo) * 6.0, y * 2.0)) * 6.0);
	}
	// fogonazo en la punta mientras avanza
	float punta = exp(-length(vec2((x - alcance) * 6.0, y * 2.0)) * 6.0) * (1.0 - alcance * 0.8);
	vec3 col = color_halo.rgb * luz + color_nucleo.rgb * clamp(nucleo, 0.0, 1.0) + color_nucleo.rgb * (punta + golpe * 1.2);
	// el conjunto pierde fuerza hacia el final
	float caida = mix(1.0, 0.35, smoothstep(0.4, 1.0, x));
	col *= caida;
	float a = clamp(luz + nucleo + punta + golpe, 0.0, 1.0) * frente * intensidad * caida;
	// al soltarlo se apaga desde la mano: la punta es lo último en irse
	a *= smoothstep(retirada - 0.35, retirada, x);
	// bordes del rectángulo suaves para que no se note la caja
	a *= smoothstep(0.5, 0.38, abs(UV.y - 0.5));
	COLOR = vec4(col * a, a);
}
