shader_type sky;
// Ciel : dégradé, soleil (ou lune), nuages et étoiles.
// Pas de TIME ici : un ciel immobile évite de recalculer l'éclairage ambiant à chaque image.

uniform vec3 top_color : source_color = vec3(0.24, 0.45, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.66, 0.76, 0.88);
uniform vec3 ground_color : source_color = vec3(0.35, 0.38, 0.40);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_glow = 0.35;
uniform float sun_disc = 1.0;
uniform float cloud_cover = 0.45;
uniform vec3 cloud_light : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_dark : source_color = vec3(0.62, 0.67, 0.75);
uniform float stars = 0.0;
uniform float moon = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.5));
	col = mix(col, ground_color, smoothstep(0.0, -0.1, h));

	vec3 ldir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float sd = max(dot(d, ldir), 0.0);
	// Halo autour du soleil, plus fort près de l'horizon
	col += sun_tint * (pow(sd, 8.0) * sun_glow + pow(sd, 64.0) * sun_glow * 0.8) * (LIGHT0_ENABLED ? 1.0 : 0.0);

	// Étoiles
	if (stars > 0.0 && h > 0.0) {
		vec3 cell = floor(d * 260.0);
		float s = hash3(cell);
		float star = step(0.9975, s) * (0.5 + 0.5 * hash3(cell + 7.0));
		col += vec3(star * stars * smoothstep(0.0, 0.25, h));
	}

	// Disque du soleil / de la lune
	if (LIGHT0_ENABLED) {
		float disc = smoothstep(0.99955, 0.9997, sd);
		col = mix(col, sun_tint * (moon > 0.5 ? 1.2 : 18.0), disc * sun_disc);
	}

	// Nuages projetés sur un plafond
	if (h > 0.0 && cloud_cover > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * 0.22;
		float n = texture(noise_tex, uv * 0.55).r * 0.55
			+ texture(noise_tex, uv * 1.4 + vec2(0.31, 0.17)).r * 0.3
			+ texture(noise_tex, uv * 3.7 + vec2(0.71, 0.53)).r * 0.15;
		float edge = 1.0 - cloud_cover;
		float c = smoothstep(edge - 0.02, edge + 0.22, n);
		c *= smoothstep(0.0, 0.18, h);
		// Dessous plus sombre, bords éclairés côté soleil
		float thick = smoothstep(edge, edge + 0.4, n);
		vec3 cc = mix(cloud_light, cloud_dark, thick * 0.85);
		cc += sun_tint * pow(sd, 6.0) * 0.35 * (1.0 - thick);
		col = mix(col, cc, c * 0.92);
	}
	COLOR = col;
}
