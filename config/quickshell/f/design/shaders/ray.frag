#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec2 from;
    vec4 spot;
    float reach;
    float dim;
    float fade;
    vec4 warm;
};

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float slab(vec2 p, vec2 h, float r) {
    vec2 q = abs(p) - h + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float U = size.y / 1080.0;
    vec2 to = spot.xy;
    vec2 way = to - from;
    float len = max(length(way), 1.0);
    vec2 dir = way / len;
    vec2 q = p - from;
    float s = dot(q, dir) / len;
    float d = abs(dot(q, vec2(-dir.y, dir.x)));

    float pool = slab(p - to, spot.zw, min(spot.w, 16.0 * U));
    float land = smoothstep(0.78, 1.0, reach);
    float end = min(length(vec2(dir.y * spot.z, dir.x * spot.w)) + 6.0 * U, 90.0 * U);
    float w = mix(1.5 * U, end, pow(clamp(s, 0.0, 1.0), 1.25));
    float body = exp(-pow(d / (w * 0.75), 2.0)) * smoothstep(-0.004, 0.03, s) * (1.0 - smoothstep(reach - 0.10, reach, s));
    float air = 0.88 + 0.12 * sin(s * 9.0 - t * 0.8 + sin(d / (28.0 * U) + t * 0.5));
    float cone = body * air * mix(0.62, 0.20, clamp(s, 0.0, 1.0)) * smoothstep(-4.0 * U, 10.0 * U, pool + (1.0 - land) * 40.0 * U);

    float inside = smoothstep(1.5 * U, -1.5 * U, pool) * land;
    float edge = exp(-pow(pool / (1.6 * U), 2.0)) * land;
    float halo = exp(-max(pool, 0.0) / (22.0 * U)) * (1.0 - inside) * land * (0.30 + 0.05 * sin(t * 1.6));

    float light = cone + edge * 0.95 + halo * 0.6 + inside * 0.05;
    float open = clamp(inside + body * 0.55 + halo * 0.9, 0.0, 1.0);
    float dark = dim * (1.0 - open);
    vec3 col = mix(warm.rgb, vec3(1.0, 0.97, 0.90), clamp(cone * 0.7 + edge * 0.7, 0.0, 1.0)) * light;
    col += (hash(p) - 0.5) / 255.0 * step(0.002, light);
    fragColor = vec4(max(col, 0.0), clamp(dark + light * 0.35, 0.0, 1.0)) * fade * qt_Opacity;
}
