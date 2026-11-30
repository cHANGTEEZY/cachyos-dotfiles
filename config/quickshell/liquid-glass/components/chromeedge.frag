#version 440
// Chrome edge light, ported from the approved web mockup (liquid-editorial)
// so the desktop matches it: a thin rim lit by a light from one direction,
// coloured along the edge like a prism (blue, white core, warm), a blurred
// bloom of the same rim, a faint echo on the far side, and at the corner the
// light faces, soft bands running parallel to the curved edge (white, blue,
// warm, violet) so the pane reads as thick, domed glass. Shared by ChromeEdge
// (shell controls) and EdgeLight (app windows).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // this item, px
    vec2 rectPos;      // the lit rect's top-left inside the item, px
    vec2 rectSize;     // the lit rect's size, px
    vec4 radii;        // corner radii: top-left, top-right, bottom-right, bottom-left
    float edgeOffset;  // centre of the 1.5px rim relative to the edge (< 0 inside)
    float bandScale;   // depth of the corner bands (1 = windows, ~0.45 = controls)
    float angle;       // light direction, radians: 0 = up, clockwise
    float intensity;
    float echo;        // far-side reflection, 1 = as in the mockup, 0 = none
    float bloomOut;    // how much the bloom spills outside the edge (0 = none);
                       // off in light mode, where it would read as a white halo
    vec4 occ0;         // up to four rects stacked above this one
    vec4 occ1;         // (x, y, w, h in item px; w = 0 means unused)
    vec4 occ2;
    vec4 occ3;
};

const float PI = 3.14159265;

bool inside(vec2 p, vec4 r) {
    return r.z > 0.0 && p.x >= r.x && p.y >= r.y && p.x <= r.x + r.z && p.y <= r.y + r.w;
}

// The mockup's conic gradient, as premultiplied colour by angle (degrees
// from the light direction). Linear between stops, like CSS.
vec3 lerpStop(float t, float a, float b, vec4 ca, vec4 cb) {
    float k = clamp((t - a) / (b - a), 0.0, 1.0);
    vec4 c = mix(ca, cb, k);
    return c.rgb * c.a;
}
vec3 streak(float t) {   // t in [-180, 180)
    const vec4 Z  = vec4(0.0);
    const vec4 B0 = vec4(0.27, 0.47, 1.0, 0.0);
    const vec4 B1 = vec4(0.27, 0.47, 1.0, 0.95);
    const vec4 B2 = vec4(0.63, 0.78, 1.0, 1.0);
    const vec4 W  = vec4(1.0, 1.0, 1.0, 1.0);
    const vec4 Y  = vec4(1.0, 0.93, 0.78, 1.0);
    const vec4 O1 = vec4(1.0, 0.63, 0.31, 0.95);
    const vec4 O0 = vec4(1.0, 0.47, 0.24, 0.0);
    if (t < -16.0) return vec3(0.0);
    if (t < -9.0)  return lerpStop(t, -16.0, -9.0, B0, B1);
    if (t < -5.0)  return lerpStop(t, -9.0, -5.0, B1, B2);
    if (t < -2.0)  return lerpStop(t, -5.0, -2.0, B2, W);
    if (t <  1.0)  return W.rgb;
    if (t <  4.0)  return lerpStop(t, 1.0, 4.0, W, Y);
    if (t <  8.0)  return lerpStop(t, 4.0, 8.0, Y, O1);
    if (t < 16.0)  return lerpStop(t, 8.0, 16.0, O1, O0);
    return vec3(0.0);
}
vec3 echoStreak(float t) {   // t in [0, 360)
    const vec4 Z  = vec4(0.43, 0.59, 1.0, 0.0);
    const vec4 B  = vec4(0.43, 0.59, 1.0, 0.55);
    const vec4 W  = vec4(1.0, 1.0, 1.0, 0.8);
    const vec4 O  = vec4(1.0, 0.71, 0.43, 0.55);
    const vec4 OZ = vec4(1.0, 0.71, 0.43, 0.0);
    if (t < 152.0 || t > 198.0) return vec3(0.0);
    if (t < 170.0) return lerpStop(t, 152.0, 170.0, Z, B);
    if (t < 175.0) return lerpStop(t, 170.0, 175.0, B, W);
    if (t < 180.0) return lerpStop(t, 175.0, 180.0, W, O);
    return lerpStop(t, 180.0, 198.0, O, OZ);
}
vec3 rimColour(float angDeg) {
    float t = mod(angDeg - degrees(angle) + 180.0, 360.0) - 180.0;
    return streak(t) + echo * echoStreak(mod(t, 360.0));
}

