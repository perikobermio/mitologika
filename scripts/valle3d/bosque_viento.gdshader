shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.48, 0.56, 0.46, 1.0);
uniform float texture_scale = 0.58;
uniform float normal_strength = 0.12;
uniform float wind_strength = 0.09;

varying vec3 world_position;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height_weight = smoothstep(0.25, 8.5, VERTEX.y);
	float phase = TIME * 0.82 + world.x * 0.19 + world.z * 0.15;
	float gust = sin(phase) + 0.35 * sin(phase * 0.63 + world.z * 0.22);
	VERTEX.x += gust * wind_strength * height_weight;
	VERTEX.z += cos(phase * 0.75 + world.x * 0.08) * wind_strength * 0.28 * height_weight;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 weights = pow(abs(normalize(NORMAL)), vec3(3.0));
	weights /= max(dot(weights, vec3(1.0)), 0.0001);
	vec3 p = world_position * texture_scale;
	vec3 x_albedo = texture(albedo_texture, p.yz).rgb;
	vec3 y_albedo = texture(albedo_texture, p.xz).rgb;
	vec3 z_albedo = texture(albedo_texture, p.xy).rgb;
	ALBEDO = (x_albedo * weights.x + y_albedo * weights.y + z_albedo * weights.z) * tint.rgb;

	vec3 x_normal = texture(normal_texture, p.yz).xyz * 2.0 - 1.0;
	vec3 y_normal = texture(normal_texture, p.xz).xyz * 2.0 - 1.0;
	vec3 z_normal = texture(normal_texture, p.xy).xyz * 2.0 - 1.0;
	NORMAL_MAP = normalize(x_normal * weights.x + y_normal * weights.y + z_normal * weights.z);
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = 0.96;
}
