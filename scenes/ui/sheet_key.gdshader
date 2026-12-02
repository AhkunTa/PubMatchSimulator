shader_type canvas_item;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	if (texel.r > 0.48 && texel.b > 0.48 && texel.g < min(texel.r, texel.b) * 0.56) {
		discard;
	}
	COLOR = texel * tint;
}
