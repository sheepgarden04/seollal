// 화면 스타일 후처리 (autoload/graphics_style.gd 가 값을 넣는다)
// 3D 화면 위, HUD 아래에 깔린다. 자막·버튼은 영향받지 않는다.
shader_type canvas_item;

uniform sampler2D screen_lin : hint_screen_texture, filter_linear;
uniform sampler2D screen_near : hint_screen_texture, filter_nearest;

uniform float pixel_height = 0.0;     // 0이면 끔. 세로 해상도를 이만큼으로 낮춘다 (레트로)
uniform float color_levels = 0.0;     // 0이면 끔. 채널당 색 단계 수 + 디더링
uniform float aberration = 0.0;       // 색 번짐 (픽셀)
uniform float smear = 0.0;            // 가로 번짐 (비디오테이프)
uniform float grain = 0.0;            // 필름 노이즈
uniform float scanline = 0.0;         // 주사선
uniform float vignette = 0.0;         // 가장자리 어둡게
uniform float black_lift = 0.0;       // 검정이 뜨는 정도
uniform vec3 tint = vec3(1.0);
uniform vec3 shadow_tint = vec3(1.0); // 어두운 곳 색
uniform float shadow_tint_amount = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0 - 0.5;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 col;
	vec2 cell = FRAGCOORD.xy;
	if (pixel_height > 0.0) {
		vec2 res = vec2(pixel_height * px.y / px.x, pixel_height);
		cell = floor(uv * res);
		uv = (cell + 0.5) / res;
		col = texture(screen_near, uv).rgb;
	} else if (aberration > 0.0) {
		vec2 off = vec2(aberration * px.x, 0.0) * (0.5 + distance(uv, vec2(0.5)));
		col = vec3(texture(screen_lin, uv + off).r, texture(screen_lin, uv).g, texture(screen_lin, uv - off).b);
	} else {
		col = texture(screen_lin, uv).rgb;
	}
	if (smear > 0.0) {
		vec3 side = (texture(screen_lin, uv + vec2(2.5 * px.x, 0.0)).rgb + texture(screen_lin, uv - vec2(2.5 * px.x, 0.0)).rgb) * 0.5;
		col = mix(col, side, smear);
	}
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, col * shadow_tint, shadow_tint_amount * (1.0 - smoothstep(0.0, 0.5, luma)));
	col *= tint;
	col = col * (1.0 - black_lift) + black_lift;
	if (grain > 0.0) {
		col += (hash(FRAGCOORD.xy + fract(TIME * 7.13) * 311.0) - 0.5) * grain;
	}
	if (scanline > 0.0) {
		col *= 1.0 - scanline * mod(floor(FRAGCOORD.y * 0.5), 2.0);
	}
	if (vignette > 0.0) {
		float d = distance(SCREEN_UV, vec2(0.5));
		col *= 1.0 - vignette * smoothstep(0.3, 0.85, d);
	}
	if (color_levels > 0.0) {
		col = floor(clamp(col, 0.0, 1.0) * color_levels + 0.5 + bayer4(cell)) / color_levels;
	}
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
