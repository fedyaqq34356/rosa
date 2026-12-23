#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float seed;
    float lit;
    vec4 tint;
};
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0;
    float r = length(p);
    float br = 0.86 + 0.14 * sin(t * (0.7 + 0.5 * fract(seed * 3.7)) + seed * 19.0);
    float core = smoothstep(0.085 + 0.03 * lit, 0.03, r);
    float halo = exp(-r * r * 26.0) * 0.55 + exp(-r * 5.5) * 0.30;
    float ray = exp(-abs(p.x) * 70.0) * exp(-abs(p.y) * (5.2 - 1.8 * lit)) + exp(-abs(p.y) * 70.0) * exp(-abs(p.x) * (5.2 - 1.8 * lit));
    float edge = smoothstep(1.0, 0.55, r);
    vec3 warm = mix(vec3(1.0), tint.rgb * 1.25, 0.6);
    vec3 c = vec3(1.0) * core + warm * (halo * (0.55 + 0.6 * lit) + ray * (0.45 + 0.45 * lit)) * br;
    c = min(c * edge, vec3(1.0));
    float a = max(c.r, max(c.g, c.b));
    fragColor = vec4(c, a) * qt_Opacity;
}
