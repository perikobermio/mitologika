shader_type canvas_item;
render_mode blend_add, unshaded;
// Aura del artzai al lanzar el rayo: resplandor que sigue su silueta
// (alfa difuminado alrededor del sprite) y un velo de luz sobre el cuerpo.

uniform vec4 color_aura : source_color = vec4(0.35, 0.65, 1.0, 1.0);
uniform float intensidad = 0.0;
uniform float radio = 9.0;   // en píxeles de la textura

void fragment() {
	float a0 = texture(TEXTURE, UV).a;
	float halo = 0.0;
	for (float k = 0.0; k < 12.0; k += 1.0) {
		float ang = k * 0.5236 + TIME * 2.0;
		vec2 dir = vec2(cos(ang), sin(ang)) * TEXTURE_PIXEL_SIZE;
		halo += texture(TEXTURE, UV + dir * radio).a;
		halo += texture(TEXTURE, UV + dir * radio * 2.0).a * 0.6;
	}
	halo = clamp(halo / 12.0, 0.0, 1.0);
	float pulso = 0.8 + 0.2 * sin(TIME * 31.0) * sin(TIME * 17.0);
	float a = (halo * (1.0 - a0) * 0.9 + a0 * 0.3) * intensidad * pulso;
	COLOR = vec4(color_aura.rgb * a, a);
}
