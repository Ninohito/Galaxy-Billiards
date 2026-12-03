shader_type spatial;
// ボールの下の丸い影(簡易)。QuadMesh を水平に置いて使う。
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = (1.0 - smoothstep(0.55, 1.0, d)) * strength;
	ALBEDO = vec3(0.0);
	ALPHA = a;
}
