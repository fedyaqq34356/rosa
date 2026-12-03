#version 440

// Свечение по краям экрана, как у Siri с Apple Intelligence: тонкая яркая
// кромка и мягкий ореол внутрь, цвета бегут по периметру.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o aiedge.frag.qsb aiedge.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    float t;
    float level;
};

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

void main() {
    vec2 p = qt_TexCoord0 * size;
    float e = min(min(p.x, p.y), min(size.x - p.x, size.y - p.y));

    // Положение по периметру, 0..1, для бегущего цвета.
    vec2 c = p - size * 0.5;
    float u = atan(c.y * size.x / size.y, c.x) / 6.2831853;

    // Толщина ореола дышит вдоль периметра.
    float breathe = 1.0 + 0.25 * sin(u * 12.0 + t * 1.5) + 0.15 * sin(u * 5.0 - t * 1.0);
    float rim = exp(-e / 4.0) * 0.95;
    float halo = exp(-e / (36.0 * breathe)) * 0.55 + exp(-e / 120.0) * 0.18;

    vec3 col = palette(u - t * 0.08);
    float a = clamp((rim + halo) * level, 0.0, 1.0);
    fragColor = vec4(mix(col, vec3(1.0), rim * 0.35) * a, a) * qt_Opacity;
}
