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

varying float face;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = distance(wp, face_center) < face_radius ? 1.0 : 0.0;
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
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