// Colour of the light inside the glass at relative depth u (0 at the edge,
// 1 at the deepest point): white at the rim, cooling through blue and
// violet, then warming out. One continuous ramp, no bands.
vec3 spectrum(float u) {
    vec3 c = mix(vec3(1.0), vec3(0.49, 0.65, 1.0), smoothstep(0.0, 0.35, u));
    c = mix(c, vec3(0.62, 0.5, 1.0), smoothstep(0.3, 0.65, u));
    return mix(c, vec3(1.0, 0.68, 0.42), smoothstep(0.6, 1.0, u));
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    if (inside(p, occ0) || inside(p, occ1) || inside(p, occ2) || inside(p, occ3)) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 h = rectSize * 0.5;
    vec2 v = p - (rectPos + h);
    // This pixel's corner radius (y grows downward).
    float r = v.x < 0.0 ? (v.y < 0.0 ? radii.x : radii.w) : (v.y < 0.0 ? radii.y : radii.z);
    r = min(r, min(h.x, h.y));
    vec2 q = abs(v) - (h - r);
    // Signed distance to the rounded edge: < 0 inside, > 0 outside.
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    float k = bandScale;
    float depth = 5.0 * k + 1.0;   // how far the corner glow reaches in, px
    if (d > 8.0 || d < -(depth + 1.0)) { fragColor = vec4(0.0); return; }

    // Angle around the rect, normalised by its half-size so the light lands
    // on the corner it points at whatever the aspect ratio.
    float angDeg = degrees(atan(v.x / h.x, -v.y / h.y));
    vec3 rim = rimColour(angDeg);

    // The 1.5px rim, and its bloom: the same rim blurred, at 70%.
    float dr = d - edgeOffset;
    float ring = 1.0 - smoothstep(0.75, 1.35, abs(dr));
    float bloom = exp(-pow((dr + 0.75) / 3.2, 2.0)) * 0.32 * (d > 0.0 ? bloomOut : 1.0);
    vec3 col = rim * (ring + bloom);

    // Corner glow, depth measured from the edge into the glass. Every corner
    // contributes, weighted by how squarely the light faces it and how close
    // the pixel is to that corner's point. Summing all four (rather than
    // picking the nearest) keeps it continuous across the middle of wide
    // controls, where the nearest corner would flip.
    float s = -d;
    if (s > 0.0) {
        float w = 0.0;
        for (int i = 0; i < 4; i++) {
            vec2 sgn = vec2((i == 1 || i == 2) ? 1.0 : -1.0, i < 2 ? -1.0 : 1.0);
            float t = atan(sgn.x, -sgn.y) - angle;
            float facing = pow(max(0.0, cos(t)), 8.0) + 0.3 * echo * pow(max(0.0, cos(t - PI)), 12.0);
            float dist = length(v - sgn * h);
            float mask = dist < 26.0 * k ? mix(1.0, 0.75, dist / (26.0 * k))
                                         : mix(0.75, 0.0, clamp((dist - 26.0 * k) / (64.0 * k), 0.0, 1.0));
            w += facing * mask;
        }
        w = min(w, 1.0);
        if (w > 0.001) {
            // A smooth falloff with depth, fully faded by `depth`.
            float u = clamp(s / depth, 0.0, 1.0);
            float fall = exp(-3.0 * u) * (1.0 - smoothstep(0.75, 1.0, u));
            vec3 b = spectrum(u) * fall * 0.8;
            // Screen blend over the rim, as in the mockup.
            col = 1.0 - (1.0 - col) * (1.0 - b * w);
        }
    }

    col = clamp(col, 0.0, 1.0) * intensity;
    float a = max(col.r, max(col.g, col.b));
    fragColor = vec4(col, a) * qt_Opacity;   // premultiplied
}
