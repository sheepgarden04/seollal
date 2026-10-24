// 🟡 아이디어 (docs/ideas/grandpa_grin): 게임에는 아직 안 쓴다
// 미리보기: 씨익 웃는 입 (얼굴 곡면을 따라 휜 막). UV = 입 중심 기준 (u, v) m
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
uniform float grin = 1.0;

float hash(float x) { return fract(sin(x * 91.7) * 43758.5); }

void vertex() {
	// 입술 피부에 가리지 않게 카메라 쪽으로 6mm 당겨서 그린다 (모양은 그대로)
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz += normalize(-vp.xyz) * 0.006;
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float half_w = mix(0.024, 0.056, grin);   // 입이 귀 쪽으로 찢어진다
	float x = clamp(u / half_w, -1.0, 1.0);
	float lift = 0.046 * grin * pow(abs(x), 2.6) * (1.0 + 0.3 * sign(u));   // 한쪽이 더 올라간다
	float up = 0.003 + lift + 0.001 * grin;
	float lo = up - (0.017 * grin * (1.0 - pow(abs(x), 1.6)) + 0.006 * grin);
	float inside = min(up - v, v - lo);
	// 입꼬리 끝을 둥글게 (뾰족하지 않게): 끝은 반원으로 막는다
	float r_end = 0.003 * grin;
	float ux = abs(u);
	if (ux > half_w - r_end) {
		float xe = clamp((half_w - r_end) / half_w, 0.0, 1.0) * sign(u);
		float lift_e = 0.046 * grin * pow(abs(xe), 2.6) * (1.0 + 0.3 * sign(u));
		float up_e = 0.003 + lift_e + 0.001 * grin;
		float lo_e = up_e - (0.017 * grin * (1.0 - pow(abs(xe), 1.6)) + 0.006 * grin);
		vec2 cen = vec2(half_w - r_end, (up_e + lo_e) * 0.5);
		float rr = (up_e - lo_e) * 0.5;
		inside = rr - length(vec2(ux, v) - cen);
	}
	// 입술: 틈 바깥 1.5mm는 어두운 붉은색
	float lip = smoothstep(-0.0018, -0.0002, inside) * (1.0 - step(0.0, inside));
	vec3 c = vec3(0.42, 0.2, 0.17);
	float a = lip * 0.6;
	if (inside > 0.0) {
		vec3 mouth = vec3(0.03, 0.012, 0.012);
		// 윗니: 위쪽 띠. 이 사이가 벌어지고 누렇다, 몇 개는 비었다
		float t_h = 0.0085;
		float fromtop = up - v;
		float tooth_w = 0.0031;   // 이가 너무 많고 촘촘하다
		float idx = floor((u + 0.1) / tooth_w);
		float fx = fract((u + 0.1) / tooth_w);
		float gap = smoothstep(0.0, 0.05, fx) * smoothstep(1.0, 0.95, fx);
		float missing = step(0.9, hash(idx));
		float len = t_h * (0.75 + 0.35 * hash(idx + 3.0));
		float tooth = step(fromtop, len + 0.0017) * step(0.0022, fromtop) * gap * (1.0 - missing);
		vec3 tc = mix(vec3(0.62, 0.46, 0.2), vec3(0.36, 0.24, 0.09), hash(idx + 7.0) * 0.6 + smoothstep(0.0, len, fromtop) * 0.3);
		tc *= 1.0 - 0.6 * smoothstep(0.6, 1.0, abs(x));   // 입꼬리 쪽은 어둡다
		vec3 gum = vec3(0.45, 0.16, 0.16);
		c = mouth * (0.6 + 0.4 * smoothstep(0.0, 0.004, fromtop));
		// 이빨 없이 새까만 입속
		// 아랫니 끝이 살짝
		float fromlo = v - lo;
		float lt = step(fromlo, 0.0045) * gap * step(abs(x), 0.6) * (1.0 - step(0.8, hash(idx + 11.0)));

		a = smoothstep(0.0, 0.0006, inside);
	}
	ALBEDO = c;
	ALPHA = a * step(0.02, grin);
	ROUGHNESS = 0.7;
	SPECULAR = 0.15;
	EMISSION = c * 0.4;
}
