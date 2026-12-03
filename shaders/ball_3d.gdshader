shader_type spatial;
// 3Dボールの模様。メッシュのローカル方向から正距円筒テクスチャを引く(BallTexture3D と対応)。
// UV に依存しないので、SphereMesh の UV の約束が変わっても模様がずれない。

uniform sampler2D pattern : source_color, filter_nearest, repeat_enable;

varying vec3 local_dir;

void vertex() {
	local_dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(local_dir);
	float u = atan(d.x, d.z) / (2.0 * PI) + 0.5;
	float v = acos(clamp(d.y, -1.0, 1.0)) / PI;
	ALBEDO = texture(pattern, vec2(u, v)).rgb;
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
}
