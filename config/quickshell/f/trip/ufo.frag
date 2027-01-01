#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 ship;
    vec4 glow;
};
vec3 rainbow(float x) { return 0.5 + 0.5 * cos(6.28318 * (vec3(x) + vec3(0.0, 0.33, 0.67))); }
float ball(vec3 p, vec3 r) { float k = length(p / r); return k * (k - 1.0) / max(length(p / (r * r)), 0.001); }
vec3 lean(vec3 p) {
    float s = sin(ship.w); float c = cos(ship.w);
    p.xy = vec2(c * p.x + s * p.y, c * p.y - s * p.x);
    s = sin(0.30); c = cos(0.30);
    p.yz = vec2(c * p.y - s * p.z, s * p.y + c * p.z);
    return p;
}
float map(vec3 p) {
    float hull = ball(p, vec3(1.0, 0.20, 1.0));
    float rim = length(vec2(length(p.xz) - 0.93, p.y)) - 0.035;
    float h = clamp(0.5 + 0.5 * (rim - hull) / 0.06, 0.0, 1.0);
    hull = mix(rim, hull, h) - 0.06 * h * (1.0 - h);
    float dome = ball(p - vec3(0.0, 0.10, 0.0), vec3(0.42, 0.34, 0.42));
    h = clamp(0.5 + 0.5 * (dome - hull) / 0.05, 0.0, 1.0);
    return mix(dome, hull, h) - 0.05 * h * (1.0 - h);
}
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void main() {
    vec2 px = qt_TexCoord0 * size;
    vec2 v = (px - ship.xy) / ship.z;
    v.y = -v.y;
    vec4 o = vec4(0.0);
    float down = -v.y;
    if (glow.y > 0.001 && down > 0.0) {
        float wide = 0.30 + down * 0.30;
        float x = v.x / wide;
        float cone = smoothstep(1.0, 0.72, abs(x)) * smoothstep(0.0, 0.25, down);
        float arc = down + x * x * 0.10;
        float w = 0.5 + 0.5 * cos(arc * 13.0 + t * 7.0);
        float edge = exp(-pow(abs(abs(x) - 0.88) / 0.07, 2.0));
        float dust = step(0.988, hash(floor(vec2(x * 38.0, arc * 26.0 + t * 9.0))));
        vec3 tone = mix(vec3(0.72, 1.0, 0.86), rainbow(glow.w + down * 0.18), 0.45);
        float k = cone * glow.y * (0.17 + 0.15 * w * w * w + 0.22 * edge + 0.35 * dust + 0.08 * glow.z);
        o = vec4(tone * k, k * 0.35);
    }
    float halo = exp(-dot(v * vec2(0.8, 1.7), v * vec2(0.8, 1.7)) * 1.3) * 0.30 * glow.x;
    o.rgb += rainbow(glow.w + 0.3) * halo;
    if (abs(v.x) < 1.25 && abs(v.y) < 0.95 && glow.x > 0.001) {
        vec3 ro = vec3(v, 1.6);
        float z = 0.0; float d = 1.0; float near = 9.0;
        for (int i = 0; i < 44; i++) {
            d = map(lean(ro - vec3(0.0, 0.0, z)));
            near = min(near, d);
            if (d < 0.001 || z > 3.0) break;
            z += d * 0.8;
        }
        float a = max(d < 0.01 ? 1.0 : 0.0, clamp(1.0 - near * ship.z / 1.4, 0.0, 1.0));
        if (a > 0.003) {
            vec3 p = lean(ro - vec3(0.0, 0.0, min(z, 1.9)));
            vec2 e = vec2(1.0, -1.0) * 0.002;
            vec3 n = normalize(e.xyy * map(p + e.xyy) + e.yyx * map(p + e.yyx) + e.yxy * map(p + e.yxy) + e.xxx * map(p + e.xxx) + vec3(0.0, 0.0, 0.00001));
            vec3 s = vec3(0.0, 0.0, 1.0);
            float cc = cos(0.30); float ss = sin(0.30);
            s = vec3(0.0, -ss, cc);
            float fz = clamp(dot(n, s), 0.0, 1.0);
            vec3 r = reflect(-s, n);
            float rim = 1.0 - fz;
            vec3 c = vec3(0.015);
            c += vec3(0.95, 0.98, 1.0) * smoothstep(0.45, 0.95, r.y) * smoothstep(0.9, 0.2, abs(r.x + 0.2)) * 0.75;
            c += rainbow(glow.w + p.x * 0.35 + rim) * rim * rim * 0.95;
            float dome = smoothstep(0.02, 0.06, p.y - 0.17) * smoothstep(0.43, 0.38, length(p.xz));
            c += mix(vec3(0.35, 1.0, 0.65), rainbow(glow.w + 0.5), 0.4) * dome * (0.22 + 0.30 * glow.z) * fz;
            float an = atan(p.z, p.x) / 6.28318 * 16.0 + t * 1.6;
            float cell = abs(fract(an) - 0.5) * 2.0;
            float rad = length(p.xz);
            float lamp = smoothstep(0.55, 0.15, cell) * smoothstep(0.085, 0.03, abs(rad - 0.80));
            float run = 0.45 + 0.55 * (0.5 + 0.5 * cos((floor(an) / 16.0 * 2.0 + t * 0.9) * 6.28318));
            c += rainbow(floor(an) / 16.0 + glow.w) * lamp * run * (1.7 + 1.2 * glow.z);
            c = 1.0 - exp(-c * 1.4);
            a *= glow.x;
            o = vec4(c * a, a) + o * (1.0 - a);
        }
    }
    fragColor = vec4(min(o.rgb, vec3(1.0)), min(o.a, 1.0)) * qt_Opacity;
}
