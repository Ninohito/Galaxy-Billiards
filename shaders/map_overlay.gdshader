shader_type canvas_item;
// 3D表示中に、2Dの台全体を画面にうっすら重ねる(マップ表示)。MapOverlay(SubViewportContainer)に使う。
// TEXTURE は 2Dの台だけを描いた透明背景の画像(MapViewport)。
// 2Dの色を補色(色相を180度回した色)にして、下の3D画面と見分けやすくする。
// クロス面はほぼ透明にして、レール・ボール・照準線などを浮かび上がらせる。

// クロス以外(レール・ボール・線)の不透明度。
uniform float overlay_alpha : hint_range(0.0, 1.0) = 0.6;
// クロス面の不透明度。
uniform float cloth_alpha : hint_range(0.0, 1.0) = 0.12;
// 補色を明るくする量(暗い3D画面の上でも読めるように)。
uniform float lift : hint_range(0.0, 1.0) = 0.5;
// 全体の濃さ(フェードイン/アウト用。ViewModeController が設定)。
uniform float fade : hint_range(0.0, 1.0) = 1.0;
// 2Dのクロスの色(table_renderer.gd の CLOTH_COLOR)。
uniform vec3 cloth_color = vec3(0.122, 0.420, 0.353);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float hi = max(max(c.r, c.g), c.b);
	float lo = min(min(c.r, c.g), c.b);
	// 明るさと鮮やかさを保ったまま色相を180度回す
	vec3 comp = vec3(hi + lo) - c.rgb;
	comp = mix(comp, vec3(1.0), lift);
	float cloth = 1.0 - smoothstep(0.03, 0.09, distance(c.rgb, cloth_color));
	COLOR = vec4(comp, mix(overlay_alpha, cloth_alpha, cloth) * c.a * fade);
}
