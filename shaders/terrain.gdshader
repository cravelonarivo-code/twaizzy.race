shader_type spatial;
// Terrain : herbe (deux teintes + herbe sèche), terre, roche dans les pentes, neige.
// Grain fin près de la caméra, qui s'efface au loin pour éviter le scintillement.

uniform vec3 grass_a : source_color = vec3(0.16, 0.24, 0.09);
uniform vec3 grass_b : source_color = vec3(0.27, 0.32, 0.13);
uniform vec3 grass_dry : source_color = vec3(0.42, 0.38, 0.21);
uniform vec3 dirt : source_color = vec3(0.36, 0.28, 0.19);
uniform vec3 rock : source_color = vec3(0.42, 0.40, 0.37);
uniform vec3 snow_color : source_color = vec3(0.86, 0.90, 0.96);
uniform float snow_cover = 0.0;
uniform float dry_amount = 0.35;
uniform float wetness = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(25.0, 110.0, dist);
	float n1 = texture(noise_tex, wpos.xz * 0.006).r;
	float n2 = texture(noise_tex, wpos.xz * 0.045).r;
	float n3 = texture(noise_tex, wpos.xz * 0.21).r;
	float d1 = texture(detail_tex, wpos.xz * 0.35).r;
	float d2 = texture(detail_tex, wpos.xz * 1.3).r;

	// Herbe : grandes taches claires / sombres, plaques d'herbe sèche
	vec3 col = mix(grass_a, grass_b, smoothstep(0.32, 0.68, n1));
	col = mix(col, grass_dry, smoothstep(0.62, 0.82, n2 + n1 * 0.3) * dry_amount);
	col = mix(col, dirt, smoothstep(0.6, 0.85, n2 * 0.7 + n3 * 0.5) * 0.45);
	// Pentes rocheuses avec strates
	float slope = 1.0 - wnorm.y;
	float rk = smoothstep(0.2, 0.4, slope + (n2 - 0.5) * 0.18);
	vec3 rcol = rock * (0.8 + 0.35 * texture(noise_tex, vec2(wpos.x * 0.05 + wpos.z * 0.05, wpos.y * 0.6)).r);
	col = mix(col, rcol, rk);
	// Grain fin (touffes, cailloux), seulement près de la caméra
	float grain = mix(0.5, d1 * 0.6 + d2 * 0.4, near);
	col *= 0.78 + grain * 0.42 + (n3 - 0.5) * 0.12;
	// Neige
	float snow = snow_cover * (1.0 - smoothstep(0.38, 0.62, slope + (n2 - 0.5) * 0.2));
	vec3 scol = snow_color * (0.9 + 0.1 * mix(0.5, d1, near));
	col = mix(col, scol, snow);
	ALBEDO = col * (1.0 - wetness * 0.25);
	ROUGHNESS = mix(0.95, 0.55, wetness) - snow * 0.15;
	SPECULAR = 0.2 + snow * 0.15;
}
