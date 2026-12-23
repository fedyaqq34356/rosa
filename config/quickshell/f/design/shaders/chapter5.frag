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
    float clipK;
    vec4 clipAt;
};
layout(binding = 1) uniform sampler2D clip;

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

float disc3(vec3 p, float r, float h, float e) {
    vec2 q = vec2(length(p.xz) - r + e, abs(p.y) - h + e);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - e;
}

float tri(vec2 p, float r) {
    p.x = abs(p.x);
    return max(p.x * 0.8660254 + p.y * 0.5, -p.y) - r * 0.5;
}
vec3 star(float i) {
    float a = i * 1.05 + 0.4;
    return vec3(-0.92 + 0.306 * i, 0.46 * sin(a * 1.9) + 0.20 * cos(i * 2.6), 0.28 * sin(i * 2.1));
}
float light(int id, vec3 p) {
    if (id <= 19) {
        float a = t * 0.38 + 0.6;
        vec3 c = vec3(cos(a) * 0.98, 0.30 * cos(a + 0.5), sin(a) * 0.92);
        float w = 0.014 * sin(p.x * 6.0 + t) * sin(p.y * 5.0 - t * 0.8);
        float neck = 0.10 + 0.16 * (0.5 + 0.5 * sin(t * 0.55));
        return smin(length(p) - 0.66 + w, length(p - c) - 0.235, neck) * 0.92;
    }
    if (id == 20) {
        p.xy = rot(t * 0.10) * p.xy;
        float l = length(p.xy);
        float sec = 0.5235988;
        float a = atan(p.y, p.x);
        float n = floor(a / sec + 0.5);
        float u = a - n * sec;
        vec3 q = vec3(l * cos(u), l * sin(u), p.z);
        float big = 0.5 + 0.5 * cos(n * PI);
        float len = 0.90 + 0.13 * big + 0.035 * sin(t * 1.4 + big * 2.4);
        float h = clamp((q.x - 0.72) / (len - 0.72), 0.0, 1.0);
        float ray = length(q - vec3(mix(0.72, len, h), 0.0, 0.0)) - mix(0.072, 0.050, h);
        return min(length(p) - 0.53, ray) * 0.85;
    }
    if (id == 21) {
        float a = atan(p.y, p.x);
        float r = 0.085 + 0.060 * (0.5 + 0.5 * cos(a - 0.85));
        float ring = length(vec2(length(p.xy) - 0.86, p.z)) - r;
        float moon = disc3(p.xzy - vec3(0.0, 0.10, 0.0), 0.62, 0.13, 0.125);
        float d = min(ring, moon);
        for (int i = 0; i < 5; i++) {
            float k = -2.05 + 0.24 * float(i);
            float up = 0.5 + 0.5 * sin(t * 1.3 - float(i) * 0.7);
            d = smin(d, length(p - vec3(cos(k) * 0.90, sin(k) * 0.90, 0.16)) - 0.055 - 0.035 * up, 0.05);
        }
        return d * 0.88;
    }
    if (id == 22) {
        float d = 1e3;
        for (int i = 0; i < 7; i++) {
            float x = float(i) - 3.0;
            float env2 = 1.0 - 0.085 * x * x;
            float h = env2 * (0.20 + 0.52 * pow(0.5 + 0.5 * sin(t * 2.1 + x * 1.35), 1.4));
            vec3 q = p - vec3(x * 0.295, 0.0, 0.0);
            q.y -= clamp(q.y, -h, h);
            d = smin(d, length(q) - 0.112, 0.055);
        }
        return d * 0.92;
    }
    if (id == 23) {
        p.y += 0.03;
        float g = 0.010 * sin(p.y * 46.0) * smoothstep(0.02, 0.10, p.y) * smoothstep(0.78, 0.66, p.y);
        float head = cap(p, vec3(0.0, 0.16, 0.0), vec3(0.0, 0.64, 0.0), 0.325) + g;
        vec3 q = p - vec3(0.0, 0.16, 0.0);
        float arc = length(vec2(length(q.xy) - 0.56, q.z)) - 0.066;
        arc = smax(arc, q.y - 0.10, 0.06);
        float stem = cap(p, vec3(0.0, -0.44, 0.0), vec3(0.0, -0.84, 0.0), 0.070);
        float foot = disc3(p + vec3(0.0, 0.90, 0.0), 0.42, 0.075, 0.07);
        return min(head, smin(smin(arc, stem, 0.08), foot, 0.14)) * 0.85;
    }
    if (id == 24) {
        float ring = length(vec2(length(p.xy) - 0.90, p.z)) - 0.095;
        vec3 q = p;
        q.xy = rot(0.70 + 0.34 * sin(t * 0.9) * sin(t * 0.37)) * q.xy;
        float l = abs(q.y) / 0.74;
        float ndl = (max(abs(q.x) * 0.965 + abs(q.y) * 0.26 - 0.190, abs(q.z) - 0.125 * (1.0 - 0.75 * l)) - 0.018) * 0.85;
        float hub = length(p * vec3(1.0, 1.0, 0.85)) - 0.155;
        float d = smin(ndl, hub, 0.07);
        q = p;
        q.xy = abs(q.xy);
        q.xy = q.x > q.y ? q.xy : q.yx;
        return min(d, smin(ring, length(q - vec3(0.79, 0.0, 0.0)) - 0.060, 0.07)) * 0.85;
    }
    if (id == 25) {
        float bob = 0.030 * sin(t * 1.7);
        p.y -= bob - 0.04;
        float body = (length(p * vec3(0.72, 1.12, 0.95)) - 0.44) * 0.88;
        vec3 q = p;
        q.x = abs(q.x);
        float side = p.x < 0.0 ? -1.0 : 1.0;
        float d = body;
        for (int i = 0; i < 3; i++) {
            float k = float(i);
            float st = 0.035 * sin(t * 2.2 + k * 2.1 + side);
            vec3 a = vec3(0.40 - 0.05 * k, -0.16 - 0.04 * k, 0.12 - 0.15 * k);
            vec3 b = vec3(0.82 - 0.11 * k, -0.24 - 0.05 * k + st, 0.18 - 0.20 * k);
            vec3 c = vec3(0.98 - 0.17 * k, -0.62 - bob, 0.22 - 0.24 * k);
            d = smin(d, min(cap(q, a, b, 0.066), cap(q, b, c, 0.048)), 0.07);
        }
        float wave = 0.10 * sin(t * 1.3 + side * 0.9);
        vec3 e = vec3(0.86, 0.22 + wave, 0.26);
        d = smin(d, cap(q, vec3(0.48, 0.02, 0.18), e, 0.078), 0.08);
        vec3 w = q - e - vec3(0.02, 0.22, 0.02);
        w.xy = rot(-0.35) * w.xy;
        float claw = length(w * vec3(1.10, 0.92, 1.35)) - 0.225;
        float bite = max(abs(w.x + 0.02) - 0.55 * (w.y - 0.01), 0.01 - w.y);
        claw = smax(claw, -bite * 0.85, 0.05);
        d = smin(d, claw * 0.75, 0.06);
        float eye = min(cap(q, vec3(0.15, 0.30, 0.22), vec3(0.18, 0.53, 0.27), 0.040), length(q - vec3(0.18, 0.60, 0.28)) - 0.100);
        return smin(d, eye, 0.05) * 0.80;
    }
    if (id == 26) {
        vec3 q = p;
        q.xz = rot(0.25 * sin(t * 0.8)) * q.xz;
        float page = rbox(q, vec3(0.27, 0.36, 0.070), 0.062);
        page = smax(page, dot(q.xy, vec2(0.7071)) - 0.330, 0.03);
        float a = atan(p.y, p.x) - t * 0.14;
        float sec = 1.0471976;
        float n = floor(a / sec + 0.5);
        float u = a - n * sec;
        float l = length(p.xy);
        vec3 c = vec3(l * cos(u) - 0.88, l * sin(u), p.z);
        float beat = 0.5 + 0.5 * cos(n * sec - t * 1.1);
        float d = smin(length(c) - 0.150 - 0.050 * beat, length(vec2(l - 0.88, p.z)) - 0.040, 0.12);
        return min(page, d) * 0.85;
    }
    if (id == 27) {
        p.xy = rot(0.10 * sin(t * 0.6)) * p.xy;
        float l = length(p.xz);
        float y = abs(p.y);
        float r = 0.085 + 0.47 * smoothstep(0.02, 0.62, y);
        float glass = smax(l - r, y - 0.72, 0.10) * 0.66;
        float lid = disc3(vec3(p.x, y - 0.83, p.z), 0.66, 0.085, 0.08);
        float a = atan(p.z, p.x);
        float n = floor(a / 2.0943951 + 0.5) * 2.0943951;
        vec2 c = p.xz - vec2(cos(n), sin(n)) * 0.585;
        float post = max(length(c) - 0.040, y - 0.80);
        return min(glass, smin(lid, post, 0.05)) * 0.88;
    }
    if (id == 28) {
        p.y += 0.12;
        float b = tri(p.xy, 1.02);
        return (smax(b, abs(p.z) - 0.44, 0.09)) * 0.88;
    }
    if (id == 29) {
        float d = rbox(p + vec3(0.0, 0.80, 0.0), vec3(1.04, 0.070, 0.40), 0.065);
        for (int i = 0; i < 5; i++) {
            float k = float(i);
            float h = 0.56 + 0.085 * sin(k * 2.3 + 0.6);
            float up = i == 2 ? 0.26 * smoothstep(-0.2, 0.9, sin(t * 0.8)) : 0.0;
            vec3 q = p - vec3(-0.74 + 0.345 * k, -0.715 + h + up, 0.0);
            if (i == 4) {
                q.x -= 0.10;
                q.xy = rot(-0.20) * q.xy;
            }
            float b = rbox(q, vec3(0.140, h, 0.33), 0.055);
            b += 0.013 * smoothstep(0.030, 0.0, abs(abs(q.y) - h * 0.66)) * step(0.0, q.z);
            d = min(d, b);
        }
        return d * 0.85;
    }
    if (id == 30) {
        float body = rbox(p + vec3(0.0, 0.34, 0.0), vec3(0.66, 0.52, 0.27), 0.17);
        float key = min(length(p.xy + vec2(0.0, 0.25)) - 0.105, max(abs(p.x) - 0.045 + 0.10 * (p.y + 0.25), abs(p.y + 0.42) - 0.17));
        body = smax(body, -max(key, 0.06 - p.z), 0.04);
        float up = 0.085 * smoothstep(0.2, 0.9, sin(t * 0.7));
        vec3 q = p - vec3(0.0, 0.40 + up, 0.0);
        q.y -= clamp(q.y, -0.42, 0.0);
        float bow = length(vec2(length(q.xy) - 0.42, q.z)) - 0.098;
        return min(body, max(bow, -(p.y + 0.30))) * 0.88;
    }
    if (id == 31) {
        float d = 1e3;
        vec3 was = star(0.0);
        for (int i = 0; i < 7; i++) {
            float k = float(i);
            vec3 c = star(k);
            float tw = 0.5 + 0.5 * sin(t * 1.5 + k * 1.9);
            vec3 q = p - c;
            float r = 0.250 + 0.045 * tw + 0.05 * sin(k * 2.7);
            float up = (length(q * vec3(4.6, 1.0, 4.6)) - r) * 0.30;
            float ac = (length(q * vec3(1.0, 4.6, 4.6)) - r) * 0.30;
            float st = smin(smin(up, ac, 0.05), length(q) - r * 0.36, 0.05);
            d = min(d, smin(st, cap(p, was, c, 0.020), 0.05));
            was = c;
        }
        return d * 0.90;
    }
    float o = mix(1.02, 0.60, smoothstep(0.0, 1.0, wing));
    float R = 1.20;
    float lid = max(length(p - vec3(0.0, -o, 0.0)) - R, length(p - vec3(0.0, o, 0.0)) - R);
    lid = smax(lid, abs(p.z) - 0.30, 0.22);
    float ball = length(p - vec3(0.0, 0.0, 0.02)) - 0.47 * smoothstep(-0.2, 1.0, wing);
    float rim = abs(length(vec2(length(p.xy) - 0.47, p.z - 0.20))) - 0.03;
    return min(smin(lid, ball, 0.10), max(rim, 0.6 - wing)) * 0.85;
}

