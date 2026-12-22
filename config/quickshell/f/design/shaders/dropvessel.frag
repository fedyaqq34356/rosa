#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 inner;
    vec4 warn;
    vec4 aim;
    vec4 aimTint;
    float wall;
    float rad;
    float danger;
};
layout(binding = 1) uniform sampler2D src;

float cup(vec2 p) {
    vec2 h = inner.zw * 0.5 + vec2(wall);
    vec2 q = p - inner.xy - inner.zw * 0.5;
    float R = rad + wall;
    vec2 k = vec2(abs(q.x), max(q.y, 0.0)) - h + vec2(R);
    return length(max(k, vec2(0.0))) + min(max(k.x, k.y), 0.0) - R;
}

float ring(vec2 p) {
    return length(vec2(cup(p) + wall * 0.5, min(p.y - inner.y, 0.0)));
}

vec3 drops(vec2 p) {
    vec2 u = (p - inner.xy) / inner.zw;
    vec4 c = texture(src, clamp(u, vec2(0.01), vec2(0.99)));
    return c.rgb * smoothstep(-0.25, 0.02, u.y);
}

vec3 soft(vec2 p, float w) {
    vec3 s = vec3(0.0);
    float f = 0.0;
    for (int i = 0; i < 18; i++) {
        float q = sqrt((float(i) + 0.5) / 18.0);
        float an = float(i) * 2.39996;
        float k = exp(-q * q * 1.6);
        s += drops(p + vec2(cos(an), sin(an)) * q * w) * k;
        f += k;
    }
    return s / f;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = cup(p);
    float hw = wall * 0.5;
    float above = p.y - inner.y;
    vec3 col = vec3(0.0);
    float cover = 0.0;
    vec2 e = vec2(0.7, 0.0);

    float inside = clamp(0.5 - d - hw, 0.0, 1.0) * smoothstep(-1.0, 1.0, above);
    if (inside > 0.0) {
        vec2 u = (p - inner.xy) / inner.zw;
        vec3 back = soft(p, 150.0) * 0.30;
        back += vec3(1.0) * 0.030 * smoothstep(0.22, 0.0, abs(u.x - 0.20 - u.y * 0.16)) * smoothstep(0.9, 0.0, u.y);
        back += vec3(1.0) * 0.016 * smoothstep(0.05, 0.0, abs(u.x - 0.46 - u.y * 0.16)) * smoothstep(0.8, 0.0, u.y);
        back += warn.rgb * danger * 0.26 * exp(-u.y * 7.0);
        col = back;
        cover = 0.94 * smoothstep(0.0, 0.22, u.y) * 0.45 + 0.94 * 0.55 * smoothstep(-0.02, 0.10, u.y);
        if (aim.w > 0.002) {
            float x = (p.x - aim.x) / aim.z;
            float run = smoothstep(aim.y, aim.y - 60.0, p.y);
            col += aimTint.rgb * aim.w * exp(-x * x * 3.0) * run * (0.02 + 0.045 * u.y);
        }
        col *= inside;
        cover *= inside;
    }

    float l = ring(p);
    if (l < hw + 1.0) {
        vec2 gl = vec2(ring(p + e.xy) - ring(p - e.xy), ring(p + e.yx) - ring(p - e.yx));
        vec2 gr = vec2(cup(p + e.xy) - cup(p - e.xy), cup(p + e.yx) - cup(p - e.yx));
        gl /= max(length(gl), 0.001);
        gr /= max(length(gr), 0.001);
        float q = clamp(l / hw, 0.0, 1.0);
        float x = clamp((d + hw) / hw, -1.0, 1.0);
        vec3 n = normalize(vec3(gl * q, sqrt(max(1.0 - q * q, 0.0)) + 0.05));
        float a = clamp(hw - l + 0.5, 0.0, 1.0);
        float nz = n.z;
        vec3 r = vec3(2.0 * nz * n.xy, 2.0 * nz * nz - 1.0);
        float fres = 0.05 + 0.95 * pow(1.0 - nz, 3.0);
        float top = smoothstep(0.45, 0.85, -r.y);
        float side = smoothstep(0.22, 0.04, abs(r.x - 0.70)) + 0.7 * smoothstep(0.18, 0.04, abs(r.x + 0.78));
        vec3 g = vec3(1.0, 0.985, 0.97) * (top * 0.9 + side * 0.42 * smoothstep(1.1, 0.0, above / inner.w)) * (0.12 + 0.88 * fres);
        vec3 near = soft(p - gr * (wall + 26.0), 46.0);
        g += near * (0.22 + 1.1 * smoothstep(0.1, -0.95, x) + 0.55 * smoothstep(0.5, 1.0, x));
        g += warn.rgb * danger * (0.35 + 0.25 * sin(t * 3.0)) * smoothstep(0.35, 0.0, above / inner.w) * (0.3 + fres);
        g += vec3(pow(clamp(dot(r, normalize(vec3(-0.35, -0.80, 0.48))), 0.0, 1.0), 60.0)) * 0.6;
        g += vec3(0.86, 0.93, 1.0) * smoothstep(0.55, 0.98, q) * (0.16 + 0.20 * smoothstep(0.5, 0.0, above / inner.w));
        g += vec3(1.0) * smoothstep(0.30, 0.0, abs(x + 0.35)) * 0.10;
        g = 1.0 - exp(-g);
        col = mix(col, g, a);
        cover = mix(cover, 0.94, a);
    }

    if (d > -1.0 && above > -20.0) {
        vec3 spill = soft(p - vec2(0.0, max(p.y - inner.y - inner.w, 0.0) * 1.6), 120.0);
        float f = exp(-max(d, 0.0) / 34.0) * smoothstep(-20.0, 90.0, above) * 0.34 * (1.0 - clamp(cover, 0.0, 1.0));
        col += spill * f;
        cover += max(spill.r, max(spill.g, spill.b)) * f * 0.6;
    }
    col += (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * step(0.01, cover);
    col = max(col, vec3(0.0));
    cover = clamp(max(cover, max(col.r, max(col.g, col.b))), 0.0, 1.0);
    fragColor = vec4(col, cover) * qt_Opacity;
}
