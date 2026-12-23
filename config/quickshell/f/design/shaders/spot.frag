#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float dark;
    float beam;
    float rad;
    float soft;
    float reach;
    vec2 view;
    vec2 src;
    vec2 at;
    vec2 half_;
    vec4 tint;
};
float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void main() {
    vec2 p = qt_TexCoord0 * view;
    float d = box(p - at, half_, min(rad, min(half_.x, half_.y)));
    float hole = smoothstep(-soft * 0.25, soft, d);
    float a = dark * hole;
    float ring = exp(-d * d / 5.0) * 0.42 + exp(-abs(d) / 16.0) * 0.16;

    vec2 way = at - src;
    float len = max(1.0, length(way));
    vec2 n = way / len;
    vec2 q = p - src;
    float along = dot(q, n);
    float side = abs(dot(q, vec2(-n.y, n.x)));
    float u = clamp(along / len, 0.0, 1.0);
    float wide = mix(5.0, max(8.0, min(half_.x, half_.y)), u);
    float cone = exp(-side * side / (wide * wide * 0.55));
    float body = cone * smoothstep(-2.0, 14.0, along) * (1.0 - smoothstep(-6.0, 6.0, -d) ) * (1.0 - smoothstep(len - 4.0, len + wide, along));
    float front = 1.0 - smoothstep(reach * len - 90.0, reach * len + 6.0, along);
    float dust = 0.90 + 0.10 * sin(along * 0.018 - t * 2.0) * sin(side * 0.09 + t);
    float ray = body * front * dust * mix(0.62, 0.20, u);
    float inside = (1.0 - smoothstep(-soft, 2.0, d)) * 0.07;

    vec3 c = tint.rgb * (ray * beam + (ring + inside) * smoothstep(0.82, 1.0, reach) * beam);
    c += (hash(gl_FragCoord.xy) - 0.5) / 255.0 * step(0.002, max(c.r, a));
    c = clamp(c, vec3(0.0), vec3(1.0));
    fragColor = vec4(c, clamp(a + max(c.r, max(c.g, c.b)) * 0.7, 0.0, 1.0)) * qt_Opacity;
}
