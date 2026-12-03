#version 440

// Переходы обоев поверх старых (старые видны сквозь прозрачное).
// mode 1 — чернила: растекаются от точки клика рваной кромкой, у кромки
//          краска темнее и в ней видны капилляры.
// mode 2 — колонии: клетки прорастают из нескольких зёрен и сливаются.
// mode 3 — соты: шестиугольники переворачиваются волной от точки клика.
// mode 4 — рябь: обои падают каплей, кольца расходятся с преломлением.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o walltrans.frag.qsb walltrans.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D source;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 picSize;
    vec2 sink;
    float progress;
    float mode;
    float seed;
    vec4 tone;
};

const float PI = 3.14159265;

vec3 pick(vec2 p) {
    float s = max(size.x / picSize.x, size.y / picSize.y);
    vec2 uv = ((p - size * 0.5) / s + picSize * 0.5) / picSize;
    return texture(source, clamp(uv, 0.0, 1.0)).rgb;
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.3) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * noise(p);
        p = p * 2.07 + vec2(13.7, 7.1);
        a *= 0.5;
    }
    return v;
}

vec4 ink(vec2 p, float e, float S, float rmax) {
    float r = length(p - sink);
    float n = fbm(p / (210.0 * S) + seed * 3.0);
    float n2 = fbm(p / (38.0 * S) + 9.0);
    float f = r / rmax * 0.78 + (n - 0.5) * 0.55 + (n2 - 0.5) * 0.10;
    float front = e * 1.32 - 0.12;
    float d = (f - front) * rmax;
    float aa = 1.6 * S;
    float a = clamp(0.5 - d / aa, 0.0, 1.0);
    float rim = exp(min(d, 0.0) / (46.0 * S));
    vec3 col = pick(p + (vec2(n, n2) - 0.5) * rim * 26.0 * S);
    vec3 inkC = mix(vec3(0.02, 0.02, 0.04), tone.rgb * 0.25, 0.4);
    float vein = smoothstep(0.52, 0.60, fbm(p / (16.0 * S) + seed)) * rim;
    col = mix(col, inkC, clamp(rim * 0.75 + vein * 0.35, 0.0, 1.0) * (1.0 - e * e));
    float halo = exp(-max(d, 0.0) / (8.0 * S)) * (1.0 - a) * (1.0 - e);
    return vec4(col * a, a) + vec4(inkC * halo * 0.6, halo * 0.6) * (1.0 - a);
}

vec4 colonies(vec2 p, float e, float S) {
    float cs = 18.0 * S;
    vec2 cell = floor(p / cs);
    vec2 cc = (cell + 0.5) * cs;
    float arrive = 1e9;
    vec2 wob = (vec2(fbm(cc / (300.0 * S)), fbm(cc / (300.0 * S) + 5.0)) - 0.5) * 220.0 * S;
    for (int i = 0; i < 14; i++) {
        float fi = float(i);
        vec2 site = i == 0 ? sink
                  : vec2(hash(vec2(fi, 1.0)), hash(vec2(fi, 2.0))) * size;
        float t0 = i == 0 ? 0.0 : 0.08 + 0.42 * hash(vec2(fi, 3.0));
        float sp = (0.55 + 0.45 * hash(vec2(fi, 4.0))) * size.y * 1.1;
        arrive = min(arrive, t0 + length(cc + wob - site) / sp);
    }
    arrive = min(arrive, 0.86) + hash(cell) * 0.04;
    float k = clamp((e - arrive) / 0.07, 0.0, 1.0);
    if (k <= 0.0)
        return vec4(0.0);
    vec2 lp = abs(p - cc) / (cs * 0.5);
    float grow = mix(0.0, 1.06, 1.0 - pow(1.0 - k, 3.0));
    float sq = max(lp.x, lp.y);
    float rr = length(max(lp - (grow - 0.35), 0.0)) + min(max(lp.x, lp.y) - (grow - 0.35), 0.0) - 0.35;
    float a = clamp(0.5 - rr * cs * 0.5, 0.0, 1.0);
    if (k >= 1.0)
        a = 1.0;
    vec3 col = pick(p);
    col = mix(col, tone.rgb * 1.2 + 0.2, (1.0 - k) * 0.7);
    return vec4(col * a, a);
}

