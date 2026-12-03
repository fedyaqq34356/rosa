#version 440

// Волна по всему экрану в палитре Apple Intelligence. src — снимок экрана.
// От center растекается фронт radius с живым неровным краем, следом
// изнутри раскрывается hole: цветная жидкость проходит по экрану широкой
// полосой и уходит за край. На краях картинка преломляется и расходится
// по каналам, внутри — переливы цвета и блики.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o lenswave.frag.qsb lenswave.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    vec2 center;
    float radius;
    float hole;
    float spread;
    float amp;
    float fade;
    float t;
};

layout(binding = 1) uniform sampler2D src;

vec3 palette(float u) {
    const vec3 c0 = vec3(0.553, 0.624, 1.000);
    const vec3 c1 = vec3(0.737, 0.510, 0.953);
    const vec3 c2 = vec3(0.961, 0.725, 0.918);
    const vec3 c3 = vec3(1.000, 0.404, 0.471);
    const vec3 c4 = vec3(1.000, 0.729, 0.443);
    float x = fract(u) * 5.0;
    if (x < 1.0) return mix(c0, c1, smoothstep(0.0, 1.0, x));
    if (x < 2.0) return mix(c1, c2, smoothstep(1.0, 2.0, x));
    if (x < 3.0) return mix(c2, c3, smoothstep(2.0, 3.0, x));
    if (x < 4.0) return mix(c3, c4, smoothstep(3.0, 4.0, x));
    return mix(c4, c0, smoothstep(4.0, 5.0, x));
}

float wob(float a, float k) {
    return sin(a * 3.0 + t * 0.8 + k) * 0.6
         + sin(a * 5.0 - t * 1.1 + k * 2.0) * 0.3
         + sin(a * 9.0 + t * 1.4 + k * 3.0) * 0.1;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = uv * size;
    vec2 v = p - center;
    float d = length(v);
    vec2 dir = d > 0.001 ? v / d : vec2(0.0);
    float ang = atan(v.y, v.x);

    float front = radius + spread * 0.8 * wob(ang, 0.0);
    float back = hole + spread * 0.8 * wob(ang, 4.0);

    float xf = (d - front) / spread;
    float xb = (d - back) / spread;
    float gf = exp(-xf * xf);
    float gb = exp(-xb * xb);

    float push = (-2.0 * xf * gf + 1.4 * xb * gb) * amp;
    vec2 off = dir * push / size;
    float r = texture(src, uv + off * 1.00).r;
    float g = texture(src, uv + off * 1.15).g;
    float b = texture(src, uv + off * 1.30).b;
    vec3 img = vec3(r, g, b);

    float body = smoothstep(-1.0, 0.0, -xf) * smoothstep(-1.0, 0.0, xb);
    float u = ang / 6.2831853 + d * 0.0005 - t * 0.05;
    vec3 liquid = palette(u);
    float caus = pow(0.5 + 0.5 * sin(d * 0.010 - t * 1.6 + wob(ang, 2.0) * 1.0), 3.0);

    // Стекло, а не краска: картинка остаётся видна сквозь цвет.
    vec3 col = mix(img, img * 0.75 + liquid * 0.45, body * 0.5);
    col += liquid * caus * body * 0.08;
    col += mix(palette(u + 0.2), vec3(1.0), 0.15) * (gf * gf * 0.55 + gb * gb * 0.25);

    col += (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
    fragColor = vec4(col, 1.0) * fade * qt_Opacity;
}
