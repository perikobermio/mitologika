shader_type spatial;
// Estela del baston: revela la cinta a medida que avanza la punta del baston
// y va apagando la cola desde el inicio. UV.x = posicion a lo largo del golpe.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// 0 = inicio del recorrido, 1 = final. Lo mueve cuerpo_3d.gd con el ataque.
uniform float progreso : hint_range(0.0, 1.0) = 0.0;
// Longitud de la cola visible, en fraccion del recorrido.
uniform float cola : hint_range(0.05, 1.0) = 0.72;
// Apagado global (aparicion y desaparicion del golpe).
uniform float intensidad : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float u = UV.x;
	float head = progreso;
	float d = clamp((head - u) / max(cola, 0.001), 0.0, 1.0);
	// 1 en la punta, 0 en el final de la cola: se desvanece desde el inicio.
	float revelado = pow(1.0 - d, 1.3);
	revelado *= 1.0 - smoothstep(head, head + 0.01, u);

	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * revelado * intensidad;
}
