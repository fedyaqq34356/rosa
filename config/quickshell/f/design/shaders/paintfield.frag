#version 440

// Поле «Краски». Текстура клеток: r — слой краски игрока, g — автопилота,
// b — свежесть (мокрый блеск). Поле размыто и обрезано по уровню, поэтому
// края пятен круглые, как у жидкости; кисти вливаются в краску метаболами.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o paintfield.frag.qsb paintfield.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 grid;
    vec2 size;
    float time;
    float dead;
    vec4 brushP;
    vec4 brushA;
    vec4 velP;
    vec4 velA;
    vec4 bomb;
    vec4 splash0;
    vec4 splash1;
    vec4 flood;
    vec4 colP;
    vec4 colA;
    vec4 back;
};

layout(binding = 1) uniform sampler2D source;

float blob(vec2 p, vec4 b, vec4 v) {
    if (b.w <= 0.0)
        return 0.0;
    vec2 d = p - b.xy;
    float sp = length(v.xy);
    if (sp > 1.0) {
        vec2 dir = v.xy / sp;
        float st = 1.0 + min(sp / 900.0, 0.45);
        d = vec2(dot(d, dir) / st, dot(d, vec2(-dir.y, dir.x)) * (1.0 + (st - 1.0) * 0.4));
        // хвостик капли тянется назад
        float back = max(0.0, -dot(p - b.xy, dir));
        float tail = exp(-pow(length(p - b.xy + dir * min(back, b.z * 1.6)) / (b.z * 0.55), 2.0)) * min(sp / 500.0, 1.0) * 0.6;
        return max(exp(-dot(d, d) / (b.z * b.z) * 0.9) * 1.25 * b.w, tail * b.w);
    }
    return exp(-dot(d, d) / (b.z * b.z) * 0.9) * 1.25 * b.w;
}

vec3 texel(vec2 c) {
    c = clamp(c, vec2(0.0), grid - 1.0);
    return texture(source, (c + 0.5) / grid).rgb;
}

// кубический B-сплайн: пятна получают круглые, гладкие края
vec4 bsw(float t) {
    float t2 = t * t;
    float t3 = t2 * t;
    float u = 1.0 - t;
    return vec4(u * u * u, 3.0 * t3 - 6.0 * t2 + 4.0, -3.0 * t3 + 3.0 * t2 + 3.0 * t + 1.0, t3) / 6.0;
}

vec3 rowS(vec2 i, float dy, vec4 wx) {
    return texel(i + vec2(-1.0, dy)) * wx.x + texel(i + vec2(0.0, dy)) * wx.y
         + texel(i + vec2(1.0, dy)) * wx.z + texel(i + vec2(2.0, dy)) * wx.w;
}

