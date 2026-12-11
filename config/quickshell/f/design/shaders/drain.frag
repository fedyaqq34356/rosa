#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    vec2 center;
    float k;
    float time;
    vec4 color;
    vec4 color2;
};

layout(binding = 1) uniform sampler2D source;

const float PI = 3.14159265;

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 v = p - center;
    float R = length(size) * 0.5;
    float r = length(v);
    float a = atan(v.y, v.x);
    float rn = r / R;

    float e = k * k * (3.0 - 2.0 * k);
    float s = max(0.0001, 1.0 - e);
    float pull = pow(s, 1.0 + 1.6 * (1.0 - rn));
    float twist = e * 7.0 / (0.25 + rn * 2.2);

    float rs = r / pull;
    float as = a - twist;
    vec2 q = center + vec2(cos(as), sin(as)) * rs;
    vec2 uv = q / size;

    vec4 src = vec4(0.0);
    if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0)
        src = texture(source, uv);
    float sink = smoothstep(0.0, 0.18, rs / R * s);
    src *= mix(1.0, sink, e) * (1.0 - smoothstep(0.82, 1.0, k));

    float env = sin(PI * clamp(k * 1.05, 0.0, 1.0));
    float arms = 0.5 + 0.5 * sin(3.0 * a + 9.0 * log(max(r, 1.0) / 40.0) - time * 7.0 - e * 10.0);
    arms = pow(arms, 5.0);
    float reach = R * mix(0.95, 0.08, e);
    float ring = exp(-pow((r - reach * 0.55) / (reach * 0.5 + 1.0), 2.0));
    float core = exp(-r / (10.0 + 30.0 * (1.0 - e)));
    vec3 tone = mix(color.rgb, color2.rgb, 0.5 + 0.5 * sin(a * 2.0 + time * 1.5));
    float light = env * (arms * ring * 1.25 + core * 1.0);

    float well = env * (1.0 - smoothstep(0.0, 26.0 + 40.0 * e, r)) * 0.55;

    vec4 outc = src * (1.0 - well);
    outc += vec4(tone, 1.0) * light;
    fragColor = outc * qt_Opacity;
}
