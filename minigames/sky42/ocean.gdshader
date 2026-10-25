// 폭풍 바다.
// - 큰 너울: 꼭짓점을 게르스트너 파도 3개로 실제로 출렁이게 하고 법선을 계산해 빛이 굴곡을 드러낸다.
// - 잔물결: 노멀맵 두 장을 서로 다른 방향으로 흘린다.
// - 흰 파도: 너울 꼭대기에서 부서지고, 바람 방향으로 거품 줄이 길게 끌린다.
// 위에서 수직으로 보는 직교 카메라라 진짜 반사광은 화면 한쪽에 몰려 번지므로 끄고, 반짝임은 직접 만든다.
// scroll은 main의 화면 스크롤(월드 단위)이라, 섬과 같은 속도로 바다도 흘러간다.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 deep_color : source_color = vec3(0.055, 0.08, 0.09);
uniform vec3 mid_color : source_color = vec3(0.11, 0.15, 0.16);
uniform vec3 crest_color : source_color = vec3(0.21, 0.26, 0.27);
uniform vec3 foam_color : source_color = vec3(0.68, 0.72, 0.73);
uniform sampler2D wave_a : hint_normal;
uniform sampler2D wave_b : hint_normal;
uniform sampler2D foam_noise;
uniform float scroll = 0.0;
uniform float tiling = 0.05;
uniform vec2 wind = vec2(0.35, 1.0);

varying float wave_h;
varying vec2 wpos;

// 게르스트너 파도 하나: 위치 변위를 돌려주고 접선·종법선에 기울기를 더한다
vec3 gerstner(vec2 p, vec2 dir, float amp, float len, float speed, float steep, inout vec3 tangent, inout vec3 binormal) {
	float k = 6.2831 / len;
	vec2 d = normalize(dir);
	float f = k * (dot(d, p) - speed * TIME);
	float a = steep / k;
	tangent += vec3(-d.x * d.x * steep * sin(f), d.x * amp * k * cos(f), -d.x * d.y * steep * sin(f));
	binormal += vec3(-d.x * d.y * steep * sin(f), d.y * amp * k * cos(f), -d.y * d.y * steep * sin(f));
	return vec3(d.x * a * cos(f), amp * sin(f), d.y * a * cos(f));
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = vec2(w.x, w.z - scroll);
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec3 off = vec3(0.0);
	off += gerstner(p, vec2(0.3, 1.0), 0.2, 7.0, 1.3, 0.34, t, b);
	off += gerstner(p, vec2(-0.6, 0.8), 0.14, 4.4, 1.0, 0.3, t, b);
	off += gerstner(p, vec2(0.9, 0.4), 0.08, 2.6, 0.8, 0.26, t, b);
	off += gerstner(p, vec2(-0.2, -1.0), 0.05, 1.7, 0.7, 0.2, t, b);
	VERTEX += off;
	NORMAL = normalize(cross(b, t));
	wave_h = off.y;
	wpos = p;
}

void fragment() {
	vec2 p = wpos * tiling;
	vec3 na = texture(wave_a, p * 2.0 + vec2(TIME * 0.014, TIME * 0.024)).rgb;
	vec3 nb = texture(wave_b, p * 3.7 + vec2(-TIME * 0.02, TIME * 0.012)).rgb;
	vec3 nm = normalize(mix(na, nb, 0.5));
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.0;
	vec3 n = normalize(nm * 2.0 - 1.0);
	float h = wave_h;
	vec3 col = mix(deep_color, mid_color, smoothstep(-0.3, 0.05, h));
	col = mix(col, crest_color, smoothstep(0.1, 0.36, h));
	col *= 0.9 + n.x * 0.3 + n.y * 0.2;
	// 바람 방향으로 늘린 거품 줄
	vec2 wd = normalize(wind);
	vec2 sp = vec2(dot(p, vec2(wd.y, -wd.x)) * 6.0, dot(p, wd) * 1.4 - TIME * 0.03);
	float streak = smoothstep(0.64, 0.82, texture(foam_noise, sp).r);
	// 너울 꼭대기에서 부서지는 흰 파도
	float cap_noise = texture(foam_noise, p * 3.0 + vec2(TIME * 0.02, -TIME * 0.015)).r;
	float caps = smoothstep(0.3, 0.46, h + cap_noise * 0.22 - 0.06) * smoothstep(0.45, 0.7, cap_noise);
	float foam = clamp(caps * 0.75 + streak * 0.28 * smoothstep(-0.05, 0.25, h), 0.0, 0.8);
	col = mix(col, foam_color, foam);
	ALBEDO = col;
	float glint = pow(clamp(dot(n, normalize(vec3(0.3, 0.2, 1.0))), 0.0, 1.0), 64.0) * (1.0 - foam);
	EMISSION = vec3(0.55, 0.62, 0.66) * glint * 0.3;
	ROUGHNESS = 1.0;
}