vec2 hexCenter(vec2 p, float R) {
    vec2 s = vec2(1.7320508, 1.0);
    vec2 h = s * 0.5;
    vec2 a = mod(p / R, s) - h;
    vec2 b = mod(p / R - h, s) - h;
    vec2 g = dot(a, a) < dot(b, b) ? a : b;
    return p - g * R;
}

vec4 hexes(vec2 p, float e, float S, float rmax) {
    float R = 46.0 * S;
    vec2 c = hexCenter(p, R);
    float arrive = length(c - sink) / rmax * 0.74 + hash(floor(c)) * 0.08;
    float k = clamp((e - arrive) / 0.18, 0.0, 1.0);
    if (k <= 0.0)
        return vec4(0.0);
    vec2 lp = p - c;
    float flip = sin(k * PI * 0.5);
    float tilt = cos(k * PI * 0.5);
    vec2 q = vec2(lp.x / max(flip, 0.02), lp.y);
    vec2 aq = abs(q) / R;
    float hd = max(aq.y, dot(aq, vec2(0.8660254, 0.5))) - 0.5 * 0.94;
    float a = clamp(0.5 - hd * R / 1.2, 0.0, 1.0);
    if (k >= 1.0)
        a = 1.0;
    vec3 col = pick(c + q);
    float shade = 0.75 + 0.25 * flip;
    col *= shade;
    col += (tone.rgb * 0.6 + 0.25) * tilt * 0.5;
    float edge = exp(-abs(hd) * R / (1.5 * S)) * (1.0 - k);
    col += vec3(edge * 0.8);
    return vec4(col * a, a);
}

vec4 ripple(vec2 p, float e, float S, float rmax) {
    vec2 dv = p - sink;
    float r = length(dv);
    vec2 n = dv / max(r, 1e-3);
    float ee = 1.0 - pow(1.0 - e, 2.2);
    float R = ee * rmax * 1.05;
    float d = r - R;
    float a = clamp(0.5 - d / (1.5 * S), 0.0, 1.0);
    float lens = exp(min(d, 0.0) / (120.0 * S));
    float w = sin(d / (16.0 * S) - e * 22.0) * lens * 14.0 * S * (1.0 - e);
    vec3 col = pick(p - n * (w + lens * 30.0 * S * (1.0 - e)));
    float crest = exp(-pow((d + 4.0 * S) / (3.0 * S), 2.0));
    col += crest * (vec3(0.6) + tone.rgb * 0.3) * (1.0 - e * 0.6);
    col += lens * 0.05 * (1.0 - e);
    vec4 inside = vec4(col * a, a);
    float outer = 0.0;
    for (int i = 1; i < 4; i++) {
        float fi = float(i);
        float rr = R + fi * 34.0 * S * (1.0 + e);
        outer += exp(-pow((r - rr) / (2.2 * S), 2.0)) * (0.35 / fi);
    }
    outer *= (1.0 - a) * (1.0 - smoothstep(0.7, 1.0, e)) * smoothstep(0.0, 0.05, e);
    float drop = (1.0 - smoothstep(0.0, 0.08, e)) * exp(-pow(r / (10.0 * S), 2.0));
    vec3 oc = vec3(1.0) * 0.7 + tone.rgb * 0.3;
    return inside + vec4(oc * (outer + drop), (outer + drop) * 0.8) * (1.0 - a);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float e = clamp(progress, 0.0, 1.0);
    float S = size.y / 1080.0;
    float rmax = length(vec2(max(sink.x, size.x - sink.x), max(sink.y, size.y - sink.y))) + 60.0 * S;

    vec4 c;
    if (mode < 1.5)
        c = ink(p, e, S, rmax);
    else if (mode < 2.5)
        c = colonies(p, e, S);
    else if (mode < 3.5)
        c = hexes(p, e, S, rmax);
    else
        c = ripple(p, e, S, rmax);

    if (e >= 0.999)
        c = vec4(pick(p), 1.0);
    fragColor = c * qt_Opacity;
}
