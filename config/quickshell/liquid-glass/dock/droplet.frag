#version 440
// Water-droplet light for the dock capsule. It shares the light of the
// capsule's chrome edge (same `angle`, which follows the pointer), so the
// whole drop is lit by one light, the way a real drop is:
//   - entry: a thin highlight just inside the rim, on the side facing the
//     light, with a slight prism split (red outward, blue inward)
//   - exit: the drop bends that light and focuses it on the opposite inner
//     edge as a soft caustic, warm with a blue fringe
//   - lens: a gentle darkening toward the edge
// Everything hugs the real outline; nothing is static.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float radius;
    float angle;      // light direction, radians, 0 = up, clockwise (as ChromeEdge)
    float strength;   // overall amount; rises on hover
};

const float PI = 3.14159265;
float wrapDelta(float a, float b) { return abs(mod(a - b + PI, 2.0 * PI) - PI); }
float lobe(float a, float centre, float width) { return exp(-pow(wrapDelta(a, centre) / width, 2.0)); }
float ring(float depth, float at, float width) { return exp(-pow((depth - at) / width, 2.0)); }

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec2 h = itemSize * 0.5;
    vec2 v = p - h;
    float r = min(radius, min(h.x, h.y));
    vec2 q = abs(v) - (h - r);
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;   // < 0 inside
    if (d > 0.5) { fragColor = vec4(0.0); return; }
    float inside = 1.0 - smoothstep(-0.5, 0.5, d);
    float depth = -d;
    float scale = min(h.y, 24.0) / 24.0;    // 1 at capsule height, less if thinner

    // Same size-normalised angle as the chrome edge, so lobes line up.
    float ang = atan(v.x / h.x, -v.y / h.y);
    float near = lobe(ang, angle, 0.55);
    float far  = lobe(ang, angle + PI, 0.7);

    // Entry highlight: thin, just inside the rim, prism-split.
    vec3 entry = vec3(ring(depth, 1.4 * scale, 0.8 * scale),
                      ring(depth, 1.8 * scale, 0.8 * scale),
                      ring(depth, 2.2 * scale, 0.8 * scale)) * near * 0.5;

    // Exit caustic on the far side: warm core, blue fringe further in.
    vec3 exitLight = vec3(1.0, 0.82, 0.58) * ring(depth, 3.2 * scale, 1.5 * scale) * 0.32
                   + vec3(0.5, 0.66, 1.0)  * ring(depth, 5.6 * scale, 1.6 * scale) * 0.18;
    exitLight *= far;

    vec3 light = entry + exitLight;
    float la = clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0);

    // Lens: gentle, wide darkening toward the edge.
    float dark = 0.12 * exp(-depth / (14.0 * scale)) * (1.0 - la);

    fragColor = (vec4(light, la) + vec4(0.0, 0.0, 0.0, dark)) * inside * strength * qt_Opacity;
}
