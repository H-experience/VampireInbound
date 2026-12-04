shader_type canvas_item;
render_mode unshaded;
// Rain between the camera and the sea: three layers of streaks that lean with the wind.
uniform vec2 size = vec2(1920.0, 1080.0);
uniform vec2 eye = vec2(0.0);
uniform float zoom = 1.0;
uniform float now = 0.0;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
void fragment() {
	float a = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = 1.0 + float(i) * 0.55;
		vec2 p = (UV * size + eye * zoom * (0.5 + 0.2 * float(i))) / k;
		p = vec2(p.x + p.y * 0.34, p.y);
		vec2 c = vec2(7.0, 190.0);
		float col = floor(p.x / c.x);
		float y = p.y / c.y - now * (3.4 + hash(vec2(col, float(i))) * 1.6) + hash(vec2(col, 7.0 + float(i))) * 40.0;
		float on = step(0.86, hash(vec2(col, floor(y) + float(i) * 31.0)));
		float s = smoothstep(0.55, 0.95, fract(y)) * step(fract(y), 0.97);
		a += on * s * smoothstep(0.5, 0.1, abs(fract(p.x / c.x) - 0.5)) * (0.2 - 0.045 * float(i));
	}
	COLOR = vec4(0.78, 0.86, 0.9, a);
}
