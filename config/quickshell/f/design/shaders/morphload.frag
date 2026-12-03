#version 440

// Лоадер-капля: форма задана радиусом от угла r(θ) = R·(1 + a·cos(nθ)) и
// перетекает круг → мягкий квадрат → цветок → печенька → треугольник,
// медленно вращаясь. Вместо крутящегося спиннера.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o morphload.frag.qsb morphload.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    float t;
    float period;
    float glow;
    vec4 color;
};

const float TAU = 6.2831853;

vec2 shape(float i) {
    if (i < 0.5) return vec2(0.0, 0.0);
    if (i < 1.5) return vec2(4.0, 0.075);
    if (i < 2.5) return vec2(6.0, 0.15);
    if (i < 3.5) return vec2(9.0, 0.07);
    return vec2(3.0, 0.11);
}

float radius(float th, vec2 s, float R, float rot) {
    return R * (1.0 + s.y * cos(s.x * (th + rot)));
}

void main() {
    vec2 c = size * 0.5;
    vec2 q = qt_TexCoord0 * size - c;
    float R = min(c.x, c.y) * 0.62;

    float ph = t / period;
    float i = mod(floor(ph), 5.0);
    float f = fract(ph);
    // Держим форму, потом мягко перетекаем.
    float m = smoothstep(0.35, 1.0, f);
    vec2 s0 = shape(i);
    vec2 s1 = shape(mod(i + 1.0, 5.0));

    float rot = t * TAU / (period * 2.5);
    // В момент перетекания форма чуть «вдыхает».
    float breathe = 1.0 + 0.06 * sin(3.14159 * m);

    float th = atan(q.y, q.x);
    float len = length(q);

    float r0 = radius(th, s0, R, rot);
    float r1 = radius(th, s1, R, rot);
    float r = mix(r0, r1, m) * breathe;

    float e = 0.01;
    float dr = (mix(radius(th + e, s0, R, rot), radius(th + e, s1, R, rot), m) * breathe - r) / e;
    float d = (len - r) / sqrt(1.0 + (dr * dr) / max(len * len, 1.0));

    float cov = 1.0 - smoothstep(-0.8, 0.8, d);

    // Свет сверху-слева, как на капле.
    vec2 hp = (q - vec2(-R * 0.28, -R * 0.34)) / (R * 0.55);
    float spec = (1.0 - smoothstep(0.1, 1.0, length(hp))) * 0.35 * cov;
    vec3 rgb = mix(color.rgb, vec3(color.a), spec);

    float halo = glow * exp(-max(d, 0.0) / (R * 0.22)) * 0.45 * (1.0 - cov)
        * (1.0 - smoothstep(0.7, 0.98, len / min(c.x, c.y)));

    fragColor = (vec4(rgb, color.a) * cov + color * halo) * qt_Opacity;
}
