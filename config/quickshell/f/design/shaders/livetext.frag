#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float front;
    float dim;
    float glowK;
    float gone;
    vec4 tint;
};
layout(binding = 1) uniform sampler2D src;
layout(binding = 2) uniform sampler2D words;

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = uv * size;
    float bow = 26.0 * (1.0 - pow(abs(uv.x * 2.0 - 1.0), 2.0));
    float line = front + bow;
    float dy = p.y - line;

    float crest = exp(-dy * dy / 420.0);
    vec2 bent = vec2(0.0, sin(clamp(dy / 26.0, -3.1416, 3.1416)) * 7.0 * exp(-abs(dy) / 34.0));
    vec2 q = (p + bent) / size;
    vec3 base;
    if (crest > 0.01) {
        float ca = crest * 1.6 / size.y;
        base = vec3(texture(src, q + vec2(0.0, ca)).r, texture(src, q).g, texture(src, q - vec2(0.0, ca)).b);
    } else {
        base = texture(src, q).rgb;
    }

    float seen = 1.0 - smoothstep(-26.0, 4.0, dy);
    vec4 m = texture(words, uv);
    float word = m.r * seen;
    float pickd = m.g * seen;
    float flash = word * exp(-max(-dy, 0.0) / 120.0) * seen;

    float shade = mix(1.0, 1.0 - 0.56 * dim, seen);
    vec3 col = base * mix(shade, 1.0, word);
    col += word * (0.05 * dim + flash * 0.34 * glowK) * mix(vec3(1.0), tint.rgb, 0.5);
    col = mix(col, mix(base, tint.rgb, 0.46), pickd);

    float thin = exp(-abs(dy) / 1.3);
    col += (thin * 0.75 + crest * 0.20) * glowK * mix(vec3(1.0), tint.rgb, 0.35);

    float a = qt_Opacity * (1.0 - gone);
    fragColor = vec4(clamp(col, 0.0, 1.0) * a, a);
}
