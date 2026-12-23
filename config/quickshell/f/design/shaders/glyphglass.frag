#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float swell;
    float wide;
    vec2 size;
    vec4 tint;
    vec4 tint2;
    vec4 sun;
    vec4 sunTint;
};
layout(binding = 1) uniform sampler2D src;

vec3 studio(vec3 r, vec3 tint) {
    float top = smoothstep(0.55, 0.95, dot(r, normalize(sun.xyz + vec3(0.0, -0.06, -0.10))));
    float strip = smoothstep(0.10, 0.0, abs(r.x - 0.74 + r.y * 0.18)) * smoothstep(-0.75, 0.1, r.y) * smoothstep(0.85, 0.2, r.y);
    float sky = smoothstep(0.4, -1.0, r.y);
    float floorL = smoothstep(0.15, 1.0, r.y);
    return sunTint.rgb * sun.w * (top * 1.25 + strip * 0.55) + mix(vec3(0.5), tint, 0.7) * sky * 0.22 + tint * floorL * 0.35;
}

vec3 glass(vec3 n, vec3 tint, vec3 tint2, float lit) {
    float nz = clamp(n.z, 0.0, 1.0);
    float fres = 0.05 + 0.95 * pow(1.0 - nz, 3.2);
    vec3 r = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
    vec3 key = sun.xyz;
    float pool = pow(clamp(dot(n, normalize(vec3(-sun.x * 0.86, 0.78, 0.42))), 0.0, 1.0), 2.6);
    float body = 0.10 + 0.20 * nz;
    vec3 hue = mix(tint, tint2, clamp(0.5 + 0.5 * n.y + 0.25 * n.x, 0.0, 1.0));
    vec3 col = hue * body * (0.35 + 0.65 * lit) + mix(hue, vec3(1.0), 0.22) * pool * (0.20 + 0.75 * lit);
    col += studio(r, hue) * (0.10 + 0.90 * fres) * (0.45 + 0.55 * lit);
    float spec = pow(clamp(dot(r, key), 0.0, 1.0), 90.0);
    col += sunTint.rgb * spec * (0.5 + 0.6 * lit);
    return col;
}
vec2 warp(vec2 uv, float k) {
    vec2 p = uv * size;
    vec2 o = vec2(sin(p.y * 0.045 + t * 1.3) + 0.5 * sin(p.x * 0.021 - t * 0.9),
                  sin(p.x * 0.030 + t * 1.1) + 0.5 * sin(p.y * 0.060 - t * 1.4));
    return uv + o * (0.35 + 5.0 * (1.0 - k)) / size;
}

float tall(vec2 uv) {
    return sqrt(smoothstep(0.12, 0.98, texture(src, uv).g) + 0.0015);
}

void main() {
    float k = clamp(swell * 1.55 - qt_TexCoord0.x * 0.55, 0.0, 1.0);
    vec2 uv = warp(qt_TexCoord0, k);
    vec2 px = 1.0 / size;
    float body = mix(texture(src, uv).g, texture(src, uv).r, smoothstep(0.35, 1.0, k));
    float edge = mix(1.02, 0.46, k);
    float aa = max(fwidth(body), 0.02) * 0.75;
    float a = smoothstep(edge - aa, edge + aa, body) * smoothstep(0.0, 0.25, k);

    vec3 col = vec3(0.0);
    if (a > 0.002) {
        float e = 0.8;
        vec2 g = vec2(tall(uv + vec2(e, 0.0) * px) - tall(uv - vec2(e, 0.0) * px),
                      tall(uv + vec2(0.0, e) * px) - tall(uv - vec2(0.0, e) * px)) / (2.0 * e);
        vec3 n = normalize(vec3(-g * wide * 3.4, 1.0));
        vec3 c1 = mix(tint.rgb, vec3(1.0), 0.45);
        vec3 c2 = mix(tint2.rgb, vec3(1.0), 0.30);
        float mixx = 0.5 + 0.5 * sin(qt_TexCoord0.x * 3.4 - t * 0.7);
        vec3 h1 = mix(c1, c2, mixx * 0.6);
        col = h1 * (0.16 + 0.22 * n.z);
        col += glass(n, h1, c2, 1.0) * 0.95;
        float sweep = exp(-pow((qt_TexCoord0.x - fract(t * 0.23) * 1.6 + 0.3 + 0.10 * qt_TexCoord0.y) * 9.0, 2.0));
        col += vec3(1.0) * sweep * (0.10 + 0.55 * pow(1.0 - n.z, 1.5));
    }
    float halo = texture(src, qt_TexCoord0).g * 0.16 * k * (1.0 - a);
    vec3 o = min(col, vec3(1.0)) * a + mix(tint.rgb, tint2.rgb, 0.4) * halo;
    fragColor = vec4(o, max(a, halo)) * qt_Opacity;
}
