shader_type spatial;
// Flat-shaded, stylized rock in the concept art's palette: warm grey tops,
// violet-grey walls, layered strata on cut faces, cool violet shadows.
// Ore bands come from the same maths as scripts/world/geology.gd, so the
// colour you see is the ore you dig. Ore shows vivid on walls and cuts, and
// weathered on open ground, so cliffs and digging reveal veins.
render_mode diffuse_lambert, specular_disabled;

uniform vec3 rock_top : source_color = vec3(0.53, 0.47, 0.41);
uniform vec3 rock_dust : source_color = vec3(0.6, 0.5, 0.39);
uniform vec3 rock_dark : source_color = vec3(0.4, 0.37, 0.35);
uniform vec3 rock_side : source_color = vec3(0.42, 0.38, 0.43);
uniform vec3 rock_band : source_color = vec3(0.54, 0.45, 0.41);
uniform vec3 rock_deep : source_color = vec3(0.30, 0.28, 0.36);
uniform vec3 shadow_tint : source_color = vec3(0.72, 0.68, 0.95);
uniform float strata_spacing = 2.3;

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

void fragment() {
	vec3 n_view = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = n_view;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n_view, 0.0)).xyz);
	vec3 p = world_pos;
	float facet = hash(p * 0.9 + wn * 3.0);

	// Open ground: warm grey, broken into large patches of rust dust and
	// darker basalt so the plains are not one flat colour.
	float big = vnoise(p.xz * 0.018) * 0.65 + vnoise(p.xz * 0.06) * 0.35;
	vec3 top = mix(rock_dark, rock_top, smoothstep(0.25, 0.55, big));
	top = mix(top, rock_dust, smoothstep(0.58, 0.8, big) * 0.8);

	// Walls: violet-grey with bold strata, like the quarry walls in the concept.
	float sway = sin(p.x * 0.05) * 1.5 + sin(p.z * 0.04) * 1.2;
	float strata = fract((p.y + sway) / strata_spacing);
	// Layers of uneven thickness: each layer's shade comes from a hash of its index.
	float layer = floor((p.y + sway) / strata_spacing);
	float shade = hash(vec3(layer, 7.0, 3.0));
	vec3 side = mix(rock_side, rock_band, shade * 0.7);
	// Some layers run warm ochre, like the sandier beds in the concept's pit walls.
	side = mix(side, rock_dust * 0.92, step(0.72, shade) * 0.55);
	side *= 0.9 + 0.1 * step(0.1, strata);
	// Painterly brushwork: long horizontal streaks and a few dark cracks, so
	// walls read as painted rock rather than flat polygons.
	float along = p.x * 0.7 + p.z * 0.7;
	float streak = vnoise(vec2(along * 0.45, (p.y + sway) * 2.2));
	side *= 0.86 + 0.24 * streak;
	// Vertical joints break the layers into blocks, like the concept's cliffs.
	float joint = vnoise(vec2(along * 0.9, floor((p.y + sway) / strata_spacing) * 3.1));
	side *= mix(0.7, 1.0, smoothstep(0.04, 0.1, abs(fract(along * 0.22 + joint * 0.6) - 0.5)));

	float up = smoothstep(0.5, 0.82, wn.y);
	vec3 col = mix(side, top, up);
	float depth = clamp((-p.y - 4.0) / 40.0, 0.0, 1.0);
	col = mix(col, rock_deep, depth * (1.0 - up * 0.5));
	// Per-facet tint so neighbouring triangles separate a little, like painted low poly.
	col *= 0.93 + 0.1 * facet;

	for (int i = 0; i < ore_count; i++) {
		vec4 b = ore_band[i];
		vec4 s = ore_shape[i];
		vec4 pa = ore_patch[i];
		if (p.y < pa.z || p.y > pa.w) continue;
		float f = s.w;
		float warp = s.z * 0.5 * (sin(f * p.x + 0.6 * sin(f * 0.7 * p.z + s.y)) + sin(f * 1.3 * p.z + 2.1 + s.y * 0.5));
		float d = dot(p, b.xyz) + warp;
		float m = mod(d + s.y, b.w);
		float patch = sin(p.x * pa.x + s.y) * sin(p.z * pa.x * 0.8 - s.y) + 0.3 * sin(p.y * pa.x * 2.0 + s.y);
		if (m < s.x && patch > pa.y) {
			// A vein is a stack of stripes, not one colour: its own ore in the
			// thick layers, thin seams of the other ores' colours between them,
			// and dark matrix lines, wobbling like brushwork.
			float t = m / s.x + (vnoise(vec2(p.x * 0.31 + p.z * 0.27, p.y * 0.4)) - 0.5) * 0.22;
			vec3 own = ore_color[i].rgb;
			vec3 acc1 = ore_color[(i + 1) % ore_count].rgb;
			vec3 acc2 = ore_color[(i + 2) % ore_count].rgb;
			vec3 oc = own;
			float glow = ore_color[i].a;
			if (t < 0.1 || t > 0.94) {
				oc = mix(col, own, 0.35) * 0.7;
				glow = 0.0;
			} else if (t < 0.4) {
				oc = own;
			} else if (t < 0.5) {
				oc = acc1 * 1.05;
				glow = ore_color[(i + 1) % ore_count].a;
			} else if (t < 0.56) {
				oc = own * 0.45;
				glow = 0.0;
			} else if (t < 0.82) {
				oc = mix(own, vec3(1.0), 0.12);
			} else {
				oc = acc2;
				glow = ore_color[(i + 2) % ore_count].a;
			}
			// Light and dark flecks so it glints like crystal, not one sheen.
			float fleck = vnoise(vec2(p.x + p.y * 0.7, p.z - p.y * 0.6) * 5.0) * 0.6 + vnoise(vec2(p.x - p.z, p.y) * 13.0) * 0.4;
			// Ore sits in the rock as broken lenses, with rock showing between,
			// and bright crystal glints, rather than as a flat painted stripe.
			float lens = vnoise(vec2(p.x * 0.8 + p.y * 0.5, p.z * 0.8 - p.y * 0.45)) * 0.7 + fleck * 0.3;
			oc = mix(col * 0.62, oc * 0.85, smoothstep(0.4, 0.52, lens));
			oc *= 0.7 + 0.35 * fleck;
			oc += oc * 1.3 * smoothstep(0.8, 0.95, fleck);
			oc *= 0.92 + 0.12 * facet;
			// Weathered where it lies open to the sky, vivid in walls and fresh cuts.
			float weather = up * (1.0 - depth) * 0.3;
			col = mix(oc, col * mix(vec3(1.0), oc * 1.6, 0.35), weather);
			EMISSION = oc * glow * (1.0 - weather) * 0.6;
			break;
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}

// Wrapped diffuse with cool shadows: the side turned from the sun, and ground
// in shadow, takes a violet tint instead of going grey, as in the concept art.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp(ndl * 0.6 + 0.4, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = clamp(ndl * 2.0, 0.0, 1.0) * mix(0.35, 1.0, clamp(ATTENUATION, 0.0, 1.0));
		vec3 tint = mix(shadow_tint, vec3(1.0), lit);
		float strength = mix(wrap * 0.6, wrap, lit);
		DIFFUSE_LIGHT += LIGHT_COLOR * strength * tint / PI;
	} else {
		// Lamps and the headlamp: plain wrapped diffuse with their own falloff.
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	}
}
