#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 a;
    vec4 b;
    vec4 d;
    float turn;
    float beat;
};
layout(binding = 1) uniform sampler2D wall;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float cloud(vec2 p) { return noise(p) * 0.5 + noise(p * 2.03 + 7.1) * 0.27 + noise(p * 4.1 + 3.3) * 0.15 + noise(p * 8.3) * 0.08; }
vec3 rainbow(float x) { return 0.5 + 0.5 * cos(6.28318 * (vec3(x) + vec3(0.0, 0.33, 0.67))); }
vec2 flip(vec2 v) { return 1.0 - abs(1.0 - mod(v, 2.0)); }
vec4 eye(vec2 p, float grid, float seed) {
    vec2 g = p * grid + seed;
    vec2 id = floor(g);
    float h = hash(id + seed);
    vec2 mid = 0.5 + 0.22 * (vec2(hash(id + 3.7), hash(id + 9.1)) - 0.5);
    vec2 f = g - id - mid;
    float wake = smoothstep(h * 0.85, h * 0.85 + 0.15, d.y) * step(0.72, hash(id + seed + 5.3));
    float lid = wake * smoothstep(0.015, 0.05, abs(fract(t * 0.11 + h * 7.0) - 0.5));
    float w = 0.33;
    float x = f.x / w;
    float edge = 0.20 * lid * (1.0 - x * x) - abs(f.y);
    float a = smoothstep(0.0, 0.015, edge);
    float skin = smoothstep(-0.07, 0.0, edge) * step(abs(x), 1.2) * wake;
    vec2 look = d.zw - (id + mid - seed) / grid;
    f -= look / max(length(look), 0.15) * vec2(0.13, 0.055);
    float r = length(f);
    float an = atan(f.y, f.x);
    float vein = noise(vec2(an * 6.0, r * 14.0 + h * 9.0));
    vec3 c = mix(vec3(0.93, 0.91, 0.84), vec3(0.85, 0.16, 0.18), smoothstep(0.55, 0.8, vein) * smoothstep(0.12, 0.30, r) * 0.7);
    vec3 iris = rainbow(h + t * 0.12 + r * 3.0) * (0.45 + 0.75 * noise(vec2(an * 9.0, r * 7.0 - t)));
    c = mix(iris, c, smoothstep(0.128, 0.140, r));
    c *= 1.0 - 0.7 * smoothstep(0.105, 0.128, r) * smoothstep(0.150, 0.130, r);
    c = mix(vec3(0.01), c, smoothstep(0.0, 0.014, r - 0.060 - 0.022 * beat));
    c += smoothstep(0.026, 0.012, length(f - vec2(-0.04, -0.045)));
    c *= 0.45 + 0.55 * smoothstep(0.0, 0.10, edge);
    return vec4(mix(vec3(0.02, 0.0, 0.03), c, a), max(a, skin * 0.75));
}
void main() {
    float ar = size.x / size.y;
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(ar, 1.0);
    float r = length(p);
    float an = atan(p.y, p.x);
    float k = b.x * smoothstep(0.10, 0.55, r + b.x * 0.35);
    float seg = 0.785398;
    float fa = abs(mod(an + t * 0.12, seg) - seg * 0.5);
    p = mix(p, vec2(cos(fa), sin(fa)) * (r * 0.95 + 0.08 * sin(t * 0.8)), k);
    float s = sin(turn * (1.0 + r));
    float c = cos(turn * (1.0 + r));
    p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
    p *= 1.0 - a.x * (0.045 + 0.030 * sin(t * 1.3) + 0.022 * beat * a.y);
    vec2 w = vec2(sin(p.y * 7.0 + t * 1.3) + 0.6 * sin(p.y * 15.0 - t * 1.9 + p.x * 4.0), sin(p.x * 6.0 - t * 1.1) + 0.6 * sin(p.x * 13.0 + t * 1.6));
    p += w * 0.0135 * a.x;
    float drip = noise(vec2(p.x * 9.0, t * 0.10)) * noise(vec2(p.x * 27.0 + 4.0, t * 0.07));
    p.y -= a.z * drip * drip * (0.35 + 0.65 * smoothstep(-0.5, 0.5, p.y)) * 0.75;
    float ring = 0.0;
    if (b.z >= 0.0) {
        float x = (r - b.z) / 0.11;
        ring = exp(-x * x) * exp(-b.z * 0.9);
        p -= normalize(p + vec2(0.0001)) * ring * x * 0.09;
    }
    vec4 watch = d.y > 0.001 ? eye(p, 3.1, 0.35) : vec4(0.0);
    float q0 = max(length(p), 0.02);
    vec2 pipe = vec2((atan(p.y, p.x) / 6.28318 + 0.06 * log(q0) + t * 0.025) * 2.0, log(q0) * 0.42 - t * 0.30);
    vec2 uv = p / vec2(ar, 1.0) + 0.5;
    float tube = d.x * smoothstep(0.0, 0.35, d.x * 1.35 - q0 * 0.5);
    vec2 off = (qt_TexCoord0 - 0.5) * 0.030 * b.w + vec2(0.004 * b.w * sin(t * 2.0), 0.0);
    vec3 col = vec3(texture(wall, flip(uv + off)).r, texture(wall, flip(uv)).g, texture(wall, flip(uv - off)).b);
    if (tube > 0.001) {
        vec3 deep = vec3(texture(wall, flip(pipe + off)).r, texture(wall, flip(pipe)).g, texture(wall, flip(pipe - off)).b);
        col = mix(col, deep * smoothstep(0.02, 0.30, q0) * 1.15, tube);
    }
    col *= 1.0 - tube * 0.55 * smoothstep(0.55, 1.0, cos(log(q0) * 9.0 - t * 4.5));
    float l = dot(col, vec3(0.30, 0.59, 0.11));
    vec3 acid = rainbow(l * 1.5 * (1.0 - 0.5 * tube) - log(q0) * 0.45 * tube - t * 0.11 + r * 0.35 + cloud(p * 2.5 + t * 0.08) * 0.8);
    float line = 0.5 + 0.5 * cos((l * (5.0 - 3.0 * tube) + cloud(p * 3.0 - t * 0.1) * 2.0) * 6.28318 - t * 2.0);
    acid = acid * (0.22 + 0.95 * l) + rainbow(t * 0.07 + l) * line * line * line * line * 0.22;
    col = mix(col, acid, a.y);
    col += rainbow(b.z * 2.0 - r * 3.0) * ring * 0.55;
    vec2 q = vec2(p.x * 1.5, p.y * 1.7 + t * 0.10);
    float smoke = cloud(q + vec2(cloud(q * 1.3 + t * 0.06), cloud(q * 1.1 - t * 0.05)) * 1.5);
    smoke = smoothstep(0.40, 0.85, smoke) * (0.55 + 0.45 * smoothstep(-0.5, 0.5, p.y));
    col = mix(col, mix(vec3(0.60, 0.72, 0.58), 0.35 + 0.5 * rainbow(t * 0.05 + smoke), 0.35), smoke * a.w * 0.62);
    col *= 1.0 - b.y;
    col = mix(col, watch.rgb * (1.0 - 0.35 * b.y), watch.a * (1.0 - 0.6 * tube) * (0.75 + 0.25 * a.y));
    col *= 1.0 - 0.35 * a.x * smoothstep(0.35, 1.05, r);
    col += (hash(gl_FragCoord.xy + fract(t) * 61.0) - 0.5) * 0.02;
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
