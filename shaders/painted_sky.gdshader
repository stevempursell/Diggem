shader_type sky;
// Painted sky: a soft gradient, a sun disc, drifting clouds cut into a few
// flat tones like a painted backdrop, and stars that come out at night.
// Colours are set from script (PaintedSky) by the day cycle and storms.

uniform vec3 sky_top_color : source_color = vec3(0.03, 0.2, 0.25);
uniform vec3 sky_horizon_color : source_color = vec3(0.36, 0.62, 0.6);
uniform vec3 ground_horizon_color : source_color = vec3(0.3, 0.32, 0.34);
uniform vec3 ground_bottom_color : source_color = vec3(0.2, 0.2, 0.22);
uniform float sky_curve = 0.35;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.52;
uniform float cloud_speed = 0.004;
uniform float storm = 0.0;
uniform float night = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;
	vec3 col;
	if (h >= 0.0) {
		float t = pow(clamp(h, 0.0, 1.0), sky_curve);
		col = mix(sky_horizon_color, sky_top_color, t);
	} else {
		col = mix(ground_horizon_color, ground_bottom_color, clamp(-h * 4.0, 0.0, 1.0));
	}

	vec3 sun_dir = LIGHT0_DIRECTION;
	float sun_dot = dot(dir, sun_dir);
	vec3 sun_col = LIGHT0_COLOR * LIGHT0_ENERGY;
	if (LIGHT0_ENABLED && h > -0.05) {
		// Broad warm glow around the sun, then a crisp disc.
		col += sun_col * 0.18 * pow(max(sun_dot, 0.0), 8.0);
		col = mix(col, sun_col * 1.6 + vec3(0.4), smoothstep(0.9993, 0.9996, sun_dot) * (1.0 - storm));
	}

	if (h > 0.0) {
		// Clouds on a flat layer overhead, so they bunch up toward the horizon.
		vec2 uv = dir.xz / (h + 0.12) * 0.13;
		uv += vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n = texture(cloud_noise, uv).r * 0.7 + texture(cloud_noise, uv * 2.3 + 0.37).r * 0.3;
		float cover = mix(cloud_cover, 0.85, storm);
		float d = n - (1.0 - cover);
		// Three flat tones: shadowed body, lit body, bright rim facing the sun.
		float body = step(0.0, d);
		float lit = step(0.07, d);
		vec3 base = mix(sky_horizon_color, sky_top_color, 0.35);
		vec3 shade = mix(base * 0.55, vec3(0.32, 0.28, 0.4), storm * 0.6);
		// Lit tops only on the side of the sky the sun is in; the rest stays heavy.
		float sunward = 0.15 + 0.85 * smoothstep(-0.2, 0.9, sun_dot);
		vec3 light_tone = mix(mix(base * 0.8, min(sun_col * 0.62, vec3(0.95)), 0.45 * sunward), shade * 1.15, storm);
		vec3 cloud = mix(shade, light_tone, lit);
		// A thin bright rim where the cloud edge catches the sun.
		float rim = body * (1.0 - step(0.025, d));
		cloud = mix(cloud, min(sun_col * 0.5, vec3(1.0)), rim * 0.8 * pow(max(sun_dot, 0.0), 3.0) * (1.0 - storm) * (1.0 - night));
		cloud += sun_col * 0.25 * pow(max(sun_dot, 0.0), 6.0) * lit * (1.0 - storm);
		float fade = smoothstep(0.02, 0.18, h);
		col = mix(col, cloud, body * fade * 0.92);

		// Stars where the sky is dark and clear.
		vec2 cell = floor(dir.xz / (h + 0.25) * 140.0);
		float star = step(0.9965, hash(cell)) * night * night * (1.0 - body) * smoothstep(0.05, 0.3, h);
		col += vec3(0.85, 0.85, 1.0) * star;
	}
	COLOR = col;
}
