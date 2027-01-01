#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 k;
};
layout(binding = 1) uniform sampler2D scene;
vec2 flip(vec2 v) { return 1.0 - abs(1.0 - mod(v, 2.0)); }
void main() {
    float ar = size.x / size.y;
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(ar, 1.0);
    float r = length(p);
    float an = k.z * sin(t * 0.55) * smoothstep(0.30, 1.05, r) * 0.50;
    float s = sin(an);
    float c = cos(an);
    p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
    p *= 1.0 - k.w * 0.035 - k.x * 0.03;
    p += k.x * vec2(0.026 * sin(p.y * 5.0 + t * 1.7) + 0.010 * sin(p.y * 17.0 - t * 2.6), 0.030 * sin(p.x * 4.0 - t * 1.4) + 0.009 * sin(p.x * 15.0 + t * 2.2));
    vec2 uv = p / vec2(ar, 1.0) + 0.5;
    vec2 d = k.y * vec2(0.015 * sin(t * 0.9), 0.010 * cos(t * 0.7));
    vec2 e = (qt_TexCoord0 - 0.5) * 0.013 * (k.y + k.w * k.x);
    vec4 one = texture(scene, flip(uv + d + e));
    vec4 two = texture(scene, flip(uv - d - e));
    vec4 mid = texture(scene, flip(uv));
    vec3 col = mix(mid.rgb, vec3(one.r, mid.g, two.b), min(1.0, k.y * 1.2));
    col = mix(col, max(col, 0.5 * (one.rgb + two.rgb)), 0.45 * k.y);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
