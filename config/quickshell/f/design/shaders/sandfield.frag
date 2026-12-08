#version 440

// Поле песочного тетриса. Сетка песчинок приходит текстурой:
//   r = цвет * 40 + флаг * 10   (флаг 0 песок, 1 фигура, 2 тень фигуры)
//   g = оттенок песчинки, b = жар сгорания (0 нет, 1..255 фаза)
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o sandfield.frag.qsb sandfield.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 grid;
    vec2 size;
    float time;
    float dead;
    float block;
    float danger;
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 c4;
    vec4 back;
    vec4 hot;
};

layout(binding = 1) uniform sampler2D source;

vec4 cellAt(vec2 g) {
    if (g.x < 0.0 || g.y < 0.0 || g.x >= grid.x || g.y >= grid.y)
        return vec4(0.0);
    return texture(source, (floor(g) + 0.5) / grid);
}

float idxOf(vec4 s) { return floor(s.r * 255.0 / 40.0 + 0.01); }
float flagOf(vec4 s) { return floor(mod(s.r * 255.0 + 0.5, 40.0) / 10.0); }

vec3 palette(float i) {
    if (i < 1.5) return c1.rgb;
    if (i < 2.5) return c2.rgb;
    if (i < 3.5) return c3.rgb;
    return c4.rgb;
}

// у фигуры и тени g хранит место песчинки внутри клетки фигуры
vec2 localBlock(vec4 s, vec2 f) {
    float v = floor(s.g * 255.0 / 7.0 + 0.5);
    float lx = mod(v, block);
    float ly = floor(v / block);
    return (vec2(lx, ly) + f) / block;
}

// фаза сгорания: в b лежит момент начала по модулю 1.25 с
float burnOf(vec4 s) {
    if (s.b <= 0.0)
        return 0.0;
    float st = (s.b * 255.0 - 1.0) / 254.0 * 1.25;
    float e = mod(time - st, 1.25);
    if (e > 0.9)
        e -= 1.25;
    if (e < 0.0)
        return 0.0;
    return clamp(e / 0.6, 0.0, 1.0);
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
    vec2 g = qt_TexCoord0 * grid;
    vec2 f = fract(g);
    vec4 s = cellAt(g);
    float idx = idxOf(s);
    float flag = flagOf(s);
    float burn = burnOf(s);

    // фон: тёмная ниша с мягкой виньеткой и едва заметной сеткой клеток фигур
    vec2 uv = qt_TexCoord0;
    float vig = 1.0 - 0.35 * pow(length((uv - vec2(0.5, 0.45)) * vec2(1.4, 1.0)), 2.0);
    vec3 col = back.rgb * vig;
    vec2 bc = fract(g / block);
    float lineX = 1.0 - smoothstep(0.0, 0.035, min(bc.x, 1.0 - bc.x));
    float lineY = 1.0 - smoothstep(0.0, 0.035, min(bc.y, 1.0 - bc.y));
    col += vec3(1.0) * max(lineX, lineY) * 0.018;

    // линия опасности сверху
    float dz = 1.0 - smoothstep(0.0, block * 3.0, g.y);
    col += hot.rgb * dz * danger * (0.10 + 0.06 * sin(time * 5.0));

    // свечение от горящих песчинок вокруг
    float glow = 0.0;
    for (int dy = -2; dy <= 2; dy++) {
        for (int dx = -2; dx <= 2; dx++) {
            if (dx == 0 && dy == 0)
                continue;
            vec4 n = cellAt(g + vec2(float(dx), float(dy)));
            float d = length(vec2(float(dx), float(dy)));
            glow += burnOf(n) * exp(-d * 0.9);
        }
    }
    glow = min(glow * 0.22, 1.0);

    float a = 1.0;

    if (idx > 0.5 && flag < 1.5) {
        vec3 base = palette(idx);
        float shade = s.g;

        if (flag < 0.5) {
            // песчинка: зерно с бликом сверху и тенью от соседей
            vec4 up = cellAt(g + vec2(0.0, -1.0));
            vec4 up2 = cellAt(g + vec2(0.0, -2.0));
            vec4 dn = cellAt(g + vec2(0.0, 1.0));
            float openTop = idxOf(up) < 0.5 ? 1.0 : 0.0;
            float cover = (idxOf(up) > 0.5 ? 0.5 : 0.0) + (idxOf(up2) > 0.5 ? 0.5 : 0.0);
            float r = length(f - 0.5);
            float grain = 1.0 - 0.32 * smoothstep(0.25, 0.75, r);
            float lum = (0.74 + 0.42 * shade) * grain;
            lum *= 1.0 - 0.10 * cover;
            lum += openTop * (1.0 - smoothstep(0.0, 0.55, f.y)) * 0.28;
            lum *= idxOf(dn) < 0.5 && g.y < grid.y - 1.0 ? 0.92 : 1.0;
            float tw = step(0.996, hash(floor(g) + floor(time * 3.0))) * 0.35;
            col = base * lum + vec3(tw);
        } else {
            // фигура: гладкий брусок с фаской по клеткам
            vec2 bf = localBlock(s, f);
            float edge = min(min(bf.x, 1.0 - bf.x), min(bf.y, 1.0 - bf.y));
            float bevel = smoothstep(0.0, 0.16, edge);
            float light = (1.0 - bf.y) * 0.25 + (1.0 - bf.x) * 0.08;
            float lum = 0.86 + light;
            lum *= 0.72 + 0.28 * bevel;
            float rim = (1.0 - smoothstep(0.0, 0.06, edge)) * 0.35;
            col = base * lum + vec3(rim) * (1.0 - bf.y);
            col += base * 0.18 * (0.5 + 0.5 * sin(time * 4.0));
        }

        // сгорание: белый жар волной, потом пепел улетает
        if (burn > 0.0) {
            float hotK = smoothstep(0.0, 0.45, burn);
            float vanish = smoothstep(0.65, 1.0, burn);
            col = mix(col, mix(hot.rgb, vec3(1.0), 0.6), hotK);
            col *= 1.0 + 1.2 * hotK * (1.0 - vanish);
            float n = hash(floor(g) + 3.1);
            float keep = step(vanish, n);
            col = mix(back.rgb * vig + hot.rgb * hotK * 0.25, col, keep);
        }

        // конец игры: песок сереет
        float grey = dot(col, vec3(0.299, 0.587, 0.114));
        col = mix(col, vec3(grey) * 0.55, dead);
    } else if (flag > 1.5) {
        // тень фигуры там, где она ляжет
        vec3 base = palette(idx);
        vec2 bf = localBlock(s, f);
        float edge = min(min(bf.x, 1.0 - bf.x), min(bf.y, 1.0 - bf.y));
        float outline = 1.0 - smoothstep(0.03, 0.09, edge);
        col += base * (0.07 + outline * 0.22);
    }

    col += hot.rgb * glow * 0.9 + vec3(1.0) * glow * 0.25;

    fragColor = vec4(col, 1.0) * a * qt_Opacity;
}
