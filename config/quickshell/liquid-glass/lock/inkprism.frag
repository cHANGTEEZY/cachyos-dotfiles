#version 440
// Colours the white "Not Apple" strokes: off-white ink with a prism band
// (ice blue, white, warm) at lightX, plus a moving glint at `sweep`.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float lightX;
    float sweep;
    vec4 ink;
};
layout(binding = 1) uniform sampler2D source;

vec3 prism(float d) {
    vec3 blue = vec3(0.494, 0.635, 1.0);
    vec3 warm = vec3(1.0, 0.702, 0.478);
    return d < 0.0 ? mix(vec3(1.0), blue, smoothstep(0.0, 0.6, -d))
                   : mix(vec3(1.0), warm, smoothstep(0.0, 0.6, d));
}

void main() {
    float a = texture(source, qt_TexCoord0).a;
    float x = qt_TexCoord0.x;
    float d = (x - lightX) / 0.1;
    vec3 col = mix(ink.rgb, prism(d), 1.0 - smoothstep(0.6, 1.0, abs(d)));
    if (sweep >= 0.0) {
        float g = (x - (-0.2 + 1.4 * sweep)) / 0.06;
        col = mix(col, prism(g), 1.0 - smoothstep(0.5, 1.0, abs(g)));
    }
    fragColor = vec4(col * a, a) * qt_Opacity;
}
