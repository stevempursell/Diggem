shader_type spatial;
// Flat-shaded, stylized rock. Ore bands come from the same maths as
// scripts/world/geology.gd, so the colour you see is the ore you dig.
render_mode diffuse_lambert, specular_disabled;

uniform vec3 rock_top : source_color = vec3(0.62, 0.57, 0.52);
uniform vec3 rock_side : source_color = vec3(0.46, 0.43, 0.48);
uniform vec3 rock_deep : source_color = vec3(0.33, 0.31, 0.37);
uniform float strata_spacing = 3.1;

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

void fragment() {
	vec3 n_view = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = n_view;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n_view, 0.0)).xyz);
	vec3 p = world_pos;

	// Plain rock: warm dusty tops, cooler purple-grey sides, darker with depth,
	// and faint strata so cut faces read as layered.
	float up = smoothstep(0.45, 0.85, wn.y);
	vec3 col = mix(rock_side, rock_top, up);
	float depth = clamp((-p.y - 4.0) / 40.0, 0.0, 1.0);
	col = mix(col, rock_deep, depth * (1.0 - up * 0.5));
	float strata = fract((p.y + sin(p.x * 0.05) * 1.5 + sin(p.z * 0.04) * 1.2) / strata_spacing);
	col *= 0.93 + 0.07 * step(0.5, strata);
	// Per-facet tint so neighbouring triangles separate a little, like painted low poly.
	col *= 0.95 + 0.07 * hash(p * 0.9 + wn * 3.0);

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
			vec3 oc = ore_color[i].rgb;
			// A darker rim at the band's edges keeps veins readable at a distance.
			float edge = min(m, s.x - m);
			oc *= mix(0.62, 1.0, smoothstep(0.08, 0.28, edge));
			oc *= mix(0.85, 1.0, up);
			oc *= 0.94 + 0.08 * hash(p * 0.9 + wn * 3.0);
			col = oc;
			EMISSION = oc * ore_color[i].a;
			break;
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}

// Wrapped diffuse: faces turned away from the sun still pick up some of it,
// so pits and cut faces stay readable instead of going black.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp(ndl * 0.6 + 0.4, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
}
