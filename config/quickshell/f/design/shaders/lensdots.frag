#version 440

// Искры над выделенной областью, пока Lens ищет: сетка точек мерцает,
// ярче всего рядом с лучом сканера (band — доля высоты). gather 0..1
// стягивает все точки в центр — из них потом рождается капля.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o lensdots.frag.qsb lensdots.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    float t;
    float band;
    float gather;
    float step_;
    vec4 color;
};

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 c = size * 0.5;
    vec4 col = vec4(0.0);

    // Стягивание — вся сетка сжимается к центру; считаем в несжатых
    // координатах, чтобы каждая точка оставалась в своей клетке.
    float g = gather * gather;
    float k = 1.0 - 0.94 * g;
    vec2 q = c + (p - c) / k;
    vec2 cell0 = floor(q / step_);
    for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
            vec2 cell = cell0 + vec2(float(dx), float(dy));
            vec2 home = (cell + 0.5) * step_;
            if (home.x < 0.0 || home.y < 0.0 || home.x > size.x || home.y > size.y)
                continue;
            float h = hash(cell);
            float near = exp(-pow((home.y / size.y - band) * 5.0, 2.0));
            float tw = 0.5 + 0.5 * sin(t * (2.0 + 3.0 * h) + h * 40.0);
            float a = mix((0.10 + 0.85 * near) * mix(0.35, 1.0, tw), 0.95, g);
            float r = mix(0.9 + 1.4 * near * tw, 1.4, g);
            float d = length(q - home) * k;
            float dot_ = 1.0 - smoothstep(r - 0.6, r + 0.6, d);
            float halo = exp(-d / (r * 2.2)) * 0.35 * max(near, g);
            col = max(col, color * (dot_ + halo) * a);
        }
    }
    fragColor = col * qt_Opacity;
}
