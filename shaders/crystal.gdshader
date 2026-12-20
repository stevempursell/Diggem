shader_type spatial;
// Ore crystals: per-instance colour, glossy faces with a bright rim so they
// catch the light, a darker root, and a glow for ores that have one (alpha).
render_mode cull_back;

varying float along;

void vertex() {
	along = clamp(VERTEX.y, 0.0, 1.0);
}

void fragment() {
	// Flat facets: each face takes its own normal, so the crystal reads as cut.
	vec3 fn = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = fn;
	vec3 c = COLOR.rgb;
	// Richer than the item colour, deep at the root and clearer at the tips.
	vec3 rich = pow(c, vec3(1.35));
	vec3 base = mix(rich * 0.5, rich * 1.25, smoothstep(0.0, 0.85, along));
	float rim = pow(1.0 - clamp(dot(fn, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = base;
	ROUGHNESS = 0.18;
	METALLIC = 0.12;
	SPECULAR = 0.9;
	EMISSION = rich * (0.1 + COLOR.a * 0.9 + rim * 0.3);
}
