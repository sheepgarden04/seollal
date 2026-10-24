// 🟡 아이디어 (docs/ideas/grandpa_grin): 게임에는 아직 안 쓴다
// 미리보기용: 실제 눈처럼 (홍채 결, 홍채 둘레 어두운 띠, 노인성 각막환, 흰자 핏줄, 각막 굴절, 창문 모양 반사)
shader_type spatial;
render_mode specular_schlick_ggx, blend_mix, depth_draw_always, cull_back;

uniform vec2 size_cm = vec2(3.6, 1.9);   // 메쉬 크기 (보이는 틈보다 크다)
uniform vec2 open_cm = vec2(2.8, 0.95);  // 보이는 눈 틈 (아몬드)
uniform float soft_cm = 0.18;            // 피부로 녹아드는 폭
uniform vec2 look = vec2(0.0);
uniform float iris_cm = 0.6;
uniform float pupil_cm = 0.2;
uniform float local_side = 1.0;
uniform float smile = 0.0;
uniform float smile_w = 4.6;   // 반달 눈 길이 (cm)   // 1이면 반달 눈 (아래 눈꺼풀이 밀려 올라와 ∩ 모양)   // 왼눈 -1, 오른눈 +1 (눈꼬리 방향)

varying vec2 local;
varying vec3 vnormal_local;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }

