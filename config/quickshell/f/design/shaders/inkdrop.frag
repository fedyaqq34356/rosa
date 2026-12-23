#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float fill;
    vec4 ink;
};
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.5;
    float r = length(p);
    float px = fwidth(r) + 0.0001;
    float body = 1.0 - smoothstep(1.0 - px, 1.0 + px, r);
    float z = sqrt(max(0.0, 1.0 - r * r));
    vec3 n = vec3(p, z);
    vec3 l = normalize(vec3(-0.45, -0.75, 0.55));
    float fres = pow(max(0.0, 1.0 - z), 2.6);
    float lvl = mix(1.15, -1.15, fill) + 0.035 * sin(p.x * 5.0 + t * 2.0) * (1.0 - fill * 0.9);
    float in_ = smoothstep(lvl - 0.02, lvl + 0.03, p.y) * (1.0 - smoothstep(0.80, 0.90, r));
    vec3 black = vec3(0.018, 0.019, 0.022);
    float well = clamp(0.62 + 0.38 * dot(n, normalize(vec3(0.25, 0.6, 0.75))), 0.0, 1.0);
    vec3 c = mix(black, ink.rgb * mix(0.80, 1.0, well), in_);
    float flat_ = 1.0 - smoothstep(0.30, 0.44, r);
    c = mix(c, ink.rgb, flat_ * in_);
    float spec = pow(max(0.0, dot(reflect(-l, n), vec3(0.0, 0.0, 1.0))), 42.0);
    float bow = smoothstep(0.86, 0.95, r) * (1.0 - smoothstep(0.97, 1.0, r));
    c += vec3(spec * 0.85);
    c += vec3(bow) * (0.10 + 0.55 * max(0.0, dot(normalize(p + 0.0001), l.xy))) ;
    c += ink.rgb * fres * 0.35 * fill;
    float glow = exp(-max(0.0, r - 1.0) * 9.0) * (1.0 - body) * 0.42 * fill * (1.0 - smoothstep(1.08, 1.25, r));
    c = clamp(c, vec3(0.0), vec3(1.0));
    fragColor = vec4(c * body + ink.rgb * glow, body + glow * 0.8) * qt_Opacity;
}
