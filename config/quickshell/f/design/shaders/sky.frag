#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float rad;
    float ring;
    vec2 size;
    vec2 shift;
    vec4 tint;
};
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return 0.5 * noise(p) + 0.25 * noise(p * 2.1 + 7.0) + 0.125 * noise(p * 4.3 + 17.0); }
float dust(vec2 p, float cell, float k) {
    vec2 g = floor(p / cell);
    float h = hash(g + k * 31.0);
    vec2 at = (g + 0.2 + 0.6 * vec2(hash(g + 5.0 + k), hash(g + 11.0 + k))) * cell;
    float d = length(p - at);
    float tw = 0.65 + 0.35 * sin(t * (0.4 + h) + h * 40.0);
    return step(0.62, h) * smoothstep(1.35, 0.25, d) * tw * (0.25 + 0.75 * fract(h * 9.0));
}
void main() {
    vec2 px = qt_TexCoord0 * size, c = px - size * 0.5;
    vec2 q = abs(c) - size * 0.5 + rad;
    float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rad;
    float in1 = smoothstep(-6.0, -46.0, sd);
    vec2 w = c + shift * 0.35;
    float band = w.y + w.x * 0.42 + 40.0 * (noise(w * 0.008) - 0.5);
    float milk = exp(-band * band / 9000.0);
    float cloud = fbm(w * 0.011 + vec2(t * 0.006, 0.0));
    vec3 col = tint.rgb * milk * smoothstep(0.24, 0.75, cloud) * 0.34;
    float s = dust(c + shift * 0.35, 23.0, 1.0) * 0.45 + dust(c + shift * 0.7, 41.0, 2.0) * 0.8;
    col += vec3(0.95, 0.97, 1.0) * s * (0.55 + 0.6 * milk);
    float d = length(c) - ring * 460.0;
    col += mix(tint.rgb, vec3(1.0), 0.35) * exp(-d * d / 500.0) * sin(3.14159 * clamp(ring, 0.0, 1.0)) * 0.45;
    col *= in1;
    float a = max(col.r, max(col.g, col.b));
    fragColor = vec4(col, a) * qt_Opacity;
}
