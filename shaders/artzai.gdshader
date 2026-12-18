shader_type canvas_item;
// Apaga los colores del artzai para que case con una escena nocturna.

uniform float desaturar : hint_range(0.0, 1.0) = 0.45;
uniform vec3 tinte : source_color = vec3(0.78, 0.76, 0.80);
// La estela se pinta en magenta dentro del SubViewport y aquí se enciende en
// blanco después del tinte nocturno, para que no la apague la escena.
uniform float brillo_estela : hint_range(0.0, 8.0) = 3.0;

void fragment() {
	float estela = clamp(min(COLOR.r, COLOR.b) - COLOR.g, 0.0, 1.0);
	float gris = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(gris), desaturar) * tinte;
	COLOR.rgb += vec3(brillo_estela) * estela;
	COLOR.a = max(COLOR.a, estela * 0.9);
}
