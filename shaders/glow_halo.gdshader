shader_type spatial;
// A soft camera-facing glow around the black hole.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.55, 0.75);
uniform float strength = 0.7;
uniform float core = 0.2;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = smoothstep(core * 0.9, core, r) * (1.0 - smoothstep(core, core + 0.06, r));
	float halo = smoothstep(1.0, core, r);
	ALBEDO = color * (halo * halo * strength + ring * 2.5);
}
