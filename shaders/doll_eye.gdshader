// 🟡 인형 얼굴에 박힌 진짜 같은 눈 (할아버지). 몸은 뭉개져 있는데 눈만 사진보다 선명하다.
// 납작한 타원 위에 흰자·홍채·동공을 그린다. look이 홍채를 그쪽으로 옮긴다 (카메라를 따라본다).
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec2 size_cm = vec2(1.5, 0.62);   // 보이는 눈 틈 크기
uniform vec2 look = vec2(0.0);            // 홍채 위치 (cm, 눈 기준)
uniform float iris_cm = 0.42;
uniform float pupil_cm = 0.17;
uniform vec4 iris_color : source_color = vec4(0.2, 0.12, 0.07, 1.0);
uniform vec4 sclera_color : source_color = vec4(0.86, 0.84, 0.78, 1.0);

varying vec2 local;

void vertex() {
	local = VERTEX.xy;   // 구(반지름 0.5)를 납작하게 눌렀으므로 -0.5..0.5
}

void fragment() {
	vec2 p = local * size_cm;   // cm
	vec2 q = p - look;
	float d = length(q);
	float edge = length(local * 2.0);               // 0 가운데 → 1 가장자리
	vec3 c = sclera_color.rgb * (1.0 - 0.55 * smoothstep(0.45, 1.0, edge));   // 구석은 어둡게
	float ring = smoothstep(iris_cm, iris_cm - 0.025, d);
	vec3 iris = iris_color.rgb * (0.7 + 0.5 * sin(atan(q.y, q.x) * 40.0) * 0.15 + 0.3 * smoothstep(iris_cm, 0.0, d));
	iris *= 1.0 - 0.6 * smoothstep(iris_cm * 0.75, iris_cm, d);   // 홍채 테두리 짙게
	c = mix(c, iris, ring);
	c = mix(c, vec3(0.01), smoothstep(pupil_cm, pupil_cm - 0.02, d));
	// 젖은 눈의 고정 반사점 (사진처럼)
	float glint = smoothstep(0.075, 0.04, length(q - vec2(-0.12, 0.11)));
	c = mix(c, vec3(1.0), glint);
	c *= 1.0 - 0.5 * smoothstep(0.2, 0.0, 0.5 - abs(local.y));   // 위아래 눈꺼풀 그늘
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.9;
	EMISSION = c * 0.12;   // 어두운 곳에서도 눈은 보인다
}
