#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec2 c;
    float rad;
    float k;
    float fail;
    float open;
    float charge;
    float beads;
    float gap;
    vec4 sun;
    vec4 sunTint;
};

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void main() {
    vec2 v = (qt_TexCoord0 * size - c) / rad;
    float r = length(v);
    vec2 d = v / max(r, 1e-4);
    float px = 1.5 / rad;
    float disc = smoothstep(1.0 + px, 1.0 - px, r);
    float o = max(r - 1.0, 0.0);

    // Long quiet streamers, then fine silk along the same directions.
    float wide = noise(d * 1.7 + vec2(t * 0.020, 3.1)) * 0.65 + noise(d * 3.9 - vec2(t * 0.028, 8.4)) * 0.35;
    float silk = noise(d * 17.0 + vec2(o * 1.6, t * 0.045)) * 0.6 + noise(d * 41.0 + vec2(t * 0.03, o * 2.4)) * 0.4;
    float reach = mix(3.0, 11.0, 1.0 - smoothstep(0.20, 0.78, wide));
    float alive = k * (1.0 - 0.88 * fail);
    float corona = exp(-o * reach) * (0.26 + 0.74 * silk) * (0.42 + 0.25 * charge);
    corona += exp(-o * 26.0) * 0.55;
    float halo = exp(-o * 2.1) * 0.085;
    float limb = exp(-abs(r - 1.0) * 95.0) * 0.85;

    vec2 s = normalize(sun.xy);
    float bead = length(v - s);
    float gem = exp(-bead * 24.0) * (0.75 + 2.2 * charge) + exp(-bead * 6.5) * 0.13;
    // Every typed letter is a bead of light on the lower limb.
    float seat = (beads - 1.0) * 0.5;
    float at = clamp(floor(atan(v.x, v.y) / gap + seat + 0.5), 0.0, max(ceil(beads) - 1.0, 0.0));
    float ang = (at - seat) * gap;
    float bd = length(v - vec2(sin(ang), cos(ang)));
    float lit = clamp(beads - at, 0.0, 1.0);
    float pearl = lit * (exp(-bd * bd * 2600.0) * 3.2 + exp(-bd * bd * 420.0) * 0.55);
    float span = beads * gap * 0.5 + 0.10;
    float arc = clamp(beads, 0.0, 1.0) * smoothstep(span + 0.25, span - 0.10, abs(atan(v.x, v.y)));
    pearl += arc * exp(-abs(r - 1.0) * 16.0) * 0.20;

    float go = open * open * (3.0 - 2.0 * open);
    float rise = length(v - vec2(0.0, 1.0));
    // The light rises, washes over and is gone: the last frame is the plain wallpaper.
    float dawn = 4.0 * go * (1.0 - go) * exp(-rise * mix(9.0, 0.9, go)) * mix(0.55, 1.0, sun.w);

    vec3 warm = mix(vec3(1.0, 0.97, 0.93), sunTint.rgb, 0.70);
    vec3 hue = mix(warm, vec3(1.0, 0.24, 0.16), fail * 0.85);
    float outer = 1.0 - disc * (1.0 - go);
    float low = ((corona + halo) * outer + limb * (0.35 + 0.65 * outer)) * (1.0 - go);
    vec3 col = hue * low * alive + warm * gem * k * (1.0 - fail) * (1.0 - go) * mix(outer, 1.0, 0.30)
             + mix(warm, vec3(1.0, 0.24, 0.16), fail) * pearl * k * (1.0 - go) + warm * dawn;
    col = 1.0 - exp(-col * 1.35);
    col += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
    col = max(col, vec3(0.0));

    float dark = disc * k * (1.0 - go);
    // The sky dims around the covered sun.
    float dusk = mix(0.34, 0.93, smoothstep(0.0, 1.9, o)) * k * (1.0 - go) * (1.0 - disc);
    fragColor = vec4(col, clamp(dark + dusk + max(col.r, max(col.g, col.b)) * 0.5, 0.0, 1.0)) * qt_Opacity;
}
