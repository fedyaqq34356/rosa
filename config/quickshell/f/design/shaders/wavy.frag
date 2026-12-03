#version 440

// Волнистый прогресс: заполненная часть идёт синусоидой, остаток — прямая
// дорожка с зазором. ring 0 — полоса слева направо, 1 — кольцо от верха по
// часовой. Волна сужается к обоим концам заливки, поэтому при amp → 0 линия
// плавно становится прямой (пауза).
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o wavy.frag.qsb wavy.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    float ring;
    float prog;
    float amp;
    float wavelength;
    float phase;
    float thick;
    float trackThick;
    float gap;
    float inset;
    vec4 fillColor;
    vec4 trackColor;
};

const float TAU = 6.2831853;

float cover(float d, float half_) {
    return 1.0 - smoothstep(half_ - 0.75, half_ + 0.75, d);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float pad = max(thick, trackThick) * 0.5 + inset;

    float s;
    float n;
    float L;
    if (ring > 0.5) {
        vec2 c = size * 0.5;
        vec2 q = p - c;
        float R = min(c.x, c.y) - pad;
        L = TAU * max(R, 1.0);
        float a = fract(atan(q.x, -q.y) / TAU);
        s = a * L;
        n = length(q) - R;
    } else {
        s = p.x - pad;
        n = p.y - size.y * 0.5;
        L = size.x - pad * 2.0;
    }

    float sEnd = clamp(prog, 0.0, 1.0) * L;

    vec4 col = vec4(0.0);

    // Дорожка: от конца заливки + зазор до конца (у кольца — до начала − зазор).
    float t0 = prog > 0.001 ? sEnd + gap : 0.0;
    float t1 = ring > 0.5 && prog > 0.001 ? L - gap : L;
    if (t1 > t0 && trackColor.a > 0.0) {
        float ds = s < t0 ? t0 - s : (s > t1 ? s - t1 : 0.0);
        float d = length(vec2(ds, n));
        col = trackColor * cover(d, trackThick * 0.5);
    }

    if (prog > 0.001) {
        float k = TAU / max(wavelength, 1.0);
        float edge = wavelength * 0.5;
        float taper = smoothstep(0.0, edge, s) * smoothstep(0.0, edge, sEnd - s);
        float w = amp * taper * sin(k * s - phase);
        float dw = amp * taper * k * cos(k * s - phase);

        float d;
        if (s >= 0.0 && s <= sEnd) {
            d = abs(n - w) / sqrt(1.0 + dw * dw);
        } else {
            float before = ring > 0.5 ? L - s : -s;
            float after = s - sEnd;
            float ds = ring > 0.5 ? min(before, after) : (s < 0.0 ? -s : after);
            d = length(vec2(ds, n));
        }
        float f = cover(d, thick * 0.5);
        col = fillColor * f + col * (1.0 - f * fillColor.a);
    }

    fragColor = col * qt_Opacity;
}
