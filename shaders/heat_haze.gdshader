shader_type canvas_item;
// 0.2.128: heat haze: the shimmer over hot ground in the middle of the day, in the band just below the horizon where
// you look along the ground (and over the sea's far edge), fading out above the horizon and toward your feet.
// A screen read of the finished frame (water and all), pushed about by a rising, wobbling noise.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float strength = 0.0;           // 0 off .. 1 a hot still day
uniform float horizon = 0.5;            // where the horizon is on the screen (0 top, 1 bottom)
uniform float band = 0.12;              // how far below the horizon it reaches
void fragment() {
	vec2 uv = SCREEN_UV;
	float below = uv.y - horizon;
	float k = smoothstep(-0.008, 0.006, below) * (1.0 - smoothstep(band * 0.35, band, below)) * strength;
	if (k <= 0.0005) {
		COLOR = texture(screen_tex, uv);
	} else {
		vec2 n1 = texture(noise_tex, uv * vec2(7.0, 2.5) + vec2(0.0, TIME * 0.22)).rg - 0.5;
		vec2 n2 = texture(noise_tex, uv * vec2(17.0, 6.0) + vec2(TIME * 0.05, TIME * 0.5)).rg - 0.5;
		vec2 off = (n1 * 0.7 + n2 * 0.3) * vec2(0.0018, 0.0042) * k;
		COLOR = texture(screen_tex, uv + off);
	}
}
