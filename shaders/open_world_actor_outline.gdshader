shader_type spatial;
// An inverted hull only for the controlled survivor, not a fullscreen pass.
// The shell is measured in world metres, independent of imported rig scale.
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;
uniform vec4 ink : source_color = vec4(0.105,0.115,0.090,1.0);
uniform float width_m : hint_range(0.0,0.04) = 0.022;
void vertex() {
	vec3 axis_scale = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	VERTEX += NORMAL * width_m / max(axis_scale,vec3(0.001));
}
void fragment() {
	ALBEDO = ink.rgb;
}
