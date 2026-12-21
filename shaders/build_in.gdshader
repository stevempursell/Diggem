shader_type spatial;
// Used on a machine's meshes while it is being built or taken down. Below the
// cut height the machine is solid, with a bright band along the cut. Above it
// only a hologram of the shape shows: cyan contour lines and edges, so you see
// what is coming before it is printed.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform float roughness = 0.8;
uniform float metallic = 0.0;
uniform float cut_y = 0.0;
uniform float base_y = 0.0;
uniform vec3 glow : source_color = vec3(0.45, 0.95, 1.0);
// 0..1: how strongly the hologram above the cut shows.
uniform float holo = 1.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (world_pos.y > cut_y) {
		float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		float lines = step(0.86, fract((world_pos.y - base_y) * 5.0));
		float edge = smoothstep(0.55, 0.85, rim);
		float on = max(lines, edge) * holo;
		// Lines flicker faintly, brighter near the cut.
		float near = exp(-(world_pos.y - cut_y) * 1.2);
		if (on < 0.5) {
			discard;
		}
		ALBEDO = vec3(0.0);
		ROUGHNESS = 1.0;
		EMISSION = glow * (0.35 + 1.2 * near) * (0.85 + 0.15 * sin(TIME * 40.0 + world_pos.y * 20.0));
	} else {
		vec4 c = albedo * texture(albedo_tex, UV);
		ALBEDO = c.rgb;
		ROUGHNESS = roughness;
		METALLIC = metallic;
		float band = 1.0 - smoothstep(0.0, 0.12, cut_y - world_pos.y);
		EMISSION = glow * band * 3.5;
	}
}
