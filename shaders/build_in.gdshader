shader_type spatial;
// Used on a machine's meshes while it is being built or taken down: everything
// above the cut height is hidden, and a bright band glows along the cut.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform float roughness = 0.8;
uniform float metallic = 0.0;
uniform float cut_y = 0.0;
uniform vec3 glow : source_color = vec3(0.45, 0.95, 1.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (world_pos.y > cut_y) {
		discard;
	}
	vec4 c = albedo * texture(albedo_tex, UV);
	ALBEDO = c.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	float band = 1.0 - smoothstep(0.0, 0.1, cut_y - world_pos.y);
	EMISSION = glow * band * 3.0;
}
