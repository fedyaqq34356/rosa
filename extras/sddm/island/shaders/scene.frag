#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float t;
    float isleR;
    vec4 isle;
    vec4 card;
    vec4 drop;
    vec4 ripple;
    float cardR;
    float neck;
    float k;
    float hot;
    float reveal;
    float wake;
    float ink;
    float rippleBad;
};

const vec3 ROSE   = vec3(1.00, 0.36, 0.55);
const vec3 VIOLET = vec3(0.47, 0.30, 0.98);
const vec3 AMBER  = vec3(1.00, 0.66, 0.28);
const vec3 TEAL   = vec3(0.20, 0.78, 0.80);
const vec3 BAD    = vec3(1.00, 0.30, 0.30);

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x),
               mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = m * p;
        a *= 0.5;
    }
    return v;
}

float sdBox(vec2 p, vec2 b, float r) {
    r = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float shape(vec2 p) {
    float d = sdBox(p - isle.xy, isle.zw, isleR);
    if (neck > 0.05) {
        vec2 a = vec2(isle.x, isle.y + isle.w * 0.6);
        vec2 b = vec2(card.x, card.y - card.w * 0.6);
        vec2 pa = p - a;
        vec2 ba = b - a;
        float hh = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0);
        float rr = neck * mix(1.7, 0.55, smoothstep(0.0, 1.0, hh));
        d = smin(d, length(pa - ba * hh) - rr, k);
    }
    d = smin(d, sdBox(p - card.xy, card.zw, cardR), k);
    if (drop.z > 0.2)
        d = smin(d, length(p - drop.xy) - drop.z, k * 0.8);
    return d;
}

vec3 light(vec2 p) {
    float s = min(size.x, size.y);
    vec2 q = p / s;
    float tt = t * 0.022;

    vec2 w = vec2(fbm(q * 0.55 + vec2(tt, -tt * 0.6)),
                  fbm(q * 0.55 + vec2(-tt * 0.7, tt) + 5.2));
    float g = fbm(q * 0.45 + 1.3 * w + vec2(tt * 0.4, 0.0));
    float h = fbm(q * 0.60 - 1.1 * w + 9.1 - tt * 0.3);

    vec3 c = mix(VIOLET, ROSE, smoothstep(0.34, 0.66, g));
    c = mix(c, AMBER, smoothstep(0.50, 0.78, h) * 0.85);
    c = mix(c, TEAL, smoothstep(0.58, 0.82, w.y) * 0.30);

    float flow = g * 2.6 + q.y * 0.35 + tt * 1.5;
    float k1 = 1.0 - abs(sin(flow * 3.14159));
    float k2 = 1.0 - abs(sin(flow * 3.14159 * 0.5 + 1.3));
    float silk = pow(k1, 22.0) * 0.75 + pow(k1, 5.0) * 0.16;
    float silk2 = pow(k2, 48.0) * 0.45 + pow(k2, 8.0) * 0.08;
    float spot = smoothstep(0.30, 0.70, h);
    float soft = smoothstep(0.40, 0.90, g) * smoothstep(0.25, 0.75, h);

    float low = 0.40 + 0.60 * smoothstep(0.0, 1.0, p.y / size.y);
    return c * (soft * 0.20 + (silk + silk2) * spot) * low;
}

vec3 scene(vec2 p) {
    vec2 uv = p / size;
    vec3 base = mix(vec3(0.018, 0.016, 0.028), vec3(0.030, 0.020, 0.040), uv.y);
    vec3 col = base + light(p);

    vec2 c = card.xy;
    float dc = length(p - c);
    col += mix(ROSE, AMBER, 0.35) * exp(-dc / 260.0) * 0.16 * wake;

    float v = length((uv - 0.5) * vec2(size.x / size.y, 1.0));
    col *= 1.0 - smoothstep(0.45, 1.25, v) * 0.75;
    return col;
}

void main() {
    vec2 p = qt_TexCoord0 * size;

    vec2 off = vec2(0.0);
    float ring = 0.0;
    if (ripple.w > 0.001) {
        vec2 rv = p - ripple.xy;
        float rd = length(rv);
        float r = ripple.z * 520.0;
        float band = exp(-pow((rd - r) / 26.0, 2.0));
        float fade = ripple.w * exp(-ripple.z * 1.3);
        ring = band * fade;
        off = normalize(rv + 1e-4) * ring * 9.0;
    }

    vec3 col = scene(p - off);
    col += mix(vec3(1.0, 0.85, 0.9), BAD, rippleBad) * ring * 0.10;

    float d = shape(p);
    vec2 grad = vec2(dFdx(d), dFdy(d));
    float aa = max(length(grad), 0.6);
    vec2 n = grad / aa;
    float fill = 1.0 - smoothstep(-aa, aa, d);

    float shadow = exp(-max(d, 0.0) / 26.0) * (1.0 - fill);
    col *= 1.0 - shadow * 0.55;

    if (fill > 0.0) {
        float depth = clamp(-d / 14.0, 0.0, 1.0);
        vec2 bend = -n * (1.0 - depth) * 22.0;
        vec3 seen = scene(p + bend);
        vec3 glass = vec3(0.012, 0.011, 0.016) + seen * 0.16;

        float rim = exp(d / 1.6);
        vec3 rimCol = seen * 3.2 + vec3(0.10);
        glass += rimCol * rim * 0.55;

        float spec = pow(max(dot(n, normalize(vec2(-0.45, -1.0))), 0.0), 6.0);
        glass += vec3(1.0) * spec * exp(d / 2.2) * 0.35;

        float sheen = pow(0.5 + 0.5 * sin(p.x * 0.010 - t * 0.7 + p.y * 0.02), 24.0);
        glass += mix(ROSE, AMBER, 0.5) * sheen * exp(d / 3.0) * 0.30;

        glass = mix(glass, BAD * 0.9, hot * exp(d / 3.5));
        glass = mix(glass, vec3(0.0), ink);
        col = mix(col, glass, fill);
    }

    float halo = exp(-max(d, 0.0) / 10.0) * (1.0 - fill);
    col += BAD * halo * hot * 0.45;

    col += (hash(p + fract(t) * 91.0) - 0.5) * 0.018;

    float rr = length(p - vec2(isle.x, isle.y));
    float open = smoothstep(reveal - 160.0, reveal, rr);
    col = mix(col, vec3(0.0), open * (1.0 - fill));

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
