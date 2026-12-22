#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float live;
    vec2 size;
    vec4 tint;
    mat4 near;
    mat4 far;
};

// A pearl of milky ink lit by the same softbox as the black glass around it.
vec4 pearl(vec2 v, vec2 r, vec3 tone) {
    if (r.x < 0.4 || r.y < 0.4) return vec4(0.0);
    vec2 u = v / r;
    float l = length(u);
    float px = 1.0 / min(r.x, r.y);
    float a = clamp((1.0 - l) / px + 0.5, 0.0, 1.0);
    if (a <= 0.0) return vec4(0.0);
    vec3 n = vec3(u, sqrt(max(1.0 - min(l * l, 1.0), 0.0)));
    float up = 0.5 - 0.5 * n.y;
    vec3 c = mix(mix(vec3(0.42, 0.45, 0.56), tone, 0.35), vec3(0.95, 0.965, 1.0), smoothstep(0.05, 0.85, up * 0.65 + n.z * 0.45));
    vec3 ref = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
    c += vec3(1.0) * pow(clamp(dot(ref, normalize(vec3(-0.35, -0.80, 0.48))), 0.0, 1.0), 40.0) * 0.5;
    c += tone * pow(1.0 - n.z, 3.0) * smoothstep(0.1, 0.9, n.y) * 0.45;
    return vec4(min(c, vec3(1.0)), 1.0) * a;
}

// d = x, y, radius, stretch: above 0 falling, below 0 spread over the bottom.
void main() {
    vec2 p = qt_TexCoord0 * size;
    vec4 o = vec4(0.0);
    for (int i = 0; i < 8; i++) {
        if (float(i) >= live) break;
        vec4 d = i < 4 ? near[i] : far[i - 4];
        vec2 v = p - d.xy;
        float s = d.w >= 0.0 ? 1.0 + d.w : 1.0 / (1.0 - 3.0 * d.w);
        vec2 r = vec2(d.z / sqrt(s), d.z * s);
        if (d.w > 0.0 && v.y < 0.0) r.x *= 1.0 - 0.45 * min(d.w, 1.0) * clamp(-v.y / r.y, 0.0, 1.0);
        vec4 b = pearl(v, r, tint.rgb) * (1.0 - smoothstep(0.35, 1.0, -d.w));
        o = b + o * (1.0 - b.a);
    }
    fragColor = o * qt_Opacity;
}
