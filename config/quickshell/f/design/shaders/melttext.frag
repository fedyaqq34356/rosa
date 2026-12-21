#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float k;
    float dir;
    float t;
    float breath;
    vec4 color;
    vec4 tint;
};
layout(binding = 1) uniform sampler2D srcA;
layout(binding = 2) uniform sampler2D srcB;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float gA(vec2 q, float r) {
    float s = texture(srcA, q / size).a * 1.4;
    float w = 1.4;
    for (int i = 0; i < 18; i++) {
        float f = float(i) + 0.5;
        float a = f * 2.39996;
        float m = sqrt(f / 18.0);
        float g = exp(-m * m * 1.6);
        s += texture(srcA, (q + vec2(cos(a), sin(a)) * m * r) / size).a * g;
        w += g;
    }
    return s / w;
}

float gB(vec2 q, float r) {
    float s = texture(srcB, q / size).a * 1.4;
    float w = 1.4;
    for (int i = 0; i < 18; i++) {
        float f = float(i) + 0.5;
        float a = f * 2.39996;
        float m = sqrt(f / 18.0);
        float g = exp(-m * m * 1.6);
        s += texture(srcB, (q + vec2(cos(a), sin(a)) * m * r) / size).a * g;
        w += g;
    }
    return s / w;
}

float field(vec2 p, float k1, float m) {
    float nx = noise(p * 0.021 + vec2(t * 0.6, 3.0)) - 0.5;
    float ny = noise(p * 0.027 + vec2(7.0, t * 0.7)) - 0.5;
    vec2 flow = vec2(nx * 34.0 + dir * 10.0, ny * 22.0);
    vec2 sway = vec2(nx, ny) * 2.2 * breath;
    float r = 0.7 + 8.5 * m;
    float a = k1 < 0.999 ? gA(p + flow * k1 + sway, r) : 0.0;
    float b = k1 > 0.001 ? gB(p - flow * (1.0 - k1) + sway, r) : 0.0;
    return mix(a, b, k1);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float lag = noise(p * 0.012) * 0.35;
    float k1 = smoothstep(0.0, 1.0, clamp((k * 1.35 - lag), 0.0, 1.0));
    float m = 4.0 * k1 * (1.0 - k1);
    float f = field(p, k1, m);
    float th = mix(0.5, 0.21, m);
    float w = mix(0.38, 0.05, sqrt(m));
    float a = smoothstep(th - w, th + w, f);
    if (a < 0.004) {
        fragColor = vec4(0.0);
        return;
    }
    vec3 col = color.rgb;
    if (m > 0.02) {
        float fx = field(p + vec2(1.5, 0.0), k1, m) - f;
        float fy = field(p + vec2(0.0, 1.5), k1, m) - f;
        vec2 n = -vec2(fx, fy) / max(length(vec2(fx, fy)), 0.0008);
        float up = clamp(dot(n, normalize(vec2(-0.4, -0.9))), 0.0, 1.0);
        float skin = 1.0 - smoothstep(th, th + 0.16, f);
        col = mix(col, tint.rgb, m * 0.7);
        col += up * up * skin * m * 0.7;
    }
    a *= qt_Opacity * color.a;
    fragColor = vec4(clamp(col, 0.0, 1.0) * a, a);
}
