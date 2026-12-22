#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pour;
    vec2 size;
    float melt;
    float lineH;
    float cells;
    float t;
    vec4 tint;
    float pen;
    mat4 pearls;
};
layout(binding = 1) uniform sampler2D src;
layout(binding = 2) uniform sampler2D map;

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

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 soak(vec2 q, float r) {
    vec4 s = texture(src, q / size) * 1.4;
    float w = 1.4;
    for (int i = 0; i < 28; i++) {
        float f = float(i) + 0.5;
        float a = f * 2.39996;
        float m = sqrt(f / 28.0);
        float g = exp(-m * m * 1.6);
        s += texture(src, (q + vec2(cos(a), sin(a)) * m * r) / size) * g;
        w += g;
    }
    return s / w;
}

// How far the ink under this pixel has risen: 0 deep, 1 on the surface.
float risen(vec2 p) {
    float grain = noise(p * 0.05);
    float k = clamp(pour * 1.9 - 0.55 * p.x / size.x - 0.35 * grain, 0.0, 1.0);
    return k;
}

vec4 rising(vec2 p) {
    float k = risen(p);
    if (k > 0.998) return texture(src, qt_TexCoord0);
    float u = 1.0 - k;
    vec2 curl = vec2(noise(p * 0.035 + vec2(t, 3.0)), noise(p * 0.030 + vec2(7.0, -t))) - 0.5;
    vec4 s = soak(p + curl * 9.0 * u * u - vec2(0.0, 5.0 * u * u), 6.5 * u);
    float a = s.a;
    vec3 c = s.rgb / max(a, 0.001);
    c = mix(c, tint.rgb, 0.40 * u);
    float body = mix(a, smoothstep(0.02, 0.80, a), min(1.0, u * 2.0));
    return vec4(c, 1.0) * body * smoothstep(0.0, 0.7, k);
}

// Letters swell into one thread of ink; the thread necks, tears and every
// piece of it pulls together into a pearl, as any thin jet does.
vec4 melting(vec2 p) {
    float half_ = cells > 1.5 ? 0.5 * (pearls[1].x - pearls[0].x) : pearls[0].x - 14.0;
    float swell = smoothstep(0.0, 0.42, melt);
    float jet = smoothstep(0.22, 0.52, melt);
    float pull = smoothstep(0.46, 1.0, melt);
    vec2 q = p;
    float mid = pearls[0].y;
    q.y = mid + (p.y - mid) / mix(1.0, 0.42, smoothstep(0.10, 0.55, melt));
    q.y += (noise(vec2(p.x * 0.05, t)) - 0.5) * 5.0 * swell;
    float text = soak(q, 0.4 + 5.5 * swell).a * (1.0 - smoothstep(0.40, 0.62, melt));

    float field = 0.0;
    vec4 bead = vec4(0.0);
    for (int i = 0; i < 4; i++) {
        if (float(i) >= cells) break;
        vec4 d = pearls[i];
        vec2 v = p - d.xy;
        float reach = half_ * (1.0 - pull);
        float along = clamp(abs(v.x) / max(half_, 1.0), 0.0, 1.0);
        float r = mix(2.3, d.z, pull) * jet * (1.0 - 0.75 * smoothstep(0.42, 0.62, melt) * along * along * (1.0 - pull));
        v.x -= clamp(v.x, -reach, reach);
        float soft = mix(5.0, 1.0, jet);
        field = max(field, clamp((r - length(v)) / soft + 0.5, 0.0, 1.0) * jet);
        vec4 b = pearl(v, vec2(max(r, 0.5)), tint.rgb);
        bead = b + bead * (1.0 - b.a);
    }
    float cut = smoothstep(0.0, 0.30, melt);
    float a = mix(text, smoothstep(0.10, 0.46, text), cut);
    vec3 milk = mix(vec3(0.95, 0.965, 1.0), vec3(0.88, 0.90, 0.97), swell);
    vec4 ink = vec4(milk, 1.0) * max(a, field);
    return mix(ink, bead, smoothstep(0.55, 0.85, melt));
}

// The pen: unwritten strokes are not there yet, fresh ones stand proud and shine.
vec4 written(vec2 p) {
    vec4 m = texture(map, qt_TexCoord0);
    float left = 1.0 - m.a;
    vec4 s = texture(src, qt_TexCoord0);
    if (m.r < 0.004) return s * left;
    vec2 e = 0.5 / size;
    float n = texture(src, qt_TexCoord0 + vec2(0.0, -e.y)).a, u = texture(src, qt_TexCoord0 + vec2(0.0, e.y)).a;
    float w = texture(src, qt_TexCoord0 + vec2(-e.x, 0.0)).a, o = texture(src, qt_TexCoord0 + vec2(e.x, 0.0)).a;
    float fat = max(s.a, max(max(n, u), max(w, o)));
    float a = mix(s.a, fat, m.r * 0.35);
    float lit = clamp((u - n) * 0.9 + (o - w) * 0.5, 0.0, 1.0);
    vec3 dry = s.rgb / max(s.a, 0.001);
    if (s.a < 0.02) dry = vec3(0.95, 0.965, 1.0);
    vec3 ink = mix(dry, tint.rgb, 0.62 * m.r) + lit * 0.35 * m.r;
    return vec4(min(ink, vec3(1.0)), 1.0) * a * left;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    fragColor = (melt > 0.0 ? melting(p) : pen > 0.5 ? written(p) : rising(p)) * qt_Opacity;
}