void vertex() {
	local = VERTEX.xy;
	// 반달로 휜 눈이 눈두덩 피부에 가리지 않게 카메라 쪽으로 당겨 그린다
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz += normalize(-vp.xyz) * 0.006;
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	vec2 p = local * size_cm;   // cm
	// 각막 굴절: 보는 방향에 따라 홍채가 안쪽으로 살짝 밀려 보인다
	vec3 vdir = normalize((inverse(mat3(MODEL_MATRIX)) * (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz));
	vec2 q = p - look + vdir.xy * 0.08;
	float d = length(q);
	float ang = atan(q.y, q.x);
	float r = d / iris_cm;   // 0 동공 중심 → 1 홍채 끝

	// 흰자: 누르스름한 흰색, 구석은 붉고 어둡게, 가는 핏줄
	float edge = length(local * 2.0);
	vec3 sclera = vec3(0.70, 0.64, 0.57);
	float veins = smoothstep(0.58, 0.66, fbm(vec2(ang * 6.0, d * 3.0) + 13.0)) * smoothstep(0.35, 0.95, edge);
	sclera = mix(sclera, vec3(0.62, 0.22, 0.2), veins * 0.8);
	sclera = mix(sclera, vec3(0.7, 0.45, 0.4), smoothstep(0.55, 1.0, edge) * 0.5);
	sclera *= 1.0 - 0.5 * smoothstep(0.5, 1.0, edge);

	// 홍채: 동공 쪽은 호박색, 바깥은 짙은 갈색. 방사형 섬유 + 구멍(움) + 동공 둘레 고리
	float fib = fbm(vec2(ang * 18.0, r * 2.5)) * 0.6 + fbm(vec2(ang * 47.0, r * 6.0)) * 0.4;
	vec3 inner = vec3(0.32, 0.18, 0.08);
	vec3 outer = vec3(0.09, 0.05, 0.03);
	vec3 iris = mix(inner, outer, smoothstep(0.35, 0.9, r));
	iris *= 0.4 + 1.2 * fib * fib;
	float collar = smoothstep(0.04, 0.0, abs(r - 0.5 - 0.04 * sin(ang * 9.0)));
	iris = mix(iris, inner * 1.5, collar * 0.6);
	float crypt = smoothstep(0.72, 0.8, fbm(vec2(ang * 9.0, r * 4.0) + 5.0)) * step(0.45, r) * step(r, 0.85);
	iris *= 1.0 - crypt * 0.55;
	iris *= 1.0 - 0.75 * smoothstep(0.82, 1.0, r);   // 바깥 어두운 띠
	// 노인성 각막환: 홍채 끝의 흐린 회백색 고리
	float arcus = smoothstep(0.86, 0.95, r) * smoothstep(1.06, 0.97, r);
	iris = mix(iris, vec3(0.55, 0.55, 0.55), arcus * 0.45);

	float in_iris = smoothstep(1.0, 0.97, r);
	vec3 c = mix(sclera, iris, in_iris);
	// 동공: 살짝 울퉁불퉁한 가장자리
	float pr = pupil_cm / iris_cm * (1.0 + 0.03 * sin(ang * 7.0));
	c = mix(c, vec3(0.005), smoothstep(pr + 0.02, pr - 0.01, r));

	// 눈꺼풀 그늘: 위가 더 짙다
	float top = smoothstep(0.15, 0.5, local.y);
	float bot = smoothstep(-0.32, -0.5, local.y);
	c *= 1.0 - 0.15 * top - 0.1 * bot;
	// 아래 눈꺼풀 물기
	float wet = 0.0;
	// 창문 모양 반사 (위쪽 왼편)
	vec2 g = q - vec2(-0.18, 0.16);
	float window = step(abs(g.x), 0.08) * step(abs(g.y), 0.06);
	window *= 1.0 - step(abs(g.x), 0.008) * 0.8;   // 창살
	float tiny = smoothstep(0.03, 0.0, length(q - vec2(0.17, -0.12)));
	c = mix(c, vec3(1.0), clamp(window * 0.9 + tiny * 0.6 + wet * 0.4, 0.0, 1.0));

	// 아몬드 모양 눈 틈: 위 눈꺼풀은 둥글고 높게, 아래는 납작하게. 바깥 눈꼬리가 살짝 올라간다
	float xn = clamp(p.x / (open_cm.x * 0.5), -1.0, 1.0);
	float tilt = 0.08 * xn * sign(local_side);
	float upper = open_cm.y * 0.62 * pow(1.0 - xn * xn, 0.65) + tilt;
	// 반달 눈: 눈꼬리가 아래로 처지며 길게 휘어진 ∩
	float xs = clamp(p.x / (smile_w * 0.5), -1.0, 1.0);
	float upper_s = 1.35 * (1.0 - xs * xs) - 0.5 + tilt;
	float lower_s = upper_s - (0.55 * pow(1.0 - xs * xs, 0.55) + 0.04);
	upper = mix(upper, upper_s, smile);
	float lower_n = -open_cm.y * 0.38 * pow(1.0 - xn * xn, 0.9) + tilt;
	float lower = mix(lower_n, lower_s, smile);
	xn = mix(xn, xs, smile);
	float inside = min(upper - p.y, p.y - lower);   // cm, 안쪽이 +
	inside = abs(p.x) > mix(open_cm.x, smile_w, smile) * 0.5 ? -1.0 : inside;
	float alpha = smoothstep(-soft_cm * 0.3, soft_cm, inside);
	// 눈꺼풀 선(속눈썹 그늘): 위는 짙고 두껍게, 아래는 옅게
	float near_up = smoothstep(0.16, 0.0, upper - p.y);
	float near_lo = smoothstep(0.08, 0.0, p.y - lower);
	c *= 1.0 - mix(0.75, 0.3, smile) * near_up - 0.3 * near_lo;
	c = mix(c, vec3(0.06, 0.04, 0.035), smoothstep(0.06, 0.0, upper - p.y) * 0.8);
	// 위 눈꺼풀이 드리우는 그림자 (홍채 위쪽이 가려져 어둡다)
	c *= 1.0 - mix(0.45, 0.15, smile) * smoothstep(0.45, 0.0, upper - p.y);
	// 안쪽 눈구석의 붉은 살 (눈물언덕)
	float car = smoothstep(0.35, 0.0, abs(p.x + local_side * open_cm.x * 0.44)) * smoothstep(0.0, 0.1, inside);
	c = mix(c, vec3(0.45, 0.2, 0.18), car * 0.8);
	// 흰자 전체를 가장자리로 갈수록 어둡게 (눈알이 둥글게 보이게)
	c *= 0.55 + 0.45 * smoothstep(0.0, 0.35, inside);
	ALPHA = alpha;
	ALBEDO = c;
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
	EMISSION = c * 0.1;
}
