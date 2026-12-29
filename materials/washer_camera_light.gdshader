shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

// The camera's lamp and the light around it on the white housing. The lamp is only 6 mm wide,
// so its halo is wider and stronger than a real one to be seen from where the player stands.

uniform vec3 light_color : source_color = vec3(1.0, 0.05, 0.03);
uniform float level : hint_range(0.0, 1.0) = 1.0;

const float LAMP_RADIUS = 0.0034;
const float QUAD_SIZE = 0.12;

void fragment() {
	float away = length(UV - 0.5) * QUAD_SIZE;
	float lamp = 1.0 - smoothstep(LAMP_RADIUS - 0.0004, LAMP_RADIUS + 0.0006, away);
	float hot = exp(-away * away * 260000.0);
	float beside = max(away - LAMP_RADIUS, 0.0);
	float halo = 0.85 * exp(-beside * 190.0) + 0.50 * exp(-beside * 60.0);
	halo *= 1.0 - smoothstep(0.55, 1.0, away / (QUAD_SIZE * 0.5));
	// Above 1, so the room's glow effect takes it up as well.
	ALBEDO = light_color * mix(1.0, 2.2, lamp) + vec3(1.0, 0.55, 0.45) * hot * lamp;
	ALPHA = clamp(max(lamp, halo), 0.0, 1.0) * level;
}
