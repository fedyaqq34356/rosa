#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 origin;
    vec4 body;
    vec4 tail;
    vec4 isle;
    vec4 crop;
    vec4 rim;
    float corner;
    float isleR;
    float fuse;
    float wob;
    float lens;
    float t;
    float ring;
    float ringK;
    float ink;
    float gloss;
};
layout(binding = 1) uniform sampler2D src;

float box(vec2 p, vec4 r, float rad) {
    rad = min(rad, min(r.z, r.w));
    vec2 d = abs(p - r.xy) - r.zw + vec2(rad);
    return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - rad;
}

float smin(float a, float b, float k) {
    k = max(k, 0.001);
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

float bodyOnly(vec2 p) {
    vec2 q = p - body.xy;
    vec2 qn = q / max(body.zw, vec2(1.0));
    float a = atan(qn.y, qn.x);
    float w = wob * (0.55 * sin(a * 3.0 + t * 5.1) + 0.45 * sin(a * 5.0 - t * 3.7));
    return box(p, body, corner) + w;
}

float liquid(vec2 p) {
    float d = bodyOnly(p);
    if (tail.z > 0.5) d = smin(d, length(p - tail.xy) - tail.z, tail.w);
    return d;
}

float field(vec2 p) {
    float d = liquid(p);
    if (isle.w > 0.5) d = smin(d, box(p, isle, isleR), fuse);
    return d;
}

vec3 pick(vec2 q) {
    vec2 l = clamp((q - body.xy) / max(body.zw * 2.0, vec2(1.0)) + 0.5, vec2(0.002), vec2(0.998));
    vec4 c = texture(src, crop.xy + l * crop.zw);
    return c.rgb + vec3(0.035, 0.035, 0.042) * (1.0 - c.a);
}

void main() {
    vec2 p = qt_TexCoord0 * size + origin;
    float d = field(p);
    float aa = max(fwidth(d), 0.5);
    float inside = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);

    float dI = 1e6;
    if (isle.w > 0.5) {
        dI = box(p, isle, isleR);
        inside *= smoothstep(-1.5, 0.0, dI);
    }
    if (inside <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 e = vec2(1.0, 0.0);
    vec2 n = vec2(field(p + e.xy) - field(p - e.xy), field(p + e.yx) - field(p - e.yx));
    n /= max(length(n), 0.0001);

    float L = max(lens, 0.001);
    float edge = 1.0 - smoothstep(0.0, L, -d);
    edge *= step(0.01, lens);
    float bend = edge * edge;

    vec2 c = p - body.xy;
    float r = length(c);
    float wv = (r - ring) / 34.0;
    float wave = sin((r - ring) * 0.11) * exp(-wv * wv) * ringK;
    vec2 off = -n * bend * L * 0.85 + c / max(r, 1.0) * wave * 11.0;

    vec3 col;
    float ca = bend * 0.9 + abs(wave) * 1.2;
    if (ca > 0.02) {
        col = vec3(0.0);
        for (int i = 0; i < 4; i++) {
            vec2 q = p + off + n * (float(i) - 1.5) * bend * 1.5;
            col.r += pick(q - n * ca).r;
            col.g += pick(q).g;
            col.b += pick(q + n * ca).b;
        }
        col *= 0.25;
    } else {
        col = pick(p + off);
    }

    float neck = 0.0;
    if (isle.w > 0.5) neck = 1.0 - smoothstep(0.0, max(fuse, 1.0) * 0.9, dI);
    float away = smoothstep(0.0, 10.0, bodyOnly(p));
    float dark = clamp(max(ink, max(neck, away)), 0.0, 1.0);
    col = mix(col, vec3(0.0), dark);

    float up = clamp(dot(n, normalize(vec2(-0.45, -0.9))), 0.0, 1.0);
    float low = clamp(dot(n, normalize(vec2(0.45, 0.9))), 0.0, 1.0);
    float line = 1.0 - smoothstep(0.0, 2.2, abs(d + 1.6));
    float shine = (up * up * up * (0.55 * line + 0.22 * bend) + low * low * low * 0.30 * line) * gloss;
    shine *= 1.0 - neck;
    col += vec3(shine);
    col += rim.rgb * rim.a * (0.75 * line + 0.45 * bend) * (1.0 - neck);
    col += max(wave, 0.0) * 0.16;

    float a = inside * qt_Opacity;
    fragColor = vec4(clamp(col, 0.0, 1.0) * a, a);
}
