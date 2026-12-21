#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 isle;
    vec4 no;
    vec4 hush;
    vec4 rim;
    vec4 red;
    float isleR;
    float g;
    float cups;
    float tilt;
    float t;
    float wave;
};

float box(vec2 p, vec2 b, float r) {
    r = min(r, min(b.x, b.y));
    vec2 d = abs(p) - b + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

float smin(float a, float b, float k) {
    k = max(k, 0.001);
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }

vec2 place(vec2 p) { return rot(tilt) * (p - isle.xy); }

float handset(vec2 q) {
    float hw = mix(isle.z, 146.0, g), hh = mix(isle.w, 19.0, g);
    float n = q.x / max(hw, 1.0);
    vec2 a = q;
    a.y -= 9.0 * g * n * n;
    float d = box(a, vec2(hw, hh), mix(isleR, 19.0, g));
    if (cups > 0.001) {
        vec2 c = vec2(abs(q.x) - (hw - 33.0), q.y - mix(2.0, 33.0, cups));
        float w = 1.6 * sin(t * 4.3 + sign(q.x) * 1.4) * cups;
        c = rot(-0.16 * cups) * c;
        d = smin(d, box(c, vec2(mix(18.0, 33.0, cups), mix(8.0, 21.0, cups) + w), 15.0), mix(6.0, 20.0, cups));
    }
    return d;
}

float drops(vec2 p, float d) {
    if (no.z > 0.5) d = smin(d, length(p - no.xy) - no.z, no.w);
    if (hush.z > 0.5) d = smin(d, length(p - hush.xy) - hush.z, hush.w);
    return d;
}

float field(vec2 p) { return drops(p, handset(place(p))); }

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = field(p);
    float a = 1.0 - smoothstep(-0.7, 0.7, d);
    vec2 e = vec2(1.0, 0.0);
    vec2 n = vec2(field(p + e.xy) - field(p - e.xy), field(p + e.yx) - field(p - e.yx));
    n /= max(length(n), 0.001);

    vec3 col = vec3(0.0);
    float nearNo = no.z > 0.5 ? 1.0 - smoothstep(no.z * 0.7, no.z * 1.5, length(p - no.xy)) : 0.0;
    col = mix(col, red.rgb, nearNo * red.a);
    float edge = smoothstep(-5.0, -0.5, d);
    col += edge * g * (0.10 + 0.30 * pow(max(dot(n, normalize(vec2(-0.5, -0.86))), 0.0), 3.0));
    col += rim.rgb * edge * rim.a * max(n.y, 0.0);

    float ring = 0.0;
    if (wave > 0.001 && wave < 0.999) {
        vec2 q = place(p);
        vec2 c = vec2(abs(q.x) - 113.0, q.y - 40.0);
        float r = 26.0 + 74.0 * wave;
        float side = smoothstep(0.1, 0.9, c.x / max(length(c), 1.0));
        ring = exp(-pow((length(c) - r) / 2.2, 2.0)) * side * (1.0 - wave) * (1.0 - wave) * smoothstep(0.0, 0.1, wave);
    }
    vec4 o = vec4(col * a, a);
    vec2 h = (place(p) - vec2(0.0, 46.0)) / vec2(92.0, 34.0);
    o.a = max(o.a, 0.62 * cups * exp(-dot(h, h) * 1.3));
    o += vec4(rim.rgb, 1.0) * ring * 0.55 * cups * (1.0 - a);
    fragColor = o * qt_Opacity;
}
