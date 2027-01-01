#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 hands;
    vec4 feet;
    vec4 head;
    vec4 eyes;
    float hue;
    float squash;
};
float ball(vec3 p, vec3 r) {
    float k = length(p / r);
    return k * (k - 1.0) / max(length(p / (r * r)), 0.001);
}
float limb(vec3 p, vec3 a, vec3 b, float ra, float rb) {
    vec3 v = p - a;
    vec3 w = b - a;
    float h = clamp(dot(v, w) / max(dot(w, w), 0.0001), 0.0, 1.0);
    return length(v - w * h) - mix(ra, rb, h);
}
float melt(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}
vec2 spin(vec2 v, float a) {
    float s = sin(a);
    float c = cos(a);
    return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}
vec3 skull(vec3 p) {
    vec3 q = p - vec3(0.0, -0.02, 0.0);
    q.xy = spin(q.xy, head.x);
    q.xz = spin(q.xz, head.y);
    q.yz = spin(q.yz, head.z);
    return q - vec3(0.0, 0.33, 0.06);
}
vec3 joint(vec3 a, vec3 b, float reach, vec3 way) {
    float d = length(b - a);
    return (a + b) * 0.5 + way * sqrt(max(reach * reach - d * d * 0.25, 0.0));
}
float face(vec3 q) {
    float m = ball(q - vec3(0.0, -0.13, 0.27), vec3(0.235, 0.165, 0.17));
    m = melt(m, ball(q - vec3(-0.115, 0.075, 0.245), vec3(0.135, 0.145, 0.12)), 0.05);
    return melt(m, ball(q - vec3(0.115, 0.075, 0.245), vec3(0.135, 0.145, 0.12)), 0.05);
}
float maw(vec3 q) {
    float o = head.w;
    return ball(q - vec3(0.0, -0.17 - 0.035 * o, 0.43), vec3(0.135 - 0.02 * o, 0.014 + 0.115 * o, 0.15));
}
float fur(vec3 p, vec3 q) {
    float d = ball(q, vec3(0.355, 0.335, 0.32));
    d = melt(d, ball(q - vec3(0.0, 0.33, 0.02), vec3(0.05, 0.10, 0.05)), 0.10);
    float side = abs(q.x);
    float ear = ball(vec3(side - 0.385, q.y - 0.03, q.z + 0.02), vec3(0.15, 0.165, 0.065));
    ear = max(ear, -ball(vec3(side - 0.395, q.y - 0.03, q.z - 0.06), vec3(0.095, 0.11, 0.06)));
    d = melt(d, ear, 0.04);
    float b = ball(p - vec3(0.0, -0.36, 0.0), vec3(0.29, 0.37, 0.25));
    d = melt(d, b, 0.10);
    d = melt(d, limb(p, vec3(0.0, -0.20, 0.0), vec3(0.0, 0.10, 0.02), 0.15, 0.13), 0.09);
    vec3 sl = vec3(-0.22, -0.13, 0.02);
    vec3 sr = vec3(0.22, -0.13, 0.02);
    vec3 hl = vec3(hands.xy, 0.20);
    vec3 hr = vec3(hands.zw, 0.20);
    vec3 el = joint(sl, hl, 0.37, normalize(vec3(-0.85, -0.35, -0.15)));
    vec3 er = joint(sr, hr, 0.37, normalize(vec3(0.85, -0.35, -0.15)));
    float a = min(limb(p, sl, el, 0.085, 0.068), limb(p, el, hl, 0.068, 0.062));
    a = min(a, min(limb(p, sr, er, 0.085, 0.068), limb(p, er, hr, 0.068, 0.062)));
    vec3 fl = vec3(feet.xy, 0.16);
    vec3 fr = vec3(feet.zw, 0.16);
    vec3 nl = joint(vec3(-0.15, -0.58, 0.05), fl, 0.28, normalize(vec3(-0.75, 0.45, 0.5)));
    vec3 nr = joint(vec3(0.15, -0.58, 0.05), fr, 0.28, normalize(vec3(0.75, 0.45, 0.5)));
    a = min(a, min(limb(p, vec3(-0.15, -0.58, 0.05), nl, 0.105, 0.08), limb(p, nl, fl, 0.08, 0.062)));
    a = min(a, min(limb(p, vec3(0.15, -0.58, 0.05), nr, 0.105, 0.08), limb(p, nr, fr, 0.08, 0.062)));
    d = melt(d, a, 0.05);
    float w = sin(t * 2.1) * 0.07;
    float l = 9.0;
    vec3 a0 = vec3(0.08, -0.64, -0.16);
    for (int i = 1; i < 10; i++) {
        float k = float(i) / 9.0;
        float g = -1.35 + k * 4.9;
        float m = 0.33 - 0.17 * k;
        vec3 a1 = vec3(0.47 + 0.10 * k + m * sin(g + 0.2) + w * k, -0.44 + 0.20 * k - m * cos(g + 0.2), -0.18);
        l = melt(l, limb(p, a0, a1, 0.056 - 0.018 * (k - 0.11), 0.056 - 0.018 * k), 0.02);
        a0 = a1;
    }
    return melt(d, l, 0.03);
}
float skin(vec3 p, vec3 q) {
    float d = face(q);
    d = min(d, ball(p - vec3(hands.xy, 0.21), vec3(0.092, 0.092, 0.075)));
    d = min(d, ball(p - vec3(hands.zw, 0.21), vec3(0.092, 0.092, 0.075)));
    d = min(d, ball(p - vec3(feet.x - 0.03, feet.y, 0.22), vec3(0.125, 0.065, 0.12)));
    d = min(d, ball(p - vec3(feet.z + 0.03, feet.w, 0.22), vec3(0.125, 0.065, 0.12)));
    return min(d, ball(p - vec3(0.0, -0.40, 0.10), vec3(0.20, 0.27, 0.185)));
}
vec3 eyeAt(float s) { return vec3(0.118 * s, 0.085, 0.300); }
float eye(vec3 q) {
    return length(vec3(abs(q.x), q.yz) - eyeAt(1.0)) - 0.088;
}
float map(vec3 p) {
    vec3 q = skull(p);
    float d = melt(fur(p, q), skin(p, q), 0.018);
    d = max(d, -maw(q));
    return min(d, eye(q));
}
vec3 rainbow(float x) { return 0.5 + 0.5 * cos(6.28318 * (vec3(x) + vec3(0.0, 0.33, 0.67))); }
vec3 room(vec3 r) {
    float top = smoothstep(0.30, 0.85, r.y) * smoothstep(1.0, 0.25, abs(r.x + 0.15));
    float side = smoothstep(0.22, 0.03, abs(abs(r.x) - 0.78)) * smoothstep(0.9, 0.2, abs(r.y));
    float low = smoothstep(0.35, 0.95, -r.y);
    vec3 a = mix(vec3(0.95, 0.97, 1.0), 0.35 + rainbow(hue + 0.05), eyes.w * 0.55);
    vec3 b = mix(vec3(0.75, 0.82, 1.0), 1.25 * rainbow(hue + 0.38 + r.y * 0.25), eyes.w);
    vec3 c = mix(vec3(0.35, 0.40, 0.55), 1.1 * rainbow(hue + 0.70), eyes.w);
    return a * top * 1.7 + b * side * 1.25 + c * low * 0.6;
}
void main() {
    vec2 uv = (qt_TexCoord0 - 0.5) * vec2(2.8, -2.8);
    uv.x *= size.x / size.y;
    uv.y += -0.02;
    float sy = 1.0 + squash;
    vec3 ro = vec3(uv.x * sqrt(sy), (uv.y + 1.0) / sy - 1.0, 1.4);
    float px = 2.8 / size.y;
    float z = 0.0;
    float near = 9.0;
    float d = 1.0;
    for (int i = 0; i < 56; i++) {
        d = map(ro - vec3(0.0, 0.0, z));
        near = min(near, d);
        if (d < 0.0012 || z > 2.4) break;
        z += d * 0.86;
    }
    float hit = d < 0.012 ? 1.0 : 0.0;
    float a = max(hit, clamp(1.0 - near / (px * 1.4), 0.0, 1.0));
    if (a < 0.003) { fragColor = vec4(0.0); return; }
    vec3 p = ro - vec3(0.0, 0.0, z);
    if (hit < 0.5) p = ro - vec3(0.0, 0.0, min(z, 1.4));
    vec2 e = vec2(1.0, -1.0) * 0.0022;
    vec3 n = normalize(e.xyy * map(p + e.xyy) + e.yyx * map(p + e.yyx) + e.yxy * map(p + e.yxy) + e.xxx * map(p + e.xxx) + vec3(0.0, 0.0, 0.00001));
    vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
    float rim = clamp(1.0 - n.z, 0.0, 1.0);
    vec3 q = skull(p);
    float fd = fur(p, q);
    float sd = skin(p, q);
    float occ = clamp(0.35 + map(p + n * 0.10) * 6.5, 0.35, 1.0);
    vec3 c = room(r) * (0.34 + 0.90 * rim * rim) + vec3(0.012);
    c += vec3(1.0) * pow(clamp(dot(r, normalize(vec3(-0.45, 0.62, 0.64))), 0.0, 1.0), 60.0) * 0.9;
    c += rainbow(hue + rim * 0.9 + p.y * 0.25) * rim * rim * 0.55 * eyes.w;
    vec3 warm = mix(vec3(0.72, 0.50, 0.36), 0.30 + 0.70 * rainbow(hue + 0.12), eyes.w * 0.55);
    float light = clamp(0.30 + 0.60 * dot(n, normalize(vec3(-0.25, 0.75, 0.6))), 0.0, 1.0);
    vec3 pale = warm * light + room(r) * (0.11 + 0.60 * rim * rim);
    vec2 nose = vec2(abs(q.x) - 0.030, q.y + 0.055);
    pale *= 1.0 - 0.8 * smoothstep(0.022, 0.010, length(nose)) * step(0.2, q.z);
    c = mix(c, pale, smoothstep(-0.006, 0.006, fd - sd));
    float md = maw(q);
    if (md < 0.012 && q.z > 0.1) {
        float deep = smoothstep(0.012, -0.004, md);
        vec3 red = vec3(0.30, 0.02, 0.05) + vec3(0.75, 0.16, 0.22) * smoothstep(-0.20, -0.30, q.y) * head.w;
        float up = smoothstep(0.020, 0.012, abs(q.y + 0.17 - 0.075 * head.w)) * step(abs(q.x), 0.085) * smoothstep(0.25, 0.6, head.w);
        c = mix(c, mix(red * 0.6, vec3(0.95), up), deep);
    }
    if (eye(q) < 0.004) {
        float s = q.x < 0.0 ? -1.0 : 1.0;
        vec3 v = normalize(q - eyeAt(s));
        vec2 g = v.xy - eyes.xy * 0.55;
        float w = length(g);
        float big = 0.40 + 0.22 * eyes.w;
        vec3 white = vec3(0.96) * (0.55 + 0.45 * n.y * 0.5 + 0.35);
        float ring = 0.5 + 0.5 * cos(w * 38.0 - t * 5.0);
        vec3 iris = mix(vec3(0.02), rainbow(hue + 0.5 + w) * ring, eyes.w * smoothstep(0.12, 0.2, w));
        c = mix(white, iris, smoothstep(big + 0.05, big - 0.03, w));
        c += vec3(1.0) * smoothstep(0.17, 0.10, length(v.xy - vec2(-0.32, 0.40)));
        float lid = v.y - 1.05 + 2.1 * eyes.z;
        c = mix(c, warm * light * 0.8, smoothstep(-0.05, 0.05, lid));
    }
    c *= occ;
    c = 1.0 - exp(-c * 1.35);
    fragColor = vec4(max(c, vec3(0.0)) * a, a) * qt_Opacity;
}
