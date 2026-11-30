#version 440
// Refraction through a rounded glass shape.
//
// Full mode (rimOnly = 0), for a source that is never drawn over by this
// shape (the wallpaper, a backdrop image): near the rim the image is pulled
// in from just outside the edge with colour dispersion, and the centre is
// slightly magnified and faintly visible.
//
// Rim-only mode (rimOnly = 1), for a live capture of the screen, which
// contains this shape's own last frame: every sample is taken from outside
// the shape, so it can never read its own pixels, and the centre is left to
// the frosted glass.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // the shape, px
    vec2 itemPos;      // its top-left on the screen, px
    vec2 screenSize;   // px; the source texture covers the screen
    float radius;
    float rim;         // depth of the bending band, px
    float strength;    // 0..1
    float rimOnly;
};
layout(binding = 1) uniform sampler2D src;

float sdRound(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 px = qt_TexCoord0 * itemSize;
    vec2 c = itemSize * 0.5;
    vec2 p = px - c;
    float r = min(radius, min(c.x, c.y));
    float d = sdRound(p, c, r);                  // < 0 inside
    if (d > 0.5 || (rimOnly > 0.5 && d < -rim)) { fragColor = vec4(0.0); return; }

    vec2 n = normalize(vec2(sdRound(p + vec2(1, 0), c, r) - sdRound(p - vec2(1, 0), c, r),
                            sdRound(p + vec2(0, 1), c, r) - sdRound(p - vec2(0, 1), c, r)) + 1e-6);
    float t = clamp(1.0 + d / rim, 0.0, 1.0);    // 1 at the edge, 0 deeper than `rim`
    float bend = t * t * t;

    vec2 at;
    if (rimOnly > 0.5)
        at = px + n * (-d + 2.0 + bend * rim * 1.3);              // always outside
    else
        at = c + p * (1.0 - 0.05 * strength) + n * bend * rim * 1.4 * strength;
    vec2 ca = n * bend * 3.0 * strength;
    vec2 s = itemPos + at;
    vec3 col = vec3(texture(src, (s + ca) / screenSize).r,
                    texture(src, s / screenSize).g,
                    texture(src, (s - ca) / screenSize).b);

    float base = rimOnly > 0.5 ? 0.0 : 0.12;
    float a = (base + (rimOnly > 0.5 ? 0.85 : 0.78) * bend) * strength * clamp(0.5 - d, 0.0, 1.0);
    fragColor = vec4(col * a, a) * qt_Opacity;
}
