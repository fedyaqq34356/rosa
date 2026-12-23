#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float k;
    float side;
    vec2 size;
    vec4 tint;
};
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
void main() {
    vec2 uv = qt_TexCoord0;
    float x = (side > 0.0 ? 1.0 - uv.x : uv.x) * size.x;
    float y = (uv.y - 0.5) * size.y;
    float br = 0.82 + 0.18 * sin(t);
    float reach = size.x * (0.30 + 0.06 * sin(t));
    float tall = exp(-y * y / (size.y * size.y * 0.045));
    float body = exp(-x / reach) * tall;
    // Two slow beams, as from a lamp behind the edge.
    float a = atan(y, x + 26.0);
    float b1 = a - 0.62 * sin(t * 0.5);
    float beam = exp(-b1 * b1 * 26.0) * exp(-x / (size.x * 0.34));
    float line = exp(-x * x / 3.0) * exp(-y * y / (size.y * size.y * 0.030));
    vec3 c = tint.rgb * (body * 0.55 * br + beam * 0.34) + mix(tint.rgb, vec3(1.0), 0.6) * line * 0.9;
    c *= smoothstep(size.x, size.x * 0.55, x) * k;
    c += (hash(uv * size) - 0.5) / 255.0 * step(0.004, c.r + c.g + c.b);
    c = clamp(c, 0.0, 1.0);
    fragColor = vec4(c, max(c.r, max(c.g, c.b)) * 0.8) * qt_Opacity;
}
