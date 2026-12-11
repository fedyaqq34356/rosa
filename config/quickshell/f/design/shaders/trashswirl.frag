#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    vec2 center;
    float halfW;
    float t;
    float n;
    float time;
    vec4 color;
    vec4 color2;
};

const float PI = 3.14159265;

float hash(float x) { return fract(sin(x * 91.3458) * 47453.5453); }

vec2 path(float i, float u) {
    float a0 = mix(0.12, 0.88, hash(i + 1.7)) * PI;
    float r0 = mix(110.0, 230.0, hash(i + 4.1));
    float e = u * u * (3.0 - 2.0 * u);
    float rr = r0 * pow(1.0 - e, 1.25);
    float a = a0 + (hash(i + 9.3) > 0.5 ? 1.0 : -1.0) * 3.2 * e;
    vec2 o = vec2(cos(a) * rr * 1.7, abs(sin(a)) * rr * 0.85);
    o.y -= 8.0 * e * e;
    return center + o;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec3 acc = vec3(0.0);

    for (int k = 0; k < 36; k++) {
        float i = float(k);
        if (i >= n) break;
        float d0 = hash(i + 2.9) * 0.42;
        float u = clamp((t - d0) / 0.55, 0.0, 1.0);
        if (u <= 0.0 || u >= 1.0) continue;
        float fadeIn = smoothstep(0.0, 0.18, u);
        float fadeOut = 1.0 - smoothstep(0.86, 1.0, u);
        float rad = mix(2.6, 1.2, u) * mix(0.8, 1.3, hash(i + 6.6));
        vec3 tone = mix(color.rgb, color2.rgb, hash(i + 3.3));
        for (int s = 0; s < 5; s++) {
            float fs = float(s);
            float us = max(0.0, u - fs * 0.025);
            vec2 q = path(i, us);
            float dd = length(p - q);
            float w = (1.0 - fs / 5.0);
            acc += tone * w * fadeIn * fadeOut
                 * (exp(-dd * dd / (rad * rad)) * 1.4 + exp(-dd / (rad * 4.0)) * 0.12);
        }
    }

    vec2 v = (p - center) / vec2(1.7, 0.85);
    float r = length(v);
    float a = atan(v.y, v.x);
    float env = sin(PI * clamp(t, 0.0, 1.0));
    float arms = pow(0.5 + 0.5 * sin(2.0 * a + 7.0 * log(max(r, 1.0) / 30.0) - time * 6.0), 6.0);
    float disc = exp(-pow(r / 120.0, 2.0)) * smoothstep(halfW * 0.25, halfW * 0.6, r + 6.0);
    acc += mix(color.rgb, color2.rgb, 0.5 + 0.5 * sin(a + time)) * arms * disc * env * 0.28;

    float lip = exp(-pow((p.y - center.y) / 7.0, 2.0)) * smoothstep(halfW + 30.0, halfW * 0.4, abs(p.x - center.x));
    acc += color.rgb * lip * env * 0.35;

    float al = clamp(max(acc.r, max(acc.g, acc.b)), 0.0, 1.0);
    fragColor = vec4(min(acc, vec3(1.0)), al) * qt_Opacity;
}
