shader_type spatial;
// Suelo de pruebas: damero oscuro con una rejilla sutil para leer distancias.

uniform vec3 color_a = vec3(0.10, 0.11, 0.13);
uniform vec3 color_b = vec3(0.14, 0.15, 0.17);
uniform vec3 color_linea = vec3(0.32, 0.34, 0.38);
uniform float celdas = 40.0;

void fragment() {
	vec2 p = UV * celdas;
	vec2 f = fract(p);
	float linea = step(0.94, f.x) + step(0.94, f.y);
	float tablero = mod(floor(p.x) + floor(p.y), 2.0);
	vec3 base = mix(color_a, color_b, tablero);
	ALBEDO = mix(base, color_linea, clamp(linea, 0.0, 1.0) * 0.5);
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
