#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float fine;
    float wide;
    vec2 size;
};
layout(binding = 1) uniform sampler2D src;

void main() {
    vec2 px = 1.0 / size;
    float a = 0.0;
    float wa = 0.0;
    for (int y = -4; y <= 4; y++) for (int x = -4; x <= 4; x++) {
        vec2 o = vec2(x, y) * fine * 0.6;
        float w = exp(-dot(o, o) / (2.0 * fine * fine));
        a += texture(src, qt_TexCoord0 + o * px).a * w;
        wa += w;
    }
    float b = 0.0;
    float wb = 0.0;
    for (int y = -9; y <= 9; y++) for (int x = -9; x <= 9; x++) {
        vec2 o = vec2(x, y) * wide * 0.29;
        float w = exp(-dot(o, o) / (2.0 * wide * wide));
        b += texture(src, qt_TexCoord0 + o * px).a * w;
        wb += w;
    }
    fragColor = vec4(a / wa, b / wb, 0.0, 1.0);
}
