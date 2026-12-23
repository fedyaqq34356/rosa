#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 hub;
    vec4 p0;
    vec4 p1;
    vec4 p2;
    vec4 p3;
    vec4 p4;
    vec4 p5;
    vec4 p6;
    vec4 p7;
    vec4 litA;
    vec4 litB;
    vec4 tint;
    vec4 tint2;
    float hubLit;
    float fuse;
    float wob;
    vec4 sun;
    vec4 sunTint;
};

vec3 studio(vec3 r, vec3 tint) {
    float top = smoothstep(0.55, 0.95, dot(r, normalize(sun.xyz + vec3(0.0, -0.06, -0.10))));
    float strip = smoothstep(0.10, 0.0, abs(r.x - 0.74 + r.y * 0.18)) * smoothstep(-0.75, 0.1, r.y) * smoothstep(0.85, 0.2, r.y);
    float sky = smoothstep(0.4, -1.0, r.y);
    float floorL = smoothstep(0.15, 1.0, r.y);
    return sunTint.rgb * sun.w * (top * 1.25 + strip * 0.55) + mix(vec3(0.5), tint, 0.7) * sky * 0.22 + tint * floorL * 0.35;
}

vec3 glass(vec3 n, vec3 tint, vec3 tint2, float lit) {
    float nz = clamp(n.z, 0.0, 1.0);
    float fres = 0.05 + 0.95 * pow(1.0 - nz, 3.2);
    vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
    vec3 key = sun.xyz;
    float pool = pow(clamp(dot(n, normalize(vec3(-sun.x * 0.86, 0.78, 0.42))), 0.0, 1.0), 2.6);
    float body = 0.10 + 0.20 * nz;
    vec3 hue = mix(tint, tint2, clamp(0.5 + 0.5 * n.y + 0.25 * n.x, 0.0, 1.0));
    vec3 col = hue * body * (0.35 + 0.65 * lit) + mix(hue, vec3(1.0), 0.22) * pool * (0.20 + 0.75 * lit);
    col += studio(r, hue) * (0.10 + 0.90 * fres) * (0.45 + 0.55 * lit);
    float spec = pow(clamp(dot(r, key), 0.0, 1.0), 90.0);
    col += sunTint.rgb * spec * (0.5 + 0.6 * lit);
    return col;
}
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float ball(vec3 p, vec4 b) {
    return b.w < 0.5 ? 1e5 : length(p - b.xyz) - b.w;
}

float hubBall(vec3 p) {
    if (hub.w < 0.5) return 1e5;
    vec3 q = (p - hub.xyz) / hub.w;
    float w = sin(q.x * 2.6 + t * 1.10) * sin(q.y * 2.3 - t * 0.85) * sin(q.z * 2.1 + t * 0.7 + 0.8);
    return length(p - hub.xyz) - hub.w * (1.0 + wob * w);
}

vec4 th1 = vec4(0.0);
vec4 th2 = vec4(0.0);
vec2 tl1 = vec2(0.0);
vec2 tl2 = vec2(0.0);

vec3 rope(vec3 p, vec4 b, vec2 ph) {
    vec3 ab = b.xyz - hub.xyz;
    float len2 = max(dot(ab, ab), 1.0);
    float h = clamp(dot(p - hub.xyz, ab) / len2, 0.0, 1.0);
    float bow = 4.0 * h * (1.0 - h);
    float sway = sin(t * 0.9 + ph.y * 2.1) * 4.0 + sin(h * 9.0 - t * 1.7 + ph.y) * 1.3;
    vec2 side = normalize(vec2(-ab.y, ab.x) + vec2(1e-4, 0.0));
    vec3 c = hub.xyz + ab * h + vec3(side * sway * bow, 0.0) + (vec3(0.0, 7.0, 0.0) - ab * (7.0 * ab.y / len2)) * bow;
    return vec3(length(p - c), h, sqrt(len2));
}

float ropeR(float h, float len, float w, vec2 ph) {
    float live = smoothstep(8.0, 42.0, hub.w) * smoothstep(1.0, 14.0, w) * smoothstep(20.0, 90.0, len);
    float e = abs(2.0 * h - 1.0);
    float run = fract(t * 0.16 + ph.y * 0.37);
    float q = (h - mix(0.18, 0.92, run)) * len / 8.0;
    float bead = exp(-q * q) * smoothstep(0.0, 0.2, run) * smoothstep(1.0, 0.8, run);
    return (2.1 + 1.1 * ph.x + 7.0 * e * e * e * e + bead * (2.2 + 1.8 * ph.x)) * live;
}

float strand(vec3 p, vec4 b, vec2 ph) {
    if (b.w < 1.0) return 1e5;
    vec3 k = rope(p, b, ph);
    float rr = ropeR(k.y, k.z, b.w, ph);
    return rr < 0.05 ? 1e5 : (k.x - rr) * 0.85;
}

void pick(vec2 p, vec4 b, float li, float id, inout float d1, inout float d2) {
    if (b.w < 1.0 || hub.w < 8.0) return;
    vec2 ab = b.xy - hub.xy;
    float h = clamp(dot(p - hub.xy, ab) / max(dot(ab, ab), 1.0), 0.0, 1.0);
    float d = length(p - hub.xy - ab * h);
    if (d < d1) {
        d2 = d1; th2 = th1; tl2 = tl1;
        d1 = d; th1 = b; tl1 = vec2(li, id);
    } else if (d < d2) {
        d2 = d; th2 = b; tl2 = vec2(li, id);
    }
}

