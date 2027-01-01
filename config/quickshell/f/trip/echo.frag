#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float keep;
    float t;
    vec2 size;
};
layout(binding = 1) uniform sampler2D past;
layout(binding = 2) uniform sampler2D now;
void main() {
    vec2 u = qt_TexCoord0 - 0.5;
    vec2 v = u * 0.988 + 0.5 + vec2(0.0016 * sin(u.y * 9.0 + t), 0.0022);
    vec2 e = 2.2 / size;
    vec4 o = (texture(past, v) * 2.0 + texture(past, v + e) + texture(past, v - e) + texture(past, v + vec2(e.x, -e.y)) + texture(past, v + vec2(-e.x, e.y))) / 6.0 * keep;
    vec3 h = mix(o.rgb, o.gbr, 0.10);
    h = mix(vec3(dot(h, vec3(0.333))), h, 1.06);
    vec4 n = texture(now, qt_TexCoord0);
    o = vec4(clamp(h, 0.0, 1.0), o.a);
    o = max(o - 0.004, vec4(0.0));
    o.rgb = min(o.rgb, vec3(o.a));
    fragColor = (n + o * (1.0 - n.a)) * qt_Opacity;
}
