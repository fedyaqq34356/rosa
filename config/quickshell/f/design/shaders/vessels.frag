#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec2 a;
    vec2 b;
    float rad;
    float sag;
    float level;
    float flow;
    float sway;
    float full;
    vec4 warm;
};

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float smin(float a_, float b_, float k) { float h = max(k - abs(a_ - b_), 0.0) / k; return min(a_, b_) - h * h * k * 0.25; }

// The glass bridge hangs between the two like a rope.
float bridge(vec2 p) {
    float w = (b.x - a.x) * 0.5;
    float x = (p.x - (a.x + b.x) * 0.5) / w;
    float y = mix(a.y, b.y, x * 0.5 + 0.5) + sag * (1.0 - x * x);
    float slope = (b.y - a.y) * 0.5 / w - 2.0 * sag * x / w;
    float d = abs(p.y - y) / sqrt(1.0 + slope * slope);
    return max(d, (abs(x) - 1.0) * w);
}

float body(vec2 p) {
    float d = min(length(p - a), length(p - b)) - rad;
    return smin(d, bridge(p) - 4.2, 12.0);
}

vec3 pool(vec2 p, vec2 c, float lv, vec3 lit, float z) {
    vec2 q = (p - c) / rad;
    float in_ = smoothstep(0.98, 0.82, length(q));
    float on = smoothstep(0.004, 0.03, lv);
    float top = mix(0.92, -0.92, lv) + sway * (0.05 * sin(q.x * 3.2 + t * 2.3 + c.x) + 0.03 * sin(q.x * 6.1 - t * 3.1));
    float wet = smoothstep(-0.03, 0.05, q.y - top) * in_ * on;
    float below = clamp((q.y - top) * 0.6, 0.0, 1.0);
    vec3 col = lit * wet * mix(1.0, 0.42, below) * (0.45 + 0.55 * z);
    col += mix(lit, vec3(1.0), 0.6) * exp(-pow((q.y - top) * 11.0, 2.0)) * in_ * on * (0.35 + 0.35 * z);
    return col + lit * exp(-dot(q, q) * 2.2) * 0.08 * in_;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = body(p);
    float al = smoothstep(0.75, -0.75, d);
    if (al <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 g = vec2(body(p + vec2(1.0, 0.0)) - body(p - vec2(1.0, 0.0)), body(p + vec2(0.0, 1.0)) - body(p - vec2(0.0, 1.0)));
    g /= max(length(g), 0.001);
    float near = smoothstep(4.0, -4.0, min(length(p - a), length(p - b)) - rad);
    float deep = clamp(-d / mix(4.2, rad * 0.8, near), 0.0, 1.0);
    float z = sqrt(max(1.0 - (1.0 - deep) * (1.0 - deep), 0.0));
    vec3 n = normalize(vec3(g * (1.0 - deep), z + 0.05));
    vec3 lit = warm.rgb;

    vec3 col = pool(p, a, 1.0 - level, lit, z) + pool(p, b, level, lit, z) * (1.0 + 0.35 * full);

    float s = clamp((p.x - a.x) / (b.x - a.x), 0.0, 1.0);
    float ends = smoothstep(0.10, 0.24, s) * smoothstep(0.90, 0.76, s);
    float w = mix(0.9, 2.9, flow);
    float run = 0.62 + 0.38 * sin(s * 26.0 - t * 5.0) * sin(s * 11.0 - t * 3.3);
    float br = bridge(p);
    col += mix(lit, vec3(1.0), 0.45) * exp(-pow(br / w, 2.0)) * run * ends * smoothstep(0.0, 0.06, flow);

    float rim = pow(1.0 - z, 2.4);
    col += mix(vec3(0.55, 0.62, 0.72), lit, 0.35) * rim * (0.35 + 0.65 * max(n.y, 0.0)) * 0.55;
    vec3 L = normalize(vec3(-0.45, -0.70, 0.62));
    col += vec3(1.0, 0.98, 0.95) * pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 90.0) * 0.7 * near;
    col += (hash(p) - 0.5) / 255.0;
    fragColor = vec4(max(col, 0.0), 1.0) * al * qt_Opacity;
}
