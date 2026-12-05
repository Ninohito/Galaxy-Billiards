shader_type spatial;
// 3Dのボール。模様は BallTexture3D(BallRenderer.surface_color を共有)を球面座標で貼る。
// 手球よりカメラ側にあって手球を隠している部分だけ、透明度を上げる(手球が見えるように)。
//   隠している度合い = 視線の向きが手球の見かけの円にどれだけ近いか(focus_spread 倍まで滑らかに)
//                    × 手球よりどれだけ手前か(focus_radius ぶんで滑らかに)。
render_mode depth_prepass_alpha;

uniform sampler2D pattern : source_color, filter_nearest, repeat_enable;
// 手球の中心(ワールド座標)と半径。fade_enabled が false の球(手球自身・手球が無いとき)は透かさない。
uniform vec3 focus_center = vec3(0.0);
uniform float focus_radius = 6.0;
uniform bool fade_enabled = false;
// 手球の見かけの半径の何倍の範囲まで透かすか、いちばん透けたときの不透明度。
uniform float focus_spread = 1.6;
uniform float min_alpha = 0.3;
// 狙う球(最小番号の的球)をうっすら光らせる強さ(0 = 通常)。TableView3D が明滅させる。
uniform float highlight = 0.0;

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
	EMISSION = (ALBEDO + vec3(0.35)) * highlight;
	float alpha = 1.0;
	if (fade_enabled) {
		vec3 fc = (VIEW_MATRIX * vec4(focus_center, 1.0)).xyz;
		float fd = length(fc);
		float pd = length(VERTEX);
		if (fd > focus_radius) {
			float ang = acos(clamp(dot(VERTEX / pd, fc / fd), -1.0, 1.0));
			float cue_ang = asin(clamp(focus_radius / fd, 0.0, 1.0));
			float cover = 1.0 - smoothstep(cue_ang * 0.9, cue_ang * focus_spread, ang);
			float in_front = smoothstep(0.0, focus_radius, fd - pd);
			alpha = mix(1.0, min_alpha, cover * in_front);
		}
	}
	ALPHA = alpha;
}
