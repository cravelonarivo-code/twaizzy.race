shader_type spatial;

// Route : UV.x de 0 à 1 sur la chaussée (<0 et >1 = accotements), UV.y = distance / 8 m.
// COLOR.r = verglas (0..1).

uniform vec3 base_color : source_color = vec3(0.55, 0.43, 0.30);
uniform vec3 alt_color : source_color = vec3(0.45, 0.35, 0.25);
uniform vec3 rut_color : source_color = vec3(0.35, 0.27, 0.20);
uniform vec3 shoulder_color : source_color = vec3(0.35, 0.40, 0.22);
uniform vec3 ice_color : source_color = vec3(0.78, 0.88, 0.97);
uniform float rut_strength = 0.5;
uniform float lines = 0.0;
uniform float wetness = 0.0;
uniform float roughness_base = 0.9;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying float v_ice;

void vertex() {
	v_ice = COLOR.r;
}

void fragment() {
	vec2 uv = UV;
	float n1 = texture(noise_tex, vec2(uv.x * 0.6, uv.y * 0.35)).r;
	float n2 = texture(noise_tex, vec2(uv.x * 3.0, uv.y * 2.2)).r;
	float n3 = texture(noise_tex, uv * vec2(9.0, 7.0)).r;
	vec3 col = mix(base_color, alt_color, clamp(n1 * 0.9 + n2 * 0.5 - 0.35, 0.0, 1.0));
	col *= 0.86 + n3 * 0.28;
	float rut = exp(-pow((uv.x - 0.30) / 0.075, 2.0)) + exp(-pow((uv.x - 0.70) / 0.075, 2.0));
	col = mix(col, rut_color, clamp(rut * rut_strength * (0.6 + n2 * 0.6), 0.0, 1.0));
	if (lines > 0.5) {
		float edge = step(0.035, uv.x) * step(uv.x, 0.058) + step(0.942, uv.x) * step(uv.x, 0.965);
		float dash = step(0.55, fract(uv.y * 0.5)) * step(abs(uv.x - 0.5), 0.012);
		col = mix(col, vec3(0.9), clamp(edge + dash, 0.0, 1.0) * 0.85);
	}
	float sh = clamp(max(-uv.x, uv.x - 1.0) * 14.0, 0.0, 1.0);
	col = mix(col, shoulder_color * (0.8 + n2 * 0.4), sh);
	col = mix(col, ice_color, v_ice * (0.6 + n1 * 0.3) * (1.0 - sh));
	float wet = wetness * (1.0 - sh * 0.5);
	ALBEDO = col * (1.0 - wet * 0.45);
	ROUGHNESS = mix(mix(roughness_base, 0.2, v_ice), 0.1, wet);
	SPECULAR = mix(0.1, 0.5, max(wet, v_ice));
}
