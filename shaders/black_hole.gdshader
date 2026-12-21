shader_type spatial;
// The black hole as one flat card facing the camera (the hole sits at a fixed
// direction from the player, so it is always seen from the same side).
// Units: the shadow's radius is 1, and the card reaches `extent` from centre.
// Drawn premultiplied: the shadow blocks what is behind it, light adds on top.
//
// Layers, back to front:
//  - a soft glow around everything,
//  - the far side of the disc, bent up over the top of the shadow and, more
//    thinly, under the bottom: the lensed image,
//  - a thin photon ring hugging the shadow,
//  - the shadow itself,
//  - the near half of the disc, a thin tilted ellipse crossing in front.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float extent = 6.0;
// How flat the disc looks: the cosine of how far it is tipped toward us.
uniform float squash = 0.13;
uniform float roll_deg = 12.0;
uniform float disc_inner = 1.75;
uniform float disc_outer = 4.2;
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 warm : source_color = vec3(1.0, 0.42, 0.14);
uniform vec3 edge : source_color = vec3(0.66, 0.18, 0.52);
uniform vec3 glow_color : source_color = vec3(1.0, 0.5, 0.62);
uniform float intensity = 1.6;
uniform float glow = 0.22;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Colour and brightness of the disc at radius r and angle a (in the disc's
// own plane), with streaks that turn faster near the middle.
vec3 disc(float r, float a, float side) {
	float t = clamp((r - disc_inner) / (disc_outer - disc_inner), 0.0, 1.0);
	float on = smoothstep(disc_inner - 0.05, disc_inner + 0.12, r) * (1.0 - smoothstep(disc_outer - 0.9, disc_outer, r));
	vec3 col = mix(hot, warm, smoothstep(0.0, 0.5, t));
	col = mix(col, edge, smoothstep(0.45, 1.0, t));
	float spin = TIME * 0.5 * pow(disc_inner / r, 1.5);
	float streak = vnoise(vec2((a - spin) * 6.0 / 3.14159, r * 5.0)) * 0.6 + vnoise(vec2((a - spin) * 15.0 / 3.14159, r * 13.0)) * 0.4;
	float bright = (1.25 - t) * (0.55 + 0.75 * streak);
	// The side turning toward us is brighter.
	bright *= 1.0 + 0.55 * side;
	return col * bright * on;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * extent;
	p.y = -p.y;
	float ro = radians(roll_deg);
	p = mat2(vec2(cos(ro), sin(ro)), vec2(-sin(ro), cos(ro))) * p;
	float rho = length(p);
	float th = atan(p.y, p.x);

	// The shadow, with a slightly soft rim.
	float shadow = 1.0 - smoothstep(0.97, 1.01, rho);

	// The disc in its own plane: stretch the squashed ellipse back to a circle.
	vec2 d = vec2(p.x, p.y / squash);
	float dr = length(d);
	float da = atan(d.y, d.x);
	vec3 flat_disc = disc(dr, da, -d.x / max(dr, 0.001));
	float near = 1.0 - smoothstep(-0.05, 0.05, d.y);

	// The lensed far side: a band around the shadow, thick over the top and
	// thin underneath, fading away to the sides.
	float up = max(sin(th), 0.0);
	float down = max(-sin(th), 0.0);
	float width = 0.1 + 0.6 * up * up + 0.22 * down;
	float band = (rho - 1.04) / width;
	float lens_on = smoothstep(0.0, 0.05, band) * (1.0 - smoothstep(0.35, 1.0, band));
	// Map the band back onto disc radius, so it carries the same colours and streaks.
	vec3 lensed = disc(mix(disc_inner, disc_outer * 0.8, clamp(band, 0.0, 1.0)), th * 1.0 + 1.5708, -cos(th)) * lens_on * (0.55 + 0.25 * up);

	float photon = exp(-pow((rho - 1.03) / 0.02, 2.0)) * 1.2;
	float halo = exp(-max(rho - 1.0, 0.0) * 1.1) * glow * (1.0 - shadow);

	vec3 behind = (lensed + hot * photon + glow_color * halo) * (1.0 - shadow);
	behind += flat_disc * (1.0 - near) * (1.0 - shadow);
	vec3 front = flat_disc * near;
	// Fade everything out before the card's edge.
	float fade = 1.0 - smoothstep(extent * 0.75, extent, rho);
	ALBEDO = (behind + front) * intensity * fade;
	ALPHA = shadow * (1.0 - clamp(length(front) * 2.0, 0.0, 1.0));
}
