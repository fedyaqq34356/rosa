#version 440

// Поле змейки: сетка точек по центрам клеток. Точки разгораются возле головы
// и ягоды, от съеденной ягоды бежит кольцо, слегка раздвигая точки.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o snakeboard.frag.qsb snakeboard.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float cell;
    float time;
    vec2 headPos;
    vec2 foodPos;
    vec4 ripple;
    vec4 dotColor;
    vec4 hotColor;
    vec4 foodColor;
};

void main() {
    vec2 p = qt_TexCoord0 * size;

    vec2 rv = p - ripple.xy;
    float rl = length(rv);
    float rr = ripple.z * cell * 14.0;
    float wave = exp(-pow((rl - rr) / (cell * 0.9), 2.0)) * ripple.w * (1.0 - ripple.z);
    vec2 pp = p - (rl > 0.0 ? rv / rl : vec2(0.0)) * wave * cell * 0.22;

    vec2 g = pp / cell;
    vec2 c = (floor(g) + 0.5) * cell;
    float dd = length(pp - c);

    float nearHead = exp(-length(c - headPos) / (cell * 2.6));
    float nearFood = exp(-length(c - foodPos) / (cell * 1.8));
    float breathe = 0.5 + 0.5 * sin(time * 1.3 + (c.x + c.y) / cell * 0.35);

    float rad = cell * (0.055 + 0.05 * nearHead + 0.04 * wave);
    float a = 1.0 - smoothstep(rad - 0.6, rad + 0.6, dd);

    float lum = 0.10 + 0.04 * breathe + 0.55 * nearHead + 0.30 * nearFood + 0.8 * wave;
    vec3 col = mix(dotColor.rgb, hotColor.rgb, clamp(nearHead * 1.2 + wave, 0.0, 1.0));
    col = mix(col, foodColor.rgb, nearFood * 0.6 * (1.0 - nearHead));

    float glowA = exp(-dd / (cell * 0.22)) * (0.35 * nearHead + 0.5 * wave);

    float alpha = clamp(a * lum + glowA, 0.0, 1.0);
    fragColor = vec4(col * alpha, alpha) * qt_Opacity;
}
