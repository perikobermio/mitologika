shader_type canvas_item;
render_mode blend_add, unshaded;
// Onda de aire del tercer golpe: un anillo que se abre desde el epicentro
// (UV = 0.5) hasta el borde y se desvanece al llegar a su límite.
//
// `limites` es un perfil radial (256x1) con la distancia máxima a la que puede
// llegar la onda en cada ángulo. Lo calcula scripts/efectos/onda_expansiva.gd con raycasts
// contra los Muros: donde hay una casa u objeto, el anillo se corta.

uniform vec4 color : source_color = vec4(0.68, 0.9, 1.0, 1.0);
// 0 = epicentro, 1 = límite del radio.
uniform float progreso : hint_range(0.0, 1.0) = 0.0;
// Grosor del frente como fracción del radio.
uniform float grosor : hint_range(0.01, 0.5) = 0.24;
uniform float semilla = 0.0;
uniform sampler2D limites : filter_linear, repeat_enable;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	// El frente se afina a medida que el anillo se abre.
	float ancho = grosor * (1.0 - 0.55 * progreso);
	// Ondulación de aire: el frente no es un círculo perfecto.
	float ondulacion = (ruido(p * 7.0 + vec2(semilla * 1.7, semilla) + vec2(TIME * 2.3, TIME * 1.9)) - 0.5)
		* 0.08 * progreso;
	float frente = d + ondulacion;
	float anillo = 1.0 - smoothstep(0.0, ancho, abs(frente - progreso));
	// Vetas: rompen el borde y dan sensación de aire desplazado.
	float n = ruido(p * 4.0 + vec2(semilla, semilla * 0.7) + vec2(TIME * 1.6, -TIME * 1.1));
	anillo *= 0.55 + 0.45 * n;
	// Cola interior: una segunda onda más tenue que da cuerpo al golpe.
	float cola = 1.0 - smoothstep(0.0, ancho * 1.6, abs(d - max(progreso - 0.10, 0.0)));
	cola *= 0.34 * (1.0 - progreso);
	// Halo residual: un anillo ancho que se queda detrás del frente, como el
	// aire desplazado, y se apaga con la propia onda.
	float radio_halo = max(progreso - 0.18, 0.0);
	float halo = 1.0 - smoothstep(0.0, ancho * 3.0, abs(d - radio_halo));
	halo *= 0.24 * (1.0 - progreso);
	// Resplandor suave alrededor del frente.
	float resplandor = exp(-abs(d - progreso) * 7.0) * 0.20 * (1.0 - progreso);
	// Leve niebla dentro del frente, que se apaga con la onda. Más densa para
	// que el halo tenga cuerpo y no sea solo un borde.
	float dentro = clamp(1.0 - d / max(progreso, 0.001), 0.0, 1.0);
	float niebla = pow(dentro, 1.15) * 0.30 * (1.0 - progreso);
	niebla *= 0.80 + 0.20 * n;
	// Fogonazo en el epicentro al arrancar.
	float flash = (1.0 - smoothstep(0.0, 0.17, d)) * (1.0 - smoothstep(0.0, 0.22, progreso));
	// Recorte contra casas y objetos: el frente se detiene en su huella.
	float ang = atan(p.y, p.x);
	float u = (ang + PI) / 6.28318530718;
	float limite = texture(limites, vec2(u, 0.5)).r;
	float visible = 1.0 - smoothstep(limite - 0.015, limite + 0.015, d);
	// Se desvanece durante toda la expansión: al llegar al límite ya no queda.
	float vida = pow(1.0 - progreso, 0.5);
	float borde = 1.0 - smoothstep(0.94, 1.0, d);
	float a = (anillo * 1.15 + cola + halo + resplandor + niebla) * visible + flash * 0.9;
	a *= vida * borde;
	a *= smoothstep(0.0, 0.04, progreso);   // no nace como un punto
	COLOR = vec4(color.rgb * a, a);
}
