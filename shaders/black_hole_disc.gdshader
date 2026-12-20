shader_type spatial;
// The black hole's accretion disc and photon ring, drawn on a flat quad.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float inner = 0.28;
uniform float outer = 0.5;
uniform vec3 hot : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 warm : source_color = vec3(1.0, 0.45, 0.35);
uniform vec3 cool : source_color = vec3(0.75, 0.3, 0.85);
uniform float intensity = 1.6;
uniform float bands = 7.0;

void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	float t = clamp((r - inner) / (outer - inner), 0.0, 1.0);
	float ring = step(inner, r) * (1.0 - smoothstep(outer - 0.04, outer, r));
	// Chunky stepped colour bands, in keeping with the flat-shaded look.
	float stepped = floor(t * bands) / bands;
	vec3 col = mix(hot, warm, smoothstep(0.0, 0.45, stepped));
	col = mix(col, cool, smoothstep(0.45, 1.0, stepped));
	float swirl = 0.85 + 0.15 * sin(a * 3.0 + r * 30.0 - TIME * 0.6);
	ALBEDO = col * intensity * swirl * ring * (1.0 - stepped * 0.55);
}