float strands(vec3 p) {
    return min(strand(p, th1, tl1), strand(p, th2, tl2));
}

float map(vec3 p) {
    float d = hubBall(p);
    d = smin(d, ball(p, p0), fuse);
    d = smin(d, ball(p, p1), fuse);
    d = smin(d, ball(p, p2), fuse);
    d = smin(d, ball(p, p3), fuse);
    d = smin(d, ball(p, p4), fuse);
    d = smin(d, ball(p, p5), fuse);
    d = smin(d, ball(p, p6), fuse);
    d = smin(d, ball(p, p7), fuse);
    d = smin(d, strands(p), 20.0);
    return d;
}

float flat2(vec2 p, vec4 b) {
    return b.w < 0.5 ? 1e5 : length(p - b.xy) - b.w;
}

float w8(float d) { return exp(-max(d, 0.0) * 0.11); }

void main() {
    vec2 p = qt_TexCoord0 * size;
    float m = flat2(p, hub) - hub.w * wob;
    m = min(m, min(min(flat2(p, p0), flat2(p, p1)), min(flat2(p, p2), flat2(p, p3))));
    m = min(m, min(min(flat2(p, p4), flat2(p, p5)), min(flat2(p, p6), flat2(p, p7))));

    float d1 = 1e5;
    float d2 = 1e5;
    pick(p, p0, litA.x, 0.0, d1, d2);
    pick(p, p1, litA.y, 1.0, d1, d2);
    pick(p, p2, litA.z, 2.0, d1, d2);
    pick(p, p3, litA.w, 3.0, d1, d2);
    pick(p, p4, litB.x, 4.0, d1, d2);
    pick(p, p5, litB.y, 5.0, d1, d2);
    pick(p, p6, litB.z, 6.0, d1, d2);
    pick(p, p7, litB.w, 7.0, d1, d2);
    bool nearRope = d1 < 24.0;

    float gd = length((p - hub.xy) * vec2(1.0, 1.15)) / max(hub.w, 1.0);
    vec3 halo = tint.rgb * 0.20 * hubLit * exp(-gd * gd * 0.22) * smoothstep(0.0, 1.0, hub.w / 30.0);
    vec2 bd = min(p, size - p);
    halo *= smoothstep(0.0, 70.0, min(bd.x, bd.y));

    vec3 col = vec3(0.0);
    float a = 0.0;
    if (m < fuse * 0.6 + 2.0 || nearRope) {
        float z = 170.0;
        float near = 1e5;
        float d = 0.0;
        bool hit = false;
        for (int i = 0; i < 44; i++) {
            d = map(vec3(p, z));
            near = min(near, d);
            if (d < 0.15) { hit = true; break; }
            z -= d * 0.92;
            if (z < -200.0) break;
        }
        a = hit ? 1.0 : 1.0 - smoothstep(0.15, 1.35, near);
        if (a > 0.003) {
            if (!hit) {
                float best = 1e5;
                float zz = 170.0;
                for (int i = 0; i < 24; i++) {
                    float q = map(vec3(p, zz));
                    if (q < best) { best = q; z = zz; }
                    zz -= max(q, 1.0) * 0.92;
                    if (zz < -200.0) break;
                }
            }
            vec3 s = vec3(p, z);
            vec2 e = vec2(0.6, -0.6);
            vec3 n = normalize(e.xyy * map(s + e.xyy) + e.yyx * map(s + e.yyx)
                             + e.yxy * map(s + e.yxy) + e.xxx * map(s + e.xxx));
            float wh = w8(hubBall(s));
            vec4 wa = vec4(w8(ball(s, p0)), w8(ball(s, p1)), w8(ball(s, p2)), w8(ball(s, p3)));
            vec4 wb = vec4(w8(ball(s, p4)), w8(ball(s, p5)), w8(ball(s, p6)), w8(ball(s, p7)));
            float sum = wh + dot(wa, vec4(1.0)) + dot(wb, vec4(1.0)) + 1e-5;
            float lit = (wh * hubLit + dot(wa, litA) + dot(wb, litB)) / sum;
            vec3 rk = rope(s, th1, tl1);
            float on = d1 > 1e4 ? 0.0 : smoothstep(16.0, 6.0, rk.x) * smoothstep(2.0, 14.0, min(hubBall(s), ball(s, th1)));
            lit = mix(lit, 0.30 + 0.70 * mix(hubLit, tl1.x, rk.y), on);
            vec3 grey = vec3(dot(tint.rgb, vec3(0.3, 0.59, 0.11)));
            vec3 c1 = mix(mix(grey, tint.rgb, 0.35), tint.rgb, lit);
            vec3 c2 = mix(mix(grey, tint2.rgb, 0.35), tint2.rgb, lit);
            col = glass(n, c1, c2, lit);
            col *= mix(0.62, 1.0, smoothstep(-110.0, 60.0, z));
        }
    }
    vec3 o = halo * (1.0 - a) + min(col, vec3(1.0)) * a;
    o += (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * step(0.002, o.g + o.r + o.b);
    fragColor = vec4(max(o, vec3(0.0)), max(a, max(halo.r, max(halo.g, halo.b)))) * qt_Opacity;
}
