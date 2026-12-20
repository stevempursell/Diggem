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

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Broken rock: the surface is cut into angular blocks. Returns each block's
// own random lean in xyz and the distance to the nearest crack in w.
vec4 blocks(vec3 q) {
	vec3 i = floor(q);
	vec3 f = fract(q);
	float d1 = 9.0;
	float d2 = 9.0;
	vec3 id = vec3(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 o = hash3(i + g);
				vec3 r = g + o - f;
				float d = dot(r, r);
				if (d < d1) {
					d2 = d1;
					d1 = d;
					id = o;
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return vec4(id - 0.5, sqrt(d2) - sqrt(d1));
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
	float along = p.x * 0.7 + p.z * 0.7;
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
			// Ore shows mainly as crystals growing out of the rock (OreCrystals).
			// The rock around a vein is only darker and faintly stained, with a
			// few small glints, so it reads as mineralised rock, not paint.
			vec3 oc = ore_color[i].rgb;
			float fleck = hash(p * 23.0 + wn * 5.0);
			col = mix(col * 0.78, oc * 0.5, 0.12);
			float glint = 0.0;
			col = mix(col, oc * 1.2, glint * 0.8);
			EMISSION = oc * glint * (0.3 + ore_color[i].a);
			break;
		}
	}
	// Carved relief, fading with distance so far ground stays calm. Blocks are
	// slabs: wide and low, like bedded rock. Each leans its own way, so the sun
	// picks the faces apart, and the cracks between them sit in shadow.
	float near = 1.0 - smoothstep(22.0, 55.0, length(VERTEX));
	if (near > 0.0) {
		float wall = 1.0 - up;
		vec4 bl = blocks((p + vec3(0.0, sway, 0.0)) * vec3(0.6, 1.5, 0.6));
		// Walls are blocky and fractured; open ground is worn almost smooth,
		// with only a slight lean to each slab and hairline cracks.
		float k = near * mix(0.22, 1.0, wall);
		vec3 rn = wn + bl.xyz * 0.5 * k;
		// Bedding ledges on walls: each layer has a lit shoulder and an undercut.
		rn.y += wall * near * (smoothstep(0.78, 1.0, strata) * 0.8 - (1.0 - smoothstep(0.0, 0.1, strata)) * 0.7);
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(rn), 0.0)).xyz);
		float crack = smoothstep(0.0, mix(0.025, 0.06, wall), bl.w);
		col *= mix(1.0, mix(mix(0.8, 0.5, wall), 1.0, crack), near);
		col *= 1.0 + bl.x * 0.14 * k;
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
