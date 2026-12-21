#version 440

// Иконки питания из жидкости. Каждая фигура — SDF; при смене одна
// перетекает в другую волной по направлению выбора, с лёгкой рябью.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o powergoo.frag.qsb powergoo.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    float ia;
    float ib;
    float t;
    float dir;
    float time;
    float flood;
    vec4 colA;
    vec4 colB;
};

const float PI = 3.14159265;

float sdCap(vec2 p, vec2 a, vec2 b, float r) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h) - r;
}

float sdBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Дуга вокруг +y с полураствором a, толщиной rb, скруглённые концы.
float sdArc(vec2 p, float a, float ra, float rb) {
    vec2 sc = vec2(sin(a), cos(a));
    p.x = abs(p.x);
    return ((sc.y * p.x > sc.x * p.y) ? length(p - sc * ra) : abs(length(p) - ra)) - rb;
}

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

const float W = 0.095;

float lockIcon(vec2 p) {
    float body = sdBox(p - vec2(0.0, -0.26), vec2(0.52, 0.40), 0.14);
    float hole = length(p - vec2(0.0, -0.22)) - 0.085;
    hole = smin(hole, sdCap(p, vec2(0.0, -0.22), vec2(0.0, -0.40), 0.04), 0.06);
    body = max(body, -hole);
    float shackle = sdArc(p - vec2(0.0, 0.22), PI * 0.5, 0.32, W);
    shackle = min(shackle, sdCap(p, vec2(-0.32, 0.22), vec2(-0.32, 0.05), W));
    shackle = min(shackle, sdCap(p, vec2(0.32, 0.22), vec2(0.32, 0.05), W));
    return smin(body, shackle, 0.08);
}

float moonIcon(vec2 p) {
    float a = length(p - vec2(-0.08, -0.04)) - 0.62;
    float b = length(p - vec2(0.24, 0.20)) - 0.50;
    float m = max(a, -b);
    float s1 = length(p - vec2(0.50, 0.52)) - 0.075;
    float s2 = length(p - vec2(0.70, 0.20)) - 0.05;
    return smin(m, min(s1, s2), 0.05);
}

float exitIcon(vec2 p) {
    float d = sdCap(p, vec2(-0.12, 0.62), vec2(-0.58, 0.62), W);
    d = smin(d, sdCap(p, vec2(-0.58, 0.62), vec2(-0.58, -0.62), W), 0.04);
    d = smin(d, sdCap(p, vec2(-0.58, -0.62), vec2(-0.12, -0.62), W), 0.04);
    float ar = sdCap(p, vec2(-0.20, 0.0), vec2(0.66, 0.0), W);
    ar = smin(ar, sdCap(p, vec2(0.66, 0.0), vec2(0.38, 0.28), W), 0.05);
    ar = smin(ar, sdCap(p, vec2(0.66, 0.0), vec2(0.38, -0.28), W), 0.05);
    return min(d, ar);
}

float rebootIcon(vec2 p) {
    float R = 0.56;
    float g = PI / 6.0;
    float d = sdArc(vec2(p.x, -p.y), PI - g, R, W);
    vec2 E = R * vec2(cos(PI * 0.5 - g), sin(PI * 0.5 - g));
    vec2 tg = vec2(-sin(PI * 0.5 - g), cos(PI * 0.5 - g));
    vec2 rad = normalize(E);
    vec2 tip = E + tg * 0.06;
    float h = sdCap(p, tip, tip + normalize(-tg + rad) * 0.30, W);
    h = smin(h, sdCap(p, tip, tip + normalize(-tg - rad) * 0.30, W), 0.05);
    return smin(d, h, 0.05);
}

float powerIcon(vec2 p) {
    float d = sdArc(vec2(p.x, -p.y), PI - 0.62, 0.56, W);
    float bar = sdCap(p, vec2(0.0, 0.02), vec2(0.0, 0.74), W);
    return min(d, bar);
}