vec3 fieldAt(vec2 uv) {
    vec2 tc = uv * grid - 0.5;
    vec2 i = floor(tc);
    vec2 fr = tc - i;
    vec4 wx = bsw(fr.x);
    vec4 wy = bsw(fr.y);
    vec3 s = rowS(i, -1.0, wx) * wy.x + rowS(i, 0.0, wx) * wy.y
           + rowS(i, 1.0, wx) * wy.z + rowS(i, 2.0, wx) * wy.w;
    vec2 p = uv * size;
    s.r += blob(p, brushP, velP);
    s.g += blob(p, brushA, velA);
    return s;
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 ring(vec2 p, vec4 s, vec3 c, inout float a) {
    if (s.z >= 1.0 || s.w <= 0.0)
        return vec3(0.0);
    float cell = size.x / grid.x;
    float r = (1.0 - pow(1.0 - s.z, 3.0)) * cell * 7.0;
    float d = abs(length(p - s.xy) - r);
    float k = exp(-d / (cell * 0.35)) * (1.0 - s.z);
    a = max(a, k);
    return c * k;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = uv * size;
    float cell = size.x / grid.x;

    // фон: тёмная бумага с зерном и точками по клеткам
    float n = noise(p / 3.0) * 0.5 + noise(p / 11.0) * 0.5;
    vec3 col = back.rgb * (0.92 + 0.12 * n);
    vec2 gc = fract(p / cell) - 0.5;
    col += vec3(1.0) * (1.0 - smoothstep(0.04, 0.09, length(gc))) * 0.035;

    vec3 f = fieldAt(uv);
    vec2 e = vec2(2.0 / size.x, 0.0);
    vec3 fx = fieldAt(uv + e.xy);
    vec3 fy = fieldAt(uv + e.yx);

    float h = max(f.r, f.g);
    float hx = max(fx.r, fx.g);
    float hy = max(fy.r, fy.g);
    float cover = smoothstep(0.34, 0.46, h);

    if (cover > 0.0) {
        bool mine = f.r >= f.g;
        vec3 base = mine ? colP.rgb : colA.rgb;
        float other = mine ? f.g : f.r;

        // объём: толще к середине пятна, нормаль по градиенту
        vec3 nrm = normalize(vec3(-(hx - h) * 30.0, -(hy - h) * 30.0 * size.y / size.x * grid.x / grid.y, 1.0));
        vec3 L = normalize(vec3(-0.45, -0.65, 0.62));
        float diff = clamp(dot(nrm, L), 0.0, 1.0);
        vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
        float wet = clamp(f.b, 0.0, 1.0);
        float spec = pow(clamp(dot(nrm, H), 0.0, 1.0), 38.0) * (0.25 + 0.75 * wet);
        float body = smoothstep(0.5, 1.1, h);

        vec3 paint = base * (0.62 + 0.38 * diff) * (0.88 + 0.16 * body);
        paint += base * wet * 0.12;
        paint += vec3(1.0) * spec * 0.55;

        // шов, где краски встречаются: смешанный цвет с переливом
        float seam = smoothstep(0.25, 0.5, other) * (1.0 - smoothstep(0.0, 0.25, abs(f.r - f.g)));
        vec3 mixC = mix(colP.rgb, colA.rgb, 0.5);
        mixC *= 0.9 + 0.2 * sin(time * 2.0 + p.x * 0.05 + p.y * 0.04);
        paint = mix(paint, mixC, seam * 0.7);

        // тёмная кромка по краю пятна
        float edge = 1.0 - smoothstep(0.40, 0.62, h);
        paint *= 1.0 - edge * 0.28;

        float grey = dot(paint, vec3(0.299, 0.587, 0.114));
        paint = mix(paint, vec3(grey) * 0.7, dead * (mine == (flood.y > 1.5) ? 1.0 : 0.0) * 0.6);

        col = mix(col, paint, cover);
    }

    // мягкая тень под каплями-кистями
    float shP = brushP.w * exp(-pow(length(p - brushP.xy - vec2(3.0, 6.0)) / (brushP.z * 1.5), 2.0)) * 0.35;
    float shA = brushA.w * exp(-pow(length(p - brushA.xy - vec2(3.0, 6.0)) / (brushA.z * 1.5), 2.0)) * 0.35;
    col *= 1.0 - (shP + shA) * (1.0 - cover * 0.5);

    // бонус-капля
    if (bomb.w > 0.0) {
        float d = length(p - bomb.xy);
        float r = cell * (0.8 + 0.12 * sin(bomb.z * 6.2831));
        float core = 1.0 - smoothstep(r - 1.0, r + 1.0, d);
        float halo = exp(-d / (cell * 1.2)) * 0.5;
        float rr = fract(bomb.z) * cell * 3.0;
        float ringK = exp(-abs(d - rr) / 2.0) * (1.0 - fract(bomb.z)) * 0.6;
        vec3 bc = vec3(1.0, 0.97, 0.9);
        col = mix(col, bc, core * bomb.w);
        col += bc * (halo + ringK) * bomb.w;
    }

    float ra = 0.0;
    col += ring(p, splash0, splash0.w > 1.5 ? colA.rgb : colP.rgb, ra) * 0.9;
    col += ring(p, splash1, splash1.w > 1.5 ? colA.rgb : colP.rgb, ra) * 0.9;

    // финал: цвет победителя волной от центра
    if (flood.x > 0.0) {
        vec3 fc = flood.y > 1.5 ? colA.rgb : (flood.y > 0.5 ? colP.rgb : vec3(1.0));
        float d = length((uv - 0.5) * size) / length(size * 0.5);
        float front = flood.x * 1.3;
        float k = exp(-pow((d - front) / 0.08, 2.0)) * (1.0 - flood.x);
        col += fc * k * 0.8;
    }

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
