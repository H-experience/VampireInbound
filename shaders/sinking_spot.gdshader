shader_type spatial;
// The shadow of an aircraft on the deck it stands on: pressed flat along the light. The more the deck leans, the further it falls down the slope.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 2;
uniform vec4 deck = vec4(0.0, 1.0, 0.0, 20.0);     // Which way its surface faces and how far it is from the middle of the sea below her.
uniform vec3 sun = vec3(-0.583, 0.720, -0.377);
uniform float strength = 0.4;
varying float y;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p -= sun * max(0.0, dot(deck.xyz, p) - deck.w) / max(dot(deck.xyz, sun), 0.25);
	y = p.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	if (y < 0.0) discard;
	ALBEDO = vec3(0.0, 0.004, 0.01);
	ALPHA = strength;
}
