shader_type spatial;

uniform vec3 grass_a : source_color = vec3(0.28, 0.38, 0.16);
uniform vec3 grass_b : source_color = vec3(0.38, 0.42, 0.20);
uniform vec3 dirt : source_color = vec3(0.42, 0.33, 0.22);
uniform vec3 rock : source_color = vec3(0.45, 0.43, 0.40);
uniform vec3 snow_color : source_color = vec3(0.86, 0.90, 0.96);
uniform float snow_cover = 0.0;
uniform float wetness = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(noise_tex, wpos.xz * 0.011).r;
	float n2 = texture(noise_tex, wpos.xz * 0.07).r;
	float n3 = texture(noise_tex, wpos.xz * 0.33).r;
	vec3 col = mix(grass_a, grass_b, smoothstep(0.3, 0.7, n1));
	col = mix(col, dirt, smoothstep(0.55, 0.8, n2) * 0.55);
	float slope = 1.0 - wnorm.y;
	col = mix(col, rock, smoothstep(0.22, 0.42, slope + (n2 - 0.5) * 0.15));
	col *= 0.85 + n3 * 0.3;
	float snow = snow_cover * (1.0 - smoothstep(0.38, 0.62, slope + (n2 - 0.5) * 0.2));
	col = mix(col, snow_color * (0.93 + n3 * 0.07), snow);
	ALBEDO = col * (1.0 - wetness * 0.2);
	ROUGHNESS = mix(0.95, 0.6, wetness);
	SPECULAR = 0.25;
}
