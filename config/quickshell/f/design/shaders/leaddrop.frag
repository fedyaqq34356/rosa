#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float fuse;
    float wob;
    vec2 size;
    vec4 a;
    vec4 b;
    vec4 tint;
    vec4 tint2;
};
layout(binding = 1) uniform sampler2D srcA;
layout(binding = 2) uniform sampler2D srcB;

vec3 studio(vec3 r, vec3 tint) {
    float top = smoothstep(0.55, 0.95, dot(r, normalize(vec3(-0.35, -0.86, 0.38))));
    float strip = smoothstep(0.10, 0.0, abs(r.x - 0.74 + r.y * 0.18)) * smoothstep(-0.75, 0.1, r.y) * smoothstep(0.85, 0.2, r.y);
    float sky = smoothstep(0.4, -1.0, r.y);
    float floorL = smoothstep(0.15, 1.0, r.y);
    return vec3(1.0, 0.985, 0.97) * (top * 1.25 + strip * 0.55) + mix(vec3(0.5), tint, 0.7) * sky * 0.22 + tint * floorL * 0.35;
}

vec3 glass(vec3 n, vec3 tint, vec3 tint2, float lit) {
    float nz = clamp(n.z, 0.0, 1.0);
    float fres = 0.05 + 0.95 * pow(1.0 - nz, 3.2);
    vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
    vec3 key = normalize(vec3(-0.35, -0.80, 0.48));
    float pool = pow(clamp(dot(n, normalize(vec3(0.30, 0.78, 0.42))), 0.0, 1.0), 2.6);
    float body = 0.10 + 0.20 * nz;
    vec3 hue = mix(tint, tint2, clamp(0.5 + 0.5 * n.y + 0.25 * n.x, 0.0, 1.0));
    vec3 col = hue * body * (0.35 + 0.65 * lit) + mix(hue, vec3(1.0), 0.22) * pool * (0.20 + 0.75 * lit);
    col += studio(r, hue) * (0.10 + 0.90 * fres) * (0.45 + 0.55 * lit);
    float spec = pow(clamp(dot(r, key), 0.0, 1.0), 90.0);
    col += vec3(spec) * (0.5 + 0.6 * lit);
    return col;
}
float smin(float x, float y, float k) {
    float h = max(k - abs(x - y), 0.0) / k;
    return min(x, y) - h * h * k * 0.25;
}

float ball(vec3 p, vec4 c, float ph) {
    if (c.z < 0.4) return 1e4;
    vec3 q = p - vec3(c.xy, 0.0);
    vec3 u = q / c.z;
    float w = sin(u.x * 2.6 + t * 1.3 + ph) * sin(u.y * 2.3 - t * 1.0) * sin(u.z * 2.1 + t * 0.8 + ph);
    return length(q) - c.z * (1.0 + wob * w);
}

float map(vec3 p) {
    return smin(ball(p, a, 0.0), ball(p, b, 2.1), fuse);
}

vec4 icon(sampler2D s, vec3 pos, vec3 n, vec4 c) {
    vec2 q = (pos.xy - c.xy) / max(c.z, 1.0);
    float rr = dot(q, q);
    vec2 uv = q * (0.66 + 0.30 * rr * rr) + n.xy * 0.02;
    uv += vec2(sin(q.y * 5.0 + t * 1.6), cos(q.x * 4.6 - t * 1.3)) * 0.006;
    uv += 0.5;
    vec2 in01 = step(vec2(0.0), uv) * step(uv, vec2(1.0));
    vec2 px = vec2(0.010, 0.0);
    vec4 m = texture(s, uv);
    m.r = texture(s, uv + px * rr).r;
    m.b = texture(s, uv - px * rr).b;
    return m * in01.x * in01.y * c.w * smoothstep(1.06, 0.80, rr);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float m = min(a.z < 0.4 ? 1e4 : length(p - a.xy) - a.z, b.z < 0.4 ? 1e4 : length(p - b.xy) - b.z);
    vec3 col = vec3(0.0);
    float al = 0.0;
    if (m < fuse * 0.6 + 3.0) {
        float z = 80.0;
        float near = 1e4;
        float bz = 0.0;
        bool hit = false;
        for (int i = 0; i < 40; i++) {
            float d = map(vec3(p, z));
            if (d < near) { near = d; bz = z; }
            if (d < 0.08) { hit = true; break; }
            z -= max(d, 0.1) * 0.92;
            if (z < -60.0) break;
        }
        al = hit ? 1.0 : 1.0 - smoothstep(0.08, 1.1, near);
        if (al > 0.003) {
            vec3 s = vec3(p, hit ? z : bz);
            vec2 e = vec2(0.4, -0.4);
            vec3 n = normalize(e.xyy * map(s + e.xyy) + e.yyx * map(s + e.yyx)
                             + e.yxy * map(s + e.yxy) + e.xxx * map(s + e.xxx));
            float wa = exp(-max(ball(s, a, 0.0), 0.0) * 0.5);
            float wb = exp(-max(ball(s, b, 2.1), 0.0) * 0.5);
            float k = wb / (wa + wb + 1e-5);
            vec4 ic = icon(srcA, s, n, a) * (1.0 - k) + icon(srcB, s, n, b) * k;
            vec3 g = glass(n, tint.rgb, tint2.rgb, 0.75);
            float f = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.4);
            vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
            vec3 shine = studio(r, mix(tint.rgb, vec3(1.0), 0.4)) * (0.10 + 0.75 * f);
            float spec = pow(clamp(dot(r, normalize(vec3(-0.35, -0.80, 0.48))), 0.0, 1.0), 70.0);
            vec3 inner = ic.rgb * (0.80 + 0.28 * n.z) + shine + vec3(spec) * 0.8;
            col = mix(g * 0.85, inner, ic.a);
        }
    }
    fragColor = vec4(min(col, vec3(1.0)) * al, al) * qt_Opacity;
}
