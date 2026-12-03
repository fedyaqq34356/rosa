#version 440

// Галочка, которую рисуют пером: штрих идёт от левого конца к правому
// по длине ломаной, prog 0..1. Концы скруглены.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o check.frag.qsb check.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    float prog;
    float thick;
    vec4 color;
};

float seg(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float s = min(size.x, size.y);
    vec2 o = (size - vec2(s)) * 0.5;
    vec2 A = o + vec2(0.22, 0.53) * s;
    vec2 B = o + vec2(0.42, 0.72) * s;
    vec2 C = o + vec2(0.79, 0.31) * s;

    float l1 = length(B - A);
    float l2 = length(C - B);
    float L = (l1 + l2) * clamp(prog, 0.0, 1.0);

    float d = 1e5;
    if (L > 0.01) {
        vec2 e1 = A + (B - A) * min(L, l1) / l1;
        d = seg(p, A, e1);
        if (L > l1) {
            vec2 e2 = B + (C - B) * (L - l1) / l2;
            d = min(d, seg(p, B, e2));
        }
    }
    float cov = 1.0 - smoothstep(thick * 0.5 - 0.7, thick * 0.5 + 0.7, d);
    fragColor = color * cov * qt_Opacity;
}