float tall(int id) {
    if (id == 19) return 0.72;
    if (id == 20) return 1.02;
    if (id == 21) return 0.98;
    if (id == 22) return 0.80;
    if (id == 23) return 0.98;
    if (id == 24) return 1.00;
    if (id == 25) return 0.72;
    if (id == 26) return 1.04;
    if (id == 27) return 0.92;
    if (id == 28) return 0.80;
    if (id == 29) return 0.88;
    if (id == 30) return 0.92;
    if (id == 31) return 0.74;
    if (id == 32) return 0.62;
    return 0.72;
}

float map(vec3 p) {
    int a = int(from + 0.5), b = int(to + 0.5);
    float da = 0.0, db = 0.0;
    for (int i = 0; i < 2; i++) {
        if (i == 0 && m >= 0.999) continue;
        if (i == 1 && m <= 0.001) continue;
        float d = light(i == 0 ? a : b, p);
        if (i == 0) da = d; else db = d;
    }
    if (m <= 0.001)
        return da;
    if (m >= 0.999)
        return db;
    float k = m * m * (3.0 - 2.0 * m);
    float w = sin(PI * m);
    float wob = 0.035 * w * (sin(p.x * 5.0 + t * 5.0) + sin(p.y * 6.0 - t * 4.0) + sin(p.z * 5.5 + t * 3.0));
    return mix(mix(da, db, k), length(p) - 0.66, w * 0.72) + wob;
}

