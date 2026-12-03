#version 440

// Активный рабочий стол — жидкая капля. Голова едет к новому столу быстро,
// хвост — медленнее; пока они близко, их сливает мягкий минимум, вдали
// перемычка рвётся, и хвост стягивается в голову.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o wsgoo.frag.qsb wsgoo.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    float cy;
    float r;
    float headX;
    float headHW;
    float tailX;
    float tailHW;
    float goo;
    float neck;
    float glowK;
    vec4 color;
};

float capsule(vec2 p, float cx, float hw, float rad) {
    vec2 q = p - vec2(clamp(p.x, cx - hw, cx + hw), cy);
    return length(q) - rad;
}

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

void main() {
    vec2 p = qt_TexCoord0 * size;

    float dist = abs(headX - tailX);
    float stretch = smoothstep(0.0, r * 6.0, dist);
    float tailR = r * mix(1.0, 0.55, stretch);
    // Голова чуть сплющивается по ходу движения.
    float headR = r * mix(1.0, 0.86, stretch);

    float a = capsule(p, headX, headHW + (r - headR), headR);
    float b = capsule(p, tailX, tailHW * (1.0 - stretch), tailR);
    float d = smin(a, b, r * goo);

    // Шейка между ними: тоньше с расстоянием, на ~12 радиусах рвётся.
    float neckR = neck * r * 0.62 * (1.0 - smoothstep(r * 3.0, r * 12.0, dist));
    if (neckR > 0.05) {
        float lo = min(headX, tailX);
        float hi = max(headX, tailX);
        // Посередине шейка тоньше, к концам толще — как у тянущейся капли.
        float t = clamp((p.x - lo) / max(hi - lo, 0.001), 0.0, 1.0);
        float pinch = mix(1.0, 0.45, 4.0 * t * (1.0 - t));
        float nd = length(vec2(p.x - clamp(p.x, lo, hi), p.y - cy)) - neckR * pinch;
        d = smin(d, nd, r * 1.4);
    }

    float cov = 1.0 - smoothstep(-0.7, 0.7, d);

    // Блик сверху-слева, как на капле воды; растягивается вместе с ней.
    vec2 hc = vec2(mix(headX, tailX, 0.25 * stretch) - r * 0.30, cy - r * 0.38);
    vec2 hq = (p - hc) / vec2(r * (0.55 + stretch), r * 0.32);
    float spec = (1.0 - smoothstep(0.2, 1.0, length(hq))) * 0.55 * cov;
    vec3 rgb = mix(color.rgb, vec3(color.a), spec);

    // Мягкое свечение вокруг, сильнее в движении.
    float glow = glowK * exp(-max(d, 0.0) / (r * 0.9)) * (0.22 + 0.33 * stretch) * (1.0 - cov);

    fragColor = (vec4(rgb, color.a) * cov + color * glow) * qt_Opacity;
}
