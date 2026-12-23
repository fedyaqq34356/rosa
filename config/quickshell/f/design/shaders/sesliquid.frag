#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 body;
    vec4 s0;
    vec4 s1;
    vec4 s2;
    vec4 tint;
    vec4 tint2;
    vec4 hole;
    float rad;
    float fuse;
    float wob;
    float lens;
    float shotK;
    float ink;
    float glow;
    float cover;
    float bodyA;
    vec4 sun;
    vec4 sunTint;
};
layout(binding = 1) uniform sampler2D src;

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

float map(vec3 p) {
    float d = 1e5;
    if (body.z > 0.5) {
        vec3 q = p - vec3(body.xy, 0.0);
        vec3 k = abs(q) - vec3(body.zw - vec2(rad), 0.0);
        d = length(max(k, vec3(0.0))) - rad;
        if (wob > 0.0001) {
            vec3 u = q / max(rad, 1.0);
            d -= rad * wob * sin(u.x * 2.5 + t * 1.9) * sin(u.y * 2.2 - t * 1.5) * sin(u.z * 2.0 + t * 1.2 + 0.9);
        }
    }
    d = smin(d, ball(p, s0), fuse);
    d = smin(d, ball(p, s1), fuse);
    d = smin(d, ball(p, s2), fuse);
    return d;
}

float box2(vec2 p) {
    if (body.z < 0.5) return 1e5;
    vec2 k = abs(p - body.xy) - body.zw + vec2(rad);
    return length(max(k, vec2(0.0))) + min(max(k.x, k.y), 0.0) - rad;
}

float flat2(vec2 p, vec4 b) {
    return b.w < 0.5 ? 1e5 : length(p - b.xy) - b.w;
}

vec3 desk(vec2 q) {
    vec2 u = (q - body.xy) / max(max(body.z / size.x, body.w / size.y), 1e-4) / 2.0 / size + 0.5;
    u = 1.0 - abs(1.0 - mod(u, 2.0));
    vec4 c = texture(src, clamp(u, vec2(0.001), vec2(0.999)));
    return c.rgb;
}

void main() {
    vec2 p = qt_TexCoord0 * size;

    float black = cover;
    if (hole.z > 0.5) {
        float hd = length(p - hole.xy);
        black *= smoothstep(hole.z, hole.z + max(hole.w, 1.0), hd);
    }

    float m = min(box2(p) - rad * wob, min(flat2(p, s0), min(flat2(p, s1), flat2(p, s2))));

    float gd = length(p - body.xy) / 330.0;
    vec3 halo = mix(tint.rgb, tint2.rgb, 0.35) * glow * 0.17 * exp(-gd * gd * 1.6);

    vec3 col = vec3(0.0);
    float a = 0.0;
    if (bodyA > 0.002 && m < fuse * 0.6 + 2.0) {
        float top = max(rad, 60.0) + 140.0;
        float z = top;
        float zb = top;
        float near = 1e5;
        bool hit = false;
        for (int i = 0; i < 48; i++) {
            float d = map(vec3(p, z));
            if (d < near) { near = d; zb = z; }
            if (d < 0.12) { hit = true; break; }
            z -= max(d * 0.9, 0.12);
            if (z < -260.0) break;
        }
        a = hit ? 1.0 : 1.0 - smoothstep(0.12, 1.3, near);
        if (a > 0.003) {
            vec3 s = vec3(p, hit ? z : zb);
            vec2 e = vec2(0.6, -0.6);
            vec3 n = normalize(e.xyy * map(s + e.xyy) + e.yyx * map(s + e.yyx)
                             + e.yxy * map(s + e.yxy) + e.xxx * map(s + e.xxx));
            vec3 g = glass(n, tint.rgb, tint2.rgb, 1.0);
            if (shotK > 0.002) {
                float nz = clamp(n.z, 0.0, 1.0);
                float bend = (1.0 - nz) * (1.0 - nz) + 0.22 * (1.0 - nz);
                vec2 off = -n.xy * bend * rad * 1.15 * lens;
                vec2 ca = n.xy * (1.0 - nz) * 5.0 * lens;
                vec3 d = vec3(desk(p + off - ca).r, desk(p + off).g, desk(p + off + ca).b);
                float shade = mix(1.0, 0.30 + 0.70 * pow(nz, 0.6), lens);
                vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
                float fres = 0.04 + 0.96 * pow(1.0 - nz, 3.2);
                vec3 dc = d * shade + studio(r, tint.rgb) * (0.12 + fres) * lens;
                g = mix(g, dc, shotK);
            }
            col = g * (1.0 - ink);
        }
    }
    a *= bodyA;
    vec3 o = halo * black * (1.0 - a) + min(col, vec3(1.0)) * a;
    if (glow > 0.01)
        o += (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * black;
    fragColor = vec4(max(o, vec3(0.0)), black * (1.0 - a) + a) * qt_Opacity;
}
