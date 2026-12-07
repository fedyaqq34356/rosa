#version 440

// Liquid close: the panel drains into the island like liquid up a straw.
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o funnel.frag.qsb funnel.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 origin;
    vec4 fill;
    vec4 pill;
    float cx;
    float halfW;
    float neck;
    float base_;
    float bow;
    float round_;
    float fuse;
    float cut;
};

float sdRoundBox(vec2 p, vec4 r) {
    float rad = min(r.w, r.z);
    vec2 d = abs(p - r.xy) - r.zw + vec2(rad);
    return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - rad;
}

float smin(float a, float b, float k) {
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

void main() {
    vec2 p = qt_TexCoord0 * size + origin;
    float x = abs(p.x - cx);

    float span = max(base_, 1.0);
    float f = clamp(p.y / span, 0.0, 1.0);
    float open = smoothstep(0.0, 1.0, pow(f, 0.55));
    float hw = mix(neck, halfW, open);

    float xb = clamp(x / max(halfW, 1.0), 0.0, 1.0);
    float yb = base_ - bow * (1.0 - xb * xb);

    float dSide = x - hw;
    float dBot = p.y - yb;
    float dTop = -p.y;

    float d = smax(smax(dSide, dBot, round_), dTop, round_);
    float dp = sdRoundBox(p, pill);
    d = smin(d, dp, fuse);

    float aa = max(fwidth(d), 0.0001);
    float a = 1.0 - smoothstep(-aa, aa, d);
    if (cut > 0.5)
        a *= smoothstep(-aa, aa, dp + 0.5);

    fragColor = vec4(fill.rgb, 1.0) * a * fill.a * qt_Opacity;
}