vec3 normal(vec3 p, float e) {
    vec3 n = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec3 k = i == 0 ? vec3(1.0, -1.0, -1.0) : i == 1 ? vec3(-1.0, -1.0, 1.0) : i == 2 ? vec3(-1.0, 1.0, -1.0) : vec3(1.0);
        n += k * map(p + k * e);
    }
    return normalize(n);
}

float glyph(int id, vec2 p) {
    if (id == 28) {
        float v = smoothstep(0.022, 0.004, seg(p, vec2(-1.1, -0.30), vec2(-0.16, 0.06)));
        float a = atan(p.y - 0.06, p.x + 0.16);
        float fan = smoothstep(-0.62, -0.50, a) * smoothstep(0.02, -0.10, a) * step(-0.16, p.x);
        return v + fan * (0.45 + 0.35 * sin(a * 46.0 + t * 0.6)) * exp(-length(p - vec2(-0.16, 0.06)) * 0.7);
    }
    if (id == 32) {
        float r = length(p);
        float a = atan(p.y, p.x);
        float iris = smoothstep(0.42, 0.36, r) * smoothstep(0.13, 0.18, r);
        return wing * (iris * (0.55 + 0.45 * sin(a * 26.0 + sin(a * 6.0) * 2.0 + r * 11.0 - t * 0.4)) + 0.9 * exp(-abs(r - 0.41) * 55.0));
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

    float reach = 1.30;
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
            if (clipK > 0.001) {
                vec3 go = M * out3, ex = M * r;
                if (go.z < -0.05) {
                    vec2 h = ex.xy + go.xy * (-1.15 - ex.z) / go.z;
                    vec2 c = (at + vec2(h.x, -h.y) * rad - clipAt.xy) / clipAt.zw;
                    vec2 e = smoothstep(vec2(0.0), vec2(0.02), c) * smoothstep(vec2(1.0), vec2(0.98), c);
                    back = mix(back, back * 0.35 + textureLod(clip, clamp(c, 0.0, 1.0), 0.0).rgb * 1.05, e.x * e.y * clipK);
                }
            }

            vec3 body = back * exp(-q * (vec3(1.0) - tone.rgb) * 0.85);
            vec3 wetTone = mix(tone.rgb, tone2.rgb, clamp(0.5 - 0.45 * p.y, 0.0, 1.0));
            float w = 1.0 - exp(-wet * 3.6);
            body *= mix(0.62, 1.0, fill);
            body = mix(body, wetTone * (0.80 + 0.70 * dot(back, vec3(0.33))), w * mix(0.90, 0.42, clipK));
            body += tone.rgb * glow * 1.2 * smoothstep(0.0, 0.04, fill) * smoothstep(1.0, 0.97, fill);
            vec3 inner = mix(tone2.rgb, tone.rgb, clamp(0.5 + 0.6 * n.y, 0.0, 1.0));
            body = max(body, inner * 0.24);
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
            g += tone.rgb * rim * 0.42;
            g = g / (1.0 + 0.32 * g);
            col = mix(col, g * lum, cover);
            alpha = mix(alpha, 1.0, cover * lum);
        }
    }
    col += (hash(px) - 0.5) / 255.0 * 1.5 * lum;
    col = max(col, 0.0);
    fragColor = vec4(min(col, vec3(1.0)) , clamp(max(alpha, max(col.r, max(col.g, col.b))), 0.0, 1.0)) * qt_Opacity;
}
