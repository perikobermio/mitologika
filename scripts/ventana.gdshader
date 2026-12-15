shader_type canvas_item;
// Ventana alrededor del artzai: lo que lo tapa se vuelve transparente sólo
// cerca de él, así no se descubre todo lo que hay detrás de la casa entera.

uniform vec2 centro;                 // centro del artzai, en coordenadas del mundo
uniform vec2 radio = vec2(56.0, 72.0);
uniform float fuerza = 0.0;          // 0: opaco; 1: ventana del todo abierta
uniform float alfa_min = 0.25;

varying vec2 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float d = length((mundo - centro) / radio);
	float k = 1.0 - smoothstep(0.65, 1.0, d);
	COLOR.a *= mix(1.0, alfa_min, k * fuerza);
}
