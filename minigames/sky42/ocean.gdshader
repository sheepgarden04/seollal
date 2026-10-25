// 바다: 두 장의 물결 노멀맵을 서로 다른 방향으로 흘린다.
// 위에서 수직으로 보는 직교 카메라라 진짜 햇빛 반사는 화면 한쪽에만 몰려 하얗게 번진다.
// 그래서 반사광은 끄고, 물결 기울기로 반짝임(EMISSION)을 직접 만든다. 그림자는 그대로 받는다.
// scroll은 main의 화면 스크롤(월드 단위)이라, 섬과 같은 속도로 바다 무늬도 흘러간다.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 deep_color : source_color = vec3(0.11, 0.2, 0.25);
uniform vec3 crest_color : source_color = vec3(0.26, 0.38, 0.42);
uniform sampler2D wave_a : hint_normal;
uniform sampler2D wave_b : hint_normal;
uniform sampler2D foam_noise;
uniform float scroll = 0.0;
uniform float tiling = 0.04;
uniform vec3 glint_dir = vec3(0.35, 0.25, 1.0);

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = vec2(wp.x, wp.z - scroll) * tiling;
	vec3 na = texture(wave_a, p + vec2(TIME * 0.012, TIME * 0.02)).rgb;
	vec3 nb = texture(wave_b, p * 1.9 + vec2(-TIME * 0.018, TIME * 0.011)).rgb;
	vec3 nm = normalize(mix(na, nb, 0.5));
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 0.8;
	vec3 n = normalize(nm * 2.0 - 1.0);
	float crest = smoothstep(0.62, 0.8, texture(foam_noise, p * 2.3 + vec2(0.0, TIME * 0.01)).r);
	vec3 col = mix(deep_color, crest_color, crest * 0.5);
	// 폭풍 바다의 흰 파도 거품: 물결이 가파른 곳
	float steep = 1.0 - n.z;
	float foam = smoothstep(0.18, 0.34, steep) * smoothstep(0.45, 0.75, texture(foam_noise, p * 4.0 - vec2(TIME * 0.02, 0.0)).r);
	col = mix(col, vec3(0.82, 0.87, 0.9), foam * 0.85);
	col *= 0.92 + n.x * 0.55 + n.y * 0.35;   // 물결의 굴곡
	ALBEDO = col;
	float glint = pow(clamp(dot(n, normalize(glint_dir)), 0.0, 1.0), 48.0);
	EMISSION = vec3(0.7, 0.8, 0.9) * glint * 0.5;
	ROUGHNESS = 1.0;
}