float icon(float fi, vec2 p) {
    int i = int(fi + 0.5);
    if (i == 0) return lockIcon(p);
    if (i == 1) return moonIcon(p);
    if (i == 2) return exitIcon(p);
    if (i == 3) return rebootIcon(p);
    return powerIcon(p);
}

float wave(vec2 p) {
    // Фронт перетекания идёт по направлению выбора, с изгибом.
    float s = dot(p, vec2(dir, 0.0)) * 0.42 + 0.08 * sin(p.y * 3.0 + time * 1.3);
    return smoothstep(0.0, 1.0, clamp(t * 1.7 - 0.35 - s, 0.0, 1.0));
}

float scene(vec2 p, out float e) {
    float m = sin(PI * clamp(t, 0.0, 1.0));
    // После перехода поверхность ещё дрожит и затихает, как вода.
    float after = max(t - 1.0, 0.0);
    float jig = (t > 1.0) ? sin(after * 42.0) * exp(-after * 9.0) * 0.022 : 0.0;
    float amp = 0.004 + 0.032 * m;
    vec2 q = p + amp * vec2(sin(p.y * 11.0 + time * 4.5), cos(p.x * 10.0 - time * 4.0))
               + 0.003 * vec2(sin(p.y * 5.0 - time * 1.7), cos(p.x * 4.0 + time * 1.3));
    q *= 1.0 + jig * vec2(1.0, -1.0);
    e = wave(p);
    float a = icon(ia, q);
    float b = icon(ib, q);
    float d = mix(a, b, e);
    // В середине перехода жидкость чуть разбухает и липнет.
    d = smin(d, min(a, b) + mix(1.5, 0.05, m), 0.10 * m + 0.001);
    return d - flood;
}

void main() {
    float S = min(size.x, size.y);
    vec2 p = (qt_TexCoord0 * size - size * 0.5) / S * 2.2;
    p.y = -p.y;
    float px = 2.2 / S;

    float e;
    float d = scene(p, e);
    vec4 col = mix(colA, colB, e);

    float cov = 1.0 - smoothstep(-px, px, d);

    // Высота капли: от края к середине струи, нормаль — по градиенту.
    float dx, dy, ee;
    float hx = scene(p + vec2(px * 1.5, 0.0), ee) - d;
    float hy = scene(p + vec2(0.0, px * 1.5), ee) - d;
    float depth = clamp(-d / W, 0.0, 1.0);
    float bulge = sqrt(1.0 - (1.0 - depth) * (1.0 - depth));
    vec3 n = normalize(vec3(-hx, -hy, px * 1.5 * (0.35 + bulge)));
    if (depth >= 1.0)
        n = vec3(0.0, 0.0, 1.0);
    vec3 L = normalize(vec3(-0.5 + 0.08 * sin(time * 0.7), 0.65, 0.75));
    vec3 L2 = normalize(vec3(0.6, -0.5, 0.6));
    vec3 V = vec3(0.0, 0.0, 1.0);
    float diff = clamp(dot(n, L), 0.0, 1.0);
    float spec = pow(clamp(dot(reflect(-L, n), V), 0.0, 1.0), 70.0);
    float spec2 = pow(clamp(dot(reflect(-L2, n), V), 0.0, 1.0), 26.0);
    float fres = pow(1.0 - clamp(n.z, 0.0, 1.0), 1.6);

    // Вода: тело прозрачное, цвет и свет собираются на краях.
    vec3 body = col.rgb * (0.36 + 0.32 * diff);
    vec3 rgb = body + col.rgb * fres * 1.2 + vec3(0.9) * fres * 0.25
             + vec3(1.0) * spec * 1.2 + col.rgb * spec2 * 0.35;
    float alpha = clamp(0.48 + 0.55 * fres + spec + 0.3 * spec2, 0.0, 1.0);

    float edge = 1.0 - smoothstep(0.75, 1.08, max(abs(p.x), abs(p.y)) / 1.1);
    float glow = exp(-max(d, 0.0) / 0.13) * 0.40 * (1.0 - cov) * edge;

    fragColor = (vec4(rgb, 1.0) * alpha * cov + vec4(col.rgb, 1.0) * glow) * qt_Opacity;
}
