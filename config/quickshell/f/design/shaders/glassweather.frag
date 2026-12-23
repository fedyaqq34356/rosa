#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float rad;
    float t;
    float rain;
    float frost;
    float mist;
    float bolt;
    vec2 view;
};
float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}
vec2 h2(vec2 p) {
    vec2 q = fract(p * vec2(0.1031, 0.1030) + 0.137);
    q += dot(q, q.yx + 33.33);
    return fract(vec2((q.x + q.y) * q.y * 7.13, (q.x + q.y) * q.x * 9.71));
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h2(i).x, h2(i + vec2(1.0, 0.0)).x, f.x), mix(h2(i + vec2(0.0, 1.0)).x, h2(i + vec2(1.0, 1.0)).x, f.x), f.y);
}
vec2 bead(vec2 q, float r) {
    float l = length(q);
    float in_ = smoothstep(r + 0.6, r - 0.6, l);
    vec2 n = q / max(r, 0.01);
    float glint = exp(-dot(n - vec2(-0.32, -0.42), n - vec2(-0.32, -0.42)) * 9.0);
    float bow = smoothstep(0.45, 0.95, length(n)) * max(0.0, dot(normalize(n + 0.0001), vec2(0.35, 0.94)));
    return vec2(in_ * (glint * 0.95 + bow * 0.55), in_);
}
vec2 still(vec2 p, float cell, float big, float sp, float seed) {
    vec2 g = p / cell, id = floor(g), a = h2(id + seed), b = h2(id + seed + 41.0);
    vec2 c = (0.28 + 0.44 * a) * cell;
    float life = fract(b.x + t * sp);
    float grow = smoothstep(0.0, 0.35, life) * (1.0 - smoothstep(0.90, 1.0, life));
    float r = (0.9 + big * b.y * b.y) * grow * step(b.x, 0.25 + 0.65 * rain);
    return r < 0.35 ? vec2(0.0) : bead(p - id * cell - c, r);
}
vec2 run(vec2 p, float cell, float seed) {
    float id = floor(p.x / cell);
    vec2 a = h2(vec2(id, seed));
    float turn = floor(1.0 + a.x * 2.99);
    float u = fract(a.y + t * turn);
    float y = mix(-14.0, view.y + 60.0, u * u * (3.0 - 2.0 * u));
    float x = (id + 0.25 + 0.5 * a.x) * cell + 1.6 * sin(y * 0.09 + a.y * 20.0);
    float on = step(a.y, 0.20 + 0.60 * rain);
    vec2 d = bead(vec2(p.x - x, (p.y - y) * 0.82), 2.5) * on;
    float up = y - p.y;
    float tail = exp(-(p.x - x) * (p.x - x) / 1.1) * smoothstep(0.0, 3.0, up) * exp(-up / 16.0) * on;
    return vec2(max(d.x, tail * 0.20), max(d.y, tail * 0.3));
}
void main() {
    vec2 p = qt_TexCoord0 * view;
    float d = box(p - view * 0.5, view * 0.5, rad);
    float in_ = smoothstep(0.0, -1.6, d);
    float c = 0.0;
    vec3 tint = vec3(0.80, 0.89, 1.0);
    if (rain > 0.01) {
        vec2 s = still(p, 17.0, 1.7, 1.0, 3.0);
        vec2 b = still(p + 5.0, 23.0, 2.6, 1.0, 17.0);
        vec2 m = run(p, 38.0, 7.0);
        c = max(max(s.x * 0.42, b.x * 0.62), m.x * 0.80) * min(1.0, rain * 2.0);
    }
    float ice = 0.0;
    if (frost > 0.01) {
        float n = noise(p * 0.11) * 0.6 + noise(p * 0.27) * 0.4;
        float deep = frost * (5.0 + 13.0 * n * n);
        float body = smoothstep(deep, deep * 0.15, -d);
        float ax = noise(vec2(p.x * 0.9 + p.y * 0.5, p.y * 0.12 - p.x * 0.06) + 5.0);
        float bx = noise(vec2(p.x * 0.5 - p.y * 0.9, p.y * 0.10 + p.x * 0.10) + 31.0);
        float needle = pow(max(ax, bx), 3.0);
        float wink = pow(noise(p * 1.3 + 9.0), 9.0) * (0.5 + 0.5 * sin(t * 2.0 + p.x * 0.7));
        ice = body * (0.10 + 0.55 * needle + 1.4 * wink);
    }
    vec2 fp = vec2(p.x * 0.8 + p.y * 0.35, p.y * 1.1 - p.x * 0.22) * 0.024 + vec2(sin(t), cos(t)) * 0.45;
    float haze = noise(fp) * 0.55 + noise(fp * 2.1 + 7.0 - vec2(cos(t), sin(t)) * 0.3) * 0.30 + noise(fp * 4.3 + 3.0) * 0.15;
    float fog = mist * (0.03 + 0.20 * haze * haze);
    float a = clamp(c + ice + fog, 0.0, 1.0) * in_;
    vec3 col = tint * a + vec3(0.72, 0.78, 1.0) * bolt * (0.30 + 0.5 * exp(d / 7.0)) * in_;
    col = clamp(col, vec3(0.0), vec3(1.0));
    fragColor = vec4(col, clamp(max(col.r, max(col.g, col.b)) * 0.8, 0.0, 1.0)) * qt_Opacity;
}
