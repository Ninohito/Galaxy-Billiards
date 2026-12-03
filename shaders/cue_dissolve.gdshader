shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float pixel_size : hint_range(1.0, 8.0) = 1.5;
uniform vec4 edge_color : source_color = vec4(0.25, 0.95, 0.85, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 1.0, 1.0, 1.0);

varying vec2 v_local_pos;

float hash21(vec2 p) {
	vec2 q = fract(p * vec2(123.34, 456.21));
	q += dot(q, q + 45.32);
	return fract(q.x * q.y);
}

float bayer4(vec2 cell) {
	vec2 c = mod(floor(cell), 4.0);
	vec2 b0 = mod(c, 2.0);
	vec2 b1 = floor(c * 0.5);
	float v0 = mod(b0.x * 2.0 + b0.y * 3.0, 4.0);
	float v1 = mod(b1.x * 2.0 + b1.y * 3.0, 4.0);
	return (v0 * 4.0 + v1) / 16.0;
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	if (progress > 0.0) {
		vec2 cell = floor(v_local_pos / pixel_size);
		float n = hash21(cell);
		float dither = bayer4(cell);
		float edge_bias = clamp(abs(v_local_pos.y) * 0.04, 0.0, 0.14);
		float pattern = clamp(mix(n, dither, 0.45) - edge_bias, 0.0, 1.0);
		float threshold = clamp(progress / 0.80, 0.0, 1.0);
		if (pattern < threshold) {
			discard;
		}
		float edge_band = 0.18;
		if (pattern < threshold + edge_band) {
			float t = 1.0 - (pattern - threshold) / edge_band;
			vec3 glow = mix(edge_color.rgb, core_color.rgb, t * t);
			COLOR.rgb = mix(COLOR.rgb, glow, 0.88);
		}
	}
}
