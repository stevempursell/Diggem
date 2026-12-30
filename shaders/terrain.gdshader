shader_type spatial;
// Flat-shaded, stylized rock in the concept art's palette: warm grey tops,
// violet-grey walls, layered strata on cut faces, cool violet shadows.
// Ore bands come from the same maths as scripts/world/geology.gd, so the
// colour you see is the ore you dig. Ore shows vivid on walls and cuts, and
// weathered on open ground, so cliffs and digging reveal veins.
render_mode diffuse_lambert, specular_disabled;

uniform vec3 rock_top : source_color = vec3(0.37, 0.31, 0.27);
uniform vec3 rock_dust : source_color = vec3(0.46, 0.35, 0.26);
uniform vec3 rock_dark : source_color = vec3(0.24, 0.22, 0.22);
uniform vec3 rock_side : source_color = vec3(0.3, 0.27, 0.3);
uniform vec3 rock_band : source_color = vec3(0.42, 0.33, 0.29);
uniform vec3 rock_deep : source_color = vec3(0.30, 0.28, 0.36);
uniform vec3 shadow_tint : source_color = vec3(0.55, 0.55, 0.9);
uniform float strata_spacing = 2.3;
// Anti-tiling: how strongly large-scale variation drifts the colour across
// the land, and how much fine grit shows up close to the camera.
uniform float macro_strength = 1.0;
uniform float grit_strength = 1.0;

uniform int ore_count = 0;
uniform vec4 ore_band[8];   // normal.xyz, spacing
uniform vec4 ore_shape[8];  // thickness, offset, warp amplitude, warp frequency
uniform vec4 ore_patch[8];  // patch frequency, patch threshold, min y, max y
uniform vec4 ore_color[8];

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Fractal noise whose octaves are each rotated and offset, so no grid or
// repeat lines up from one scale to the next.
float fbm(vec2 p, int octaves) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < octaves; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.03 + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return v;
}

// Noise on whichever two axes the surface faces, blended by the normal,
// so walls and floors both get detail without stretching.
float tri_noise(vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return vnoise(p.yz * scale) * w.x + vnoise(p.xz * scale + 31.7) * w.y + vnoise(p.xy * scale + 57.1) * w.z;
}

