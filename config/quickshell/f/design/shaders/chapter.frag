#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 at;
    vec2 tilt;
    vec4 tone;
    vec4 tone2;
    float rad;
    float t;
    float from;
    float to;
    float m;
    float fill;
    float wing;
    float lum;
    float turn;
    float shade;
};

const float PI = 3.14159265;

mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}
float smax(float a, float b, float k) { return -smin(-a, -b, k); }
float rbox(vec3 p, vec3 b, float r) {
    vec3 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
float cap(vec3 p, vec3 a, vec3 b, float r) {
    vec3 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}
float seg(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

float tear(vec3 p) {
    p.y += 0.26;
    vec2 q = vec2(length(p.xz), p.y);
    float r1 = 0.62, r2 = 0.045, h = 1.12;
    float b = (r1 - r2) / h, a = sqrt(1.0 - b * b);
    float k = dot(q, vec2(-b, a));
    float c = k < 0.0 ? length(q) - r1 : k > a * h ? length(q - vec2(0.0, h)) - r2 : dot(q, vec2(a, b)) - r1;
    float u = clamp((p.y - 0.2) / 0.9, 0.0, 1.0);
    float e = sin(PI * u);
    return (c + 0.085 * e * e) * 0.85;
}

float feather(vec3 p, float len, float w) {
    float x = clamp(p.x / len, 0.0, 1.0);
    p.y -= 0.20 * x * x * len;
    p.z += 0.16 * x * x * len;
    float prof = w * pow(max(sin(PI * (0.06 + 0.90 * pow(x, 0.80))), 0.0), 0.55);
    vec3 q = vec3(p.x - x * len, p.y, p.z * 3.2);
    return (length(q) - prof) * 0.42;
}

float wings(vec3 p) {
    vec3 b = p * vec3(1.0, 0.70, 1.0);
    float body = (length(b) - 0.27) * 0.9;
    vec3 q = p;
    q.x = abs(q.x);
    q -= vec3(0.16, 0.10, -0.05);
    float beat = sin(t * 1.5) * 0.10 * wing;
    q.xz = rot(0.30 + beat * 1.6) * q.xz;
    float d = 1e3;
    for (int i = 0; i < 8; i++) {
        float k = float(i) / 7.0;
        float a = mix(-1.45, mix(0.46, -1.02, k), wing) + beat * (1.0 - k);
        vec3 f = q;
        f.xy = rot(a) * f.xy;
        f.z += 0.030 * float(i);
        float len = mix(1.72, 0.62, pow(k, 0.85)) * mix(0.35, 1.0, wing);
        d = smin(d, feather(f, len, mix(0.170, 0.135, k)), 0.030);
    }
    for (int i = 0; i < 5; i++) {
        float k = float(i) / 4.0;
        float a = mix(-1.45, mix(0.40, -0.85, k), wing) + beat * (1.0 - k);
        vec3 f = q;
        f.xy = rot(a) * f.xy;
        f.z -= 0.085 - 0.02 * float(i);
        d = smin(d, feather(f, mix(0.92, 0.40, k) * mix(0.35, 1.0, wing), 0.120), 0.035);
    }
    return smin(body, d, 0.12);
}

float tall(int id) {
    if (id == 1) return 0.66;
    if (id == 2) return 0.56;
    if (id == 5) return 0.80;
    if (id == 6) return 0.88;
    if (id == 7) return 0.84;
    if (id == 9) return 0.62;
    return 1.02;
}

float shape(int id, vec3 p) {
    if (id == 0)
        return tear(p);
    if (id == 1) {
        float lid = max(length(p - vec3(0.0, -0.62, 0.0)) - 1.18, length(p - vec3(0.0, 0.62, 0.0)) - 1.18);
        return smax(lid, abs(p.z) - 0.46, 0.35);
    }
    if (id == 2) {
        float w = 0.10 * sin(t * 1.1);
        float a = length(p - vec3(-0.50 - w, 0.10 + 0.5 * w, 0.0)) - 0.50;
        float b = rbox(p - vec3(0.52 + w, -0.08, 0.0), vec3(0.42), 0.17);
        return smin(a, b, 0.42);
    }
    if (id == 3) {
        float bar = rbox(p - vec3(0.0, 0.66, 0.0), vec3(0.72, 0.17, 0.20), 0.10);
        float leg = rbox(p - vec3(0.0, -0.08, 0.0), vec3(0.18, 0.80, 0.20), 0.10);
        float foot = rbox(p - vec3(0.0, -0.82, 0.0), vec3(0.36, 0.11, 0.20), 0.09);
        float s = min(rbox(p - vec3(-0.62, 0.52, 0.0), vec3(0.10, 0.22, 0.20), 0.08), rbox(p - vec3(0.62, 0.52, 0.0), vec3(0.10, 0.22, 0.20), 0.08));
        return smin(smin(bar, leg, 0.14), min(foot, s), 0.12);
    }
    if (id == 4) {
        vec3 c = p - vec3(-0.18, 0.20, 0.0);
        float r = length(vec2(length(c.xy) - 0.66, c.z)) - 0.115;
        float g = max(length(c - vec3(0.0, 0.0, -1.30)) - 1.46, length(c - vec3(0.0, 0.0, 1.30)) - 1.46);
        float h = cap(p, vec3(0.38, -0.36, 0.0), vec3(0.86, -0.84, 0.0), 0.135);
        return smin(min(r, g), h, 0.10);
    }
    if (id == 5)
        return rbox(p, vec3(0.98, 0.70, 0.22), 0.20);
    if (id == 6) {
        vec2 e = rot(0.75) * p.xy;
        float r = length(vec2(length(p.xy) - 0.68, p.z)) - 0.155;
        float ang = atan(e.y, e.x);
        float cut = max(-e.y, dot(e, vec2(-sin(0.98), cos(0.98))));
        r = smax(r, -cut, 0.07);
        vec2 a = vec2(abs(e.x - 0.68), e.y + 0.05);
        float head = max(dot(a, vec2(0.80, 0.60)) - 0.225, -a.y);
        vec2 w = vec2(head, abs(p.z) - 0.10);
        head = min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - 0.055;
        return min(smin(r, head, 0.05), length(p) - 0.21) * 0.9;
    }
    if (id == 7) {
        p.xy = rot(-0.62) * p.xy;
        vec3 q = p;
        q.y += 0.34 * q.x * q.x - 0.22;
        float bar = rbox(q, vec3(0.84, 0.15, 0.19), 0.13);
        q = p;
        q.x = abs(q.x) - 0.76;
        q.xy = rot(0.22) * q.xy;
        float cup = rbox(q - vec3(0.02, -0.26, 0.0), vec3(0.27, 0.21, 0.27), 0.12);
        return smin(bar, cup, 0.16) * 0.85;
    }
    if (id == 8)
        return rbox(p, vec3(0.50, 0.99, 0.11), 0.105);
    return wings(p);
}

float map(vec3 p) {
    int a = int(from + 0.5), b = int(to + 0.5);
    if (m <= 0.001)
        return shape(a, p);
    if (m >= 0.999)
        return shape(b, p);
    float k = m * m * (3.0 - 2.0 * m);
    float w = sin(PI * m);
    float wob = 0.035 * w * (sin(p.x * 5.0 + t * 5.0) + sin(p.y * 6.0 - t * 4.0) + sin(p.z * 5.5 + t * 3.0));
    float d = mix(shape(a, p), shape(b, p), k);
    return mix(d, length(p) - 0.66, w * 0.72) + wob;
}

vec3 normal(vec3 p, float e) {
    vec2 k = vec2(1.0, -1.0);
    return normalize(k.xyy * map(p + k.xyy * e) + k.yyx * map(p + k.yyx * e) + k.yxy * map(p + k.yxy * e) + k.xxx * map(p + k.xxx * e));
}

float glyph(int id, vec2 p) {
    if (id == 1) {
        float r = length(p);
        float a = atan(p.y, p.x);
        float iris = smoothstep(0.36, 0.32, r) * smoothstep(0.13, 0.17, r);
        return iris * (0.55 + 0.45 * sin(a * 22.0 + sin(a * 5.0) * 2.0 + r * 9.0)) + 0.8 * exp(-abs(r - 0.345) * 60.0);
    }
    if (id == 5) {
        float d = min(seg(p, vec2(-0.56, 0.24), vec2(-0.30, 0.0)), seg(p, vec2(-0.56, -0.24), vec2(-0.30, 0.0)));
        float c = seg(p, vec2(-0.08, -0.24), vec2(0.24, -0.24));
        c = mix(1.0, c, step(0.0, sin(t * 3.4)));
        return smoothstep(0.055, 0.035, min(d, c)) + 0.35 * exp(-min(d, c) * 14.0);
    }
    if (id == 8) {
        float y = 0.0;
        for (int i = 0; i < 3; i++) {
            float w = 0.10 + 0.05 * float(i);
            y = max(y, smoothstep(0.030, 0.018, abs(length(p - vec2(0.0, -0.30)) - w * 1.7 - 0.02)) * step(abs(atan(p.x, p.y + 0.30)), 0.72) * (0.45 + 0.55 * sin(t * 2.4 - float(i) * 0.9)));
        }
        return y + smoothstep(0.055, 0.04, length(p - vec2(0.0, -0.30)));
    }
    if (id == 7) {
        float r = length(p);
        return 0.35 * exp(-abs(fract(r * 2.2 - t * 0.55) - 0.5) * 16.0) * exp(-r * 1.6);
    }
    return 0.0;
}

float soft(vec2 p, vec2 b, float s) {
    vec2 d = abs(p) - b;
    return smoothstep(s, -s, max(d.x, d.y));
}

vec3 env(vec3 d) {
    vec3 c = mix(vec3(0.010, 0.010, 0.016), vec3(0.050, 0.046, 0.066), 0.5 + 0.5 * d.y);
    vec2 u = vec2(atan(d.x, -d.z), asin(clamp(d.y, -1.0, 1.0)));
    c += vec3(1.0, 0.96, 0.92) * 3.4 * soft(u - vec2(-2.25, 0.62), vec2(0.30, 0.34), 0.10);
    c += vec3(0.95, 0.97, 1.0) * 1.7 * soft(u - vec2(2.35, 0.10), vec2(0.07, 0.95), 0.06);
    c += tone.rgb * 1.5 * soft(u - vec2(0.9, -0.15), vec2(0.45, 0.60), 0.35);
    c += tone2.rgb * 1.1 * soft(u - vec2(-0.7, -0.45), vec2(0.55, 0.35), 0.35);
    c += tone.rgb * 0.30 * exp(-abs(d.y + 0.12) * 7.0);
    return c;
}

float hash(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }

void main() {
    vec2 px = qt_TexCoord0 * size;
    vec2 uv = (px - at) / rad;
    uv.y = -uv.y;

    float halo = exp(-dot(uv, uv) * 0.42);
    vec3 col = (tone.rgb * 0.115 * halo + tone2.rgb * 0.045 * exp(-dot(uv - vec2(-1.4, 1.0), uv - vec2(-1.4, 1.0)) * 0.22)) * lum;
    float alpha = shade;

    float reach = mix(1.30, 1.98, max(to > 8.5 ? m : 0.0, from > 8.5 ? 1.0 - m : 0.0));
    float cd = 5.2;
    vec3 ro = vec3(0.0, 0.0, cd);
    vec3 rd = normalize(vec3(uv, -cd));

    float bb = dot(ro, rd), cc = dot(ro, ro) - reach * reach;
    float disc = bb * bb - cc;
    if (disc > 0.0 && lum > 0.001) {
        float ya = 0.42 * sin(t * 0.42) + tilt.x * 0.45 + turn;
        float xa = 0.12 * sin(t * 0.33 + 1.0) + tilt.y * 0.30;
        mat3 M = mat3(1.0, 0.0, 0.0, 0.0, cos(xa), sin(xa), 0.0, -sin(xa), cos(xa))
               * mat3(cos(ya), 0.0, -sin(ya), 0.0, 1.0, 0.0, sin(ya), 0.0, cos(ya));
        vec3 o = ro * M, d = rd * M;
        float s = -bb - sqrt(disc), end = -bb + sqrt(disc);
        float pix = 1.0 / rad;
        float near = 1e3, nearS = s;
        bool hit = false;
        for (int i = 0; i < 72; i++) {
            float h = map(o + d * s);
            if (h < near) { near = h; nearS = s; }
            if (h < 0.0012) { hit = true; break; }
            s += h * 0.86;
            if (s > end) break;
        }
        float cover = hit ? 1.0 : smoothstep(1.5 * pix, 0.0, near);
        if (cover > 0.0) {
            vec3 p = o + d * (hit ? s : nearS);
            vec3 n = normal(p, 0.009);
            float fres = 0.04 + 0.96 * pow(1.0 - max(dot(n, -d), 0.0), 5.0);
            vec3 refl = env(M * reflect(d, n));

            vec3 rf = refract(d, n, 1.0 / 1.34);
            float q = 0.03, wet = 0.0;
            float level = mix(-1.0, 1.0, fill) * mix(tall(int(from + 0.5)), tall(int(to + 0.5)), m);
            float glow = 0.0;
            vec3 r = p;
            float st = 0.0;
            for (int i = 0; i < 26; i++) {
                r = p + rf * q;
                float h = -map(r);
                if (h < 0.002 && i > 1) break;
                st = max(h * 0.9, 0.022);
                float wy = level + 0.030 * sin(r.x * 5.0 + t * 1.7) + 0.022 * sin(r.z * 6.0 - t * 1.3);
                float u = smoothstep(0.03, -0.03, r.y - wy);
                wet += u * st;
                glow += exp(-abs(r.y - wy) * 26.0) * st;
                q += st;
            }
            vec3 n2 = -normal(r, 0.022);
            vec3 out3 = refract(rf, n2, 1.34);
            if (dot(out3, out3) < 0.01) out3 = reflect(rf, n2);
            vec3 back = env(M * out3);

            vec3 body = back * exp(-q * (vec3(1.0) - tone.rgb) * 0.85);
            vec3 wetTone = mix(tone.rgb, tone2.rgb, clamp(0.5 - 0.45 * p.y, 0.0, 1.0));
            float w = 1.0 - exp(-wet * 3.6);
            body *= mix(0.62, 1.0, fill);
            body = mix(body, wetTone * (0.80 + 0.70 * dot(back, vec3(0.33))), w * 0.90);
            body += tone.rgb * glow * 1.2 * smoothstep(0.0, 0.04, fill) * smoothstep(1.0, 0.97, fill);
            float soar = max(to > 8.5 ? m : 0.0, from > 8.5 ? 1.0 - m : 0.0);
            vec3 inner = mix(tone2.rgb, tone.rgb, clamp(0.5 + 0.6 * n.y, 0.0, 1.0));
            body = max(body, inner * mix(0.24, 0.30 + 0.62 * pow(0.5 + 0.5 * dot(M * n, normalize(vec3(-0.35, 0.75, 0.55))), 1.6), soar));
            body += tone.rgb * 0.10 * q;

            int ga = m > 0.5 ? int(to + 0.5) : int(from + 0.5);
            float gk = abs(2.0 * m - 1.0);
            if (abs(rf.z) > 0.02) {
                float z = -p.z / rf.z;
                if (z > 0.0 && z < q + 0.05)
                    body += mix(vec3(1.0), tone.rgb, 0.35) * 1.25 * glyph(ga, (p + rf * z).xy) * gk * gk;
            }

            vec3 g = mix(body, refl, clamp(fres, 0.0, 1.0)) + refl * 0.10;
            float rim = pow(1.0 - max(dot(n, -d), 0.0), 3.0);
            g += tone.rgb * rim * mix(0.42, 0.95, soar);
            g = g / (1.0 + 0.32 * g);
            col = mix(col, g * lum, cover);
            alpha = mix(alpha, 1.0, cover * lum);
        }
    }
    col += (hash(px) - 0.5) / 255.0 * 1.5 * lum;
    col = max(col, 0.0);
    fragColor = vec4(min(col, vec3(1.0)) , clamp(max(alpha, max(col.r, max(col.g, col.b))), 0.0, 1.0)) * qt_Opacity;
}
