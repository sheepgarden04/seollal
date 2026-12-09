// 🟡 아이디어 (docs/ideas/grandpa_grin): 게임에는 아직 안 쓴다
// 🟡 불쾌한 골짜기 인물 (A: PS1 + C: 사진 얼굴 인형)
// 몸: 꼭짓점이 화면 격자에 붙어 덜덜 떨리고(PS1), 텍스처는 저해상도·적은 색으로 뭉갠다.
// 얼굴(머리 뼈 근처): 떨리지 않고 원래 사진 텍스처 그대로 선명하다 — 인형에 영정사진을 붙인 것처럼 경계가 딱 끊긴다.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D tex_sharp : source_color, filter_linear_mipmap;
uniform sampler2D tex_block : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 face_tint : source_color = vec4(1.0);
uniform float snap_res = 110.0;      // 세로 격자 수 (작을수록 더 떨린다)
uniform float body_lod = 2.2;        // 몸 텍스처를 이만큼 낮은 밉맵으로 (클수록 뭉개진다)
uniform float color_levels = 10.0;   // 몸 색 단계
uniform float face_radius = 0.15;    // m
instance uniform vec3 face_center = vec3(0.0, -100.0, 0.0);
// 미리보기: 씨익 웃기 (입 주변 피부를 끌어올린다)
uniform float grin = 0.0;
uniform vec3 mouth_c = vec3(0.0, -100.0, 0.0);
uniform vec3 mouth_r = vec3(1.0, 0.0, 0.0);
uniform vec3 mouth_u = vec3(0.0, 1.0, 0.0);
uniform vec3 mouth_f = vec3(0.0, 0.0, 1.0);
uniform vec3 eye_l = vec3(0.0, -100.0, 0.0);
uniform vec3 eye_r = vec3(0.0, -100.0, 0.0);

varying float face;
varying vec2 muv;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = distance(wp, face_center) < face_radius ? 1.0 : 0.0;
	if (grin > 0.0) {
		vec3 rel = wp - mouth_c;
		float u = dot(rel, mouth_r);
		float v = dot(rel, mouth_u);
		float fz = dot(rel, mouth_f);
		muv = vec2(u, v);
		float w = exp(-(u * u + v * v * 1.0) / (0.05 * 0.05)) * step(-0.03, fz);
		float side = clamp(abs(u) / 0.04, 0.0, 1.3);
		vec3 d = mouth_u * (0.042 * pow(side, 2.6) * (1.0 + 0.3 * sign(u))) + mouth_r * (0.007 * u / 0.03);
		float cheek = exp(-((abs(u) - 0.038) * (abs(u) - 0.038) + (v - 0.03) * (v - 0.03)) / (0.018 * 0.018));
		d += mouth_f * 0.007 * cheek + mouth_u * 0.008 * cheek;
		wp += d * w * grin + (mouth_f * 0.007 * cheek + mouth_u * 0.008 * cheek) * grin * (1.0 - w);
		// 볼이 밀려 올라와 원래 눈 아래쪽을 덮는다 (반달 눈)
		for (int k = 0; k < 2; k++) {
			vec3 e = k == 0 ? eye_l : eye_r;
			vec3 re = wp - e;
			float eu = dot(re, mouth_r);
			float ev = dot(re, mouth_u) + 0.008;
			float we = exp(-(eu * eu / (0.022 * 0.022) + ev * ev / (0.011 * 0.011)));
			wp += (mouth_u * 0.007 + mouth_f * 0.003) * we * grin;
		}
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (face < 0.5 && snap_res > 0.0 && clip.w > 0.0) {
		vec2 grid = vec2(snap_res * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, snap_res) * 0.5;
		vec2 ndc = clip.xy / clip.w;
		ndc = floor(ndc * grid + 0.5) / grid;
		clip.xy = ndc * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	vec3 c;
	if (face > 0.5) {
		c = texture(tex_sharp, UV).rgb * face_tint.rgb;
	} else {
		c = textureLod(tex_block, UV, body_lod).rgb;   // UV를 격자로 자르면 아틀라스 이음매 색이 튀어서 밉맵을 쓴다
		c = floor(c * color_levels + 0.5) / color_levels;
		c *= tint.rgb;
	}
	// 팔자주름: 찢어진 입꼬리를 따라 깊게 패인 골
	if (grin > 0.0 && face > 0.5) {
		float x = clamp(muv.x / 0.056, -1.2, 1.2);
		float lift = 0.046 * grin * pow(abs(x), 2.6) * (1.0 + 0.3 * sign(muv.x));
		float fold_v = 0.004 + lift + 0.007;
		float fd = abs(muv.y - fold_v) * step(abs(muv.x), 0.06) * 1.0 + step(0.06, abs(muv.x)) * 1.0;
		float crease = exp(-fd * fd / (0.0016 * 0.0016)) * smoothstep(0.012, 0.03, abs(muv.x));
		c *= 1.0 - 0.6 * crease * grin;
		float chin = exp(-pow(muv.y + 0.022, 2.0) / (0.002 * 0.002)) * exp(-muv.x * muv.x / (0.03 * 0.03));
		c *= 1.0 - 0.35 * chin * grin;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