void fragment() {
	vec3 n_view = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = n_view;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n_view, 0.0)).xyz);
	vec3 p = world_pos;
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	// Per-facet tint keyed to the triangle's own normal, plus slow noise, so
	// neighbouring triangles separate without the old 1 m square grid.
	float facet = fract(sin(dot(floor(wn * 23.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	facet = mix(facet, vnoise(p.xz * 0.37 + p.y * 0.21), 0.45);
	// Warp the coordinates the patterns are read through, so strata, joints
	// and patches wander instead of running ruler-straight.
	vec2 warp = vec2(fbm(p.xz * 0.011, 3), fbm(p.xz * 0.011 + 41.0, 3)) - 0.5;

	// Open ground: warm grey, broken into large patches of rust dust and
	// darker basalt so the plains are not one flat colour.
	float big = fbm(p.xz * 0.018 + warp * 2.5, 4);
	vec3 top = mix(rock_dark, rock_top, smoothstep(0.25, 0.55, big));
	top = mix(top, rock_dust, smoothstep(0.58, 0.8, big) * 0.8);

	// Walls: violet-grey with bold strata, like the quarry walls in the concept.
	float sway = sin(p.x * 0.05) * 1.5 + sin(p.z * 0.04) * 1.2 + warp.x * 7.0 + (fbm(vec2(p.x + p.z, p.y) * 0.08, 2) - 0.5) * 1.2;
	float strata = fract((p.y + sway) / strata_spacing);
	// Layers of uneven thickness: each layer's shade comes from a hash of its index.
	float layer = floor((p.y + sway) / strata_spacing);
	float shade = hash(vec3(layer, 7.0, 3.0));
	vec3 side = mix(rock_side, rock_band, shade * 0.7);
	// Some layers run warm ochre, like the sandier beds in the concept's pit walls.
	side = mix(side, rock_dust * 0.92, step(0.72, shade) * 0.55);
	side *= 0.9 + 0.1 * step(0.1, strata);
	float along = p.x * 0.7 + p.z * 0.7 + warp.y * 9.0;
	// Vertical joints break the layers into blocks, like the concept's cliffs.
	float joint = vnoise(vec2(along * 0.9, floor((p.y + sway) / strata_spacing) * 3.1));
	side *= mix(0.7, 1.0, smoothstep(0.04, 0.1, abs(fract(along * 0.22 + joint * 0.6) - 0.5)));

	float up = smoothstep(0.5, 0.82, wn.y);
	vec3 col = mix(side, top, up);
	float depth = clamp((-p.y - 4.0) / 40.0, 0.0, 1.0);
	col = mix(col, rock_deep, depth * (1.0 - up * 0.5));
	// Per-facet tint so neighbouring triangles separate a little, like painted low poly.
	col *= 0.86 + 0.24 * facet;

	// Macro variation over hundreds of metres: whole stretches of land run a
	// little lighter, darker, warmer or cooler, so distance never shows one
	// repeated tone.
	float macro = fbm(p.xz * 0.0045 + 3.7, 3);
	float macro2 = fbm(p.xz * 0.0021 - 11.0, 2);
	col *= mix(1.0, 0.8 + 0.4 * macro, macro_strength);
	col = mix(col, col * vec3(1.04, 0.99, 0.93), smoothstep(0.45, 0.7, macro2) * macro_strength);
	col = mix(col, col * vec3(0.92, 0.95, 1.05), smoothstep(0.45, 0.25, macro2) * macro_strength * 0.8);

	// Close up: fine grit, small stains and pale flecks, faded out with
	// distance before they can shimmer.
	float near = (1.0 - smoothstep(6.0, 34.0, dist)) * grit_strength;
	if (near > 0.0) {
		float g1 = tri_noise(p, wn, 3.1);
		float g2 = tri_noise(p, wn, 9.7);
		float stain = smoothstep(0.55, 0.8, tri_noise(p + 7.0, wn, 0.9));
		// The finest layer fades sooner: past ~16 m it is smaller than a pixel.
		float fine = 1.0 - smoothstep(5.0, 16.0, dist);
		col *= 1.0 + near * ((g1 - 0.5) * 0.22 - stain * 0.12) + fine * grit_strength * (g2 - 0.5) * 0.14;
		col = mix(col, rock_dust * 1.18, fine * grit_strength * smoothstep(0.86, 0.95, g2) * up * 0.3);
	}
	// Mid range: a softer mottling that takes over as the grit fades.
	float mid = smoothstep(8.0, 30.0, dist) * (1.0 - smoothstep(120.0, 260.0, dist));
	col *= 1.0 + mid * (tri_noise(p, wn, 0.55) - 0.5) * 0.2 * grit_strength;

	// Ore is not drawn on the rock at all: it shows as crystals (OreCrystals).
	// The ore uniforms stay so Geology can still hand them over.
	ALBEDO = col;
	ROUGHNESS = 1.0;
}

// Wrapped diffuse with cool shadows: the side turned from the sun, and ground
// in shadow, takes a violet tint instead of going grey, as in the concept art.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp(ndl * 0.8 + 0.2, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = clamp(ndl * 2.0, 0.0, 1.0) * mix(0.12, 1.0, clamp(ATTENUATION, 0.0, 1.0));
		vec3 tint = mix(shadow_tint, vec3(1.0), lit);
		float strength = mix(wrap * 0.4, wrap, lit);
		DIFFUSE_LIGHT += LIGHT_COLOR * strength * tint / PI;
	} else {
		// Lamps and the headlamp: plain wrapped diffuse with their own falloff.
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	}
}
