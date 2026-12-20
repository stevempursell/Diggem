shader_type spatial;
// The ion storm's funnel: a tapered cylinder of swirling, soft-edged cloud
// that snakes as it turns. Painted look: banded noise, no lighting.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec3 dark : source_color = vec3(0.17, 0.17, 0.21);
uniform vec3 light : source_color = vec3(0.5, 0.5, 0.55);
uniform float amount = 1.0;
uniform float height = 300.0;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying float h;

void vertex() {
	h = VERTEX.y / height + 0.5;
	// Snake the column: the base wanders while the top stays under the cloud.
	float bend = (1.0 - h) * (1.0 - h);
	VERTEX.x += sin(TIME * 0.35 + h * 3.0) * 26.0 * bend;
	VERTEX.z += cos(TIME * 0.27 + h * 2.4) * 18.0 * bend;
}

void fragment() {
	// Swirl bands wrap round the funnel and climb as it spins. Sine round the
	// funnel keeps the seam invisible; noise breaks the bands up.
	float wob = vnoise(vec2(h * 6.0 - TIME * 0.3, UV.x * 2.0 + 7.0)) * 3.0;
	float sw = 0.5 + 0.5 * sin(UV.x * TAU * 5.0 + h * 9.0 - TIME * 1.4 + wob);
	float band = smoothstep(0.15, 0.85, sw * 0.7 + vnoise(vec2(h * 18.0, TIME * 0.2)) * 0.3);
	vec3 col = mix(dark, light, band * 0.6 + h * 0.35);
	// Soft edges: thin where the surface turns away, and fades at the ends.
	float facing = abs(dot(NORMAL, VIEW));
	float a = pow(facing, 0.7) * (0.55 + 0.45 * band);
	a *= smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.85, 1.0, h));
	ALBEDO = col;
	ALPHA = clamp(a * amount, 0.0, 1.0);
}
