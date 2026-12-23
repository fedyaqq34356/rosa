#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec2 drop;
    float rad;
    float neck;
    float root;
    float level;
    float sway;
    float heat;
    vec4 warm;
};

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }

float body(vec2 p) {
    float stretch = 1.0 + 0.10 * neck;
    vec2 q = (p - drop) / vec2(1.0, stretch);
    float ball = length(q) - rad;
    if (neck < 0.002) return ball;
    // The liquid that still holds on to the island.
    float h = max(drop.y - rad * 0.6, 1.0);
    float s = clamp(p.y / h, 0.0, 1.0);
    float thin = mix(1.6, rad * 0.30, neck) * mix(1.0, 0.72, sin(3.14159 * s));
    float cord = max(abs(p.x - drop.x) - thin * neck, p.y - h);
    float slab = max(abs(p.x - drop.x) - root * neck, p.y - 1.0);
    float up = smin(slab, cord, rad * 0.9 * neck + 0.01);
    return smin(up, ball, rad * 0.75 * neck + 0.01);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = body(p);
    float a = smoothstep(0.75, -0.75, d);
    if (a <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 g = vec2(body(p + vec2(1.0, 0.0)) - body(p - vec2(1.0, 0.0)), body(p + vec2(0.0, 1.0)) - body(p - vec2(0.0, 1.0)));
    g /= max(length(g), 0.001);
    float deep = clamp(-d / (rad * 0.8), 0.0, 1.0);
    float z = sqrt(max(1.0 - (1.0 - deep) * (1.0 - deep), 0.0));
    vec3 n = normalize(vec3(g * (1.0 - deep), z + 0.05));

    vec2 q = (p - drop) / rad;
    float in_ = smoothstep(1.0, 0.86, length(q));
    float top = mix(0.92, -0.92, level) + sway * (0.07 * sin(q.x * 3.0 + t * 2.1) + 0.04 * sin(q.x * 6.0 - t * 2.9));
    float wet = smoothstep(-0.03, 0.05, q.y - top) * in_ * step(0.004, level);
    float below = clamp((q.y - top) * 0.6, 0.0, 1.0);

    vec3 col = vec3(0.0);
    vec3 lit = mix(warm.rgb, vec3(1.0, 0.36, 0.22), heat);
    col += lit * wet * mix(1.0, 0.42, below) * (0.45 + 0.55 * z);
    col += mix(lit, vec3(1.0), 0.6) * exp(-pow((q.y - top) * 11.0, 2.0)) * in_ * step(0.004, level) * (0.35 + 0.35 * z);
    col += lit * exp(-dot(q, q) * 2.2) * 0.10 * in_;

    float free = smoothstep(2.0, 16.0, p.y);
    float rim = pow(1.0 - z, 2.4);
    col += mix(vec3(0.55, 0.62, 0.72), lit, 0.35) * rim * (0.35 + 0.65 * max(n.y, 0.0)) * 0.55 * free;
    vec3 L = normalize(vec3(-0.45, -0.70, 0.62));
    col += vec3(1.0, 0.98, 0.95) * pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 90.0) * 0.75 * smoothstep(1.02, 0.78, length(q));
    col += (hash(p) - 0.5) / 255.0;
    fragColor = vec4(max(col, 0.0), 1.0) * a * qt_Opacity;
}
