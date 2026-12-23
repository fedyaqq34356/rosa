#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    float rad;
    float bevel;
    float wave;
    float lampK;
    vec4 lamp;
    vec4 bead;
    vec4 tint;
    float body;
    vec4 dent;
    vec4 sun;
    vec4 sunTint;
    vec4 torch;
};

float slab(vec2 p, vec2 c, vec2 h, float r) {
    vec2 q = abs(p - c) - h + vec2(r);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

float beadAt(vec2 p) {
    if (bead.z < 1.0) return 0.0;
    float x = clamp((4.0 - slab(p, bead.xy, bead.zw, bead.w)) / (bead.w + 4.0), 0.0, 1.0);
    return x * x * (3.0 - 2.0 * x);
}

float tall(vec2 p) {
    float k = 1.0 - clamp(-slab(p, size * 0.5, size * 0.5, rad) / bevel, 0.0, 1.0);
    float h = bevel * 0.80 * sqrt(max(1.0 - k * k * k, 0.0));
    vec2 q = (p / size - 0.5) * 2.0;
    h += size.y * 0.07 * (1.0 - q.y * q.y) * (1.0 - q.x * q.x * q.x * q.x);
    h += 0.7 * sin(p.x * 0.021 + t) * sin(p.y * 0.034 - t);
    float dl = length(p - lamp.xy);
    if (lamp.z > 1.0) h += 7.0 * lampK * exp(-max(dl - lamp.z, 0.0) / 6.0);
    if (wave > 0.0 && wave < 1.0) {
        float w = dl - lamp.z - wave * 330.0;
        h += 1.5 * (1.0 - wave) * (1.0 - wave) * smoothstep(0.0, 0.08, wave) * sin(w * 0.16) * exp(-w * w / 900.0);
    }
    return h + 6.0 * lampK * beadAt(p);
}

// The hollow under a finger and the one soft ring that leaves it.
vec2 pressed(vec2 p) {
    vec2 v = p - dent.xy;
    float r = length(v);
    float s = clamp(min(size.x, size.y) * 0.30, 8.0, 22.0);
    vec2 o = v * dent.z * 0.90 / s * exp(-r * r / (2.0 * s * s));
    if (dent.w > 0.0 && dent.w < 1.0) {
        float wide = 11.0 + 20.0 * dent.w;
        float x = (r - dent.w * (90.0 + 0.55 * length(size))) / wide;
        float fall = (1.0 - dent.w) * (1.0 - dent.w) * smoothstep(0.02, 0.16, dent.w);
        o += v / max(r, 6.0) * 1.0 * fall * -x * exp(-x * x);
    }
    return o;
}

float softbox(vec3 r) {
    float top = smoothstep(0.62, 0.90, -r.y) * smoothstep(0.98, 0.55, abs(r.x - sun.x * 0.34));
    float turn = smoothstep(-0.30, 0.30, sun.x);
    float side = (smoothstep(0.16, 0.03, abs(r.x - 0.76 + r.y * 0.16)) * (1.0 - turn)
                + smoothstep(0.16, 0.03, abs(r.x + 0.76 - r.y * 0.16)) * turn) * smoothstep(0.80, 0.25, abs(r.y));
    float low = smoothstep(0.55, 0.95, r.y);
    return top * 2.7 + side * 0.9 + low * 0.35;
}

// The edge that faces the sun burns, and a faint haze lies on that side of the pane.
vec3 sunlight(vec2 p, vec3 n) {
    float steep = 1.0 - n.z;
    float face = max(dot(n.xy / max(length(n.xy), 0.02), normalize(sun.xy)), 0.0);
    vec2 u = (p / size - 0.5) * 2.0;
    float haze = max(0.0, 0.5 * dot(u, sun.xy) + 0.10);
    return sunTint.rgb * sun.w * (smoothstep(0.03, 0.55, steep) * pow(face, 5.0) * 0.75 + haze * haze * haze * 0.16);
}

// The pointer is a small lamp floating over the glass.
vec3 torchlight(vec2 p, vec3 r, float nz) {
    vec3 L = vec3(torch.xy - p, 46.0);
    float away = length(L.xy);
    float hot = pow(clamp(dot(r, L / length(L)), 0.0, 1.0), 12.0) * 0.10 * exp(-away / 150.0);
    float rim = (1.0 - nz) * 0.62 * exp(-away / 78.0);
    return sunTint.rgb * torch.z * (hot + rim + 0.030 * exp(-away * away / 9000.0));
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float a = clamp(0.5 - slab(p, size * 0.5, size * 0.5, rad), 0.0, 1.0);
    vec2 e = vec2(0.7, 0.0);
    vec2 g = vec2(tall(p + e.xy) - tall(p - e.xy), tall(p + e.yx) - tall(p - e.yx)) / 1.4;
    vec2 push = vec2(0.0);
    if (dent.z > 0.002 || dent.w > 0.0) {
        push = pressed(p) * smoothstep(0.0, 5.0, -slab(p, size * 0.5, size * 0.5, rad));
        g += push;
    }
    vec3 n = normalize(vec3(-g, 1.0));
    float nz = n.z;
    vec3 r = vec3(2.0 * nz * n.xy, 2.0 * nz * nz - 1.0);
    float fres = 0.045 + 0.955 * pow(1.0 - nz, 4.0);

    float b = beadAt(p) * lampK;
    vec3 col = sunTint.rgb * sun.w * softbox(r) * fres * 1.7 * (1.0 - 0.75 * smoothstep(0.0, 0.3, b));
    col += sunTint.rgb * sun.w * pow(clamp(dot(r, sun.xyz), 0.0, 1.0), 90.0) * 0.38 * (1.0 - 0.6 * smoothstep(0.0, 0.3, b));

    col += sunlight(p, n);
    if (torch.z > 0.001) col += torchlight(p, r, nz);

    if (lampK > 0.001) {
        vec3 L = vec3(lamp.xy, 34.0) - vec3(p, 0.0);
        float dl = length(L.xy);
        vec3 l = L / max(length(L), 1.0);
        float away = max(dl - lamp.z, 0.0);
        col += tint.rgb * lampK * lamp.w * (0.085 * exp(-away / 34.0)
             + (1.0 - nz) * 0.85 * exp(-away / 95.0)
             + pow(clamp(dot(r, l), 0.0, 1.0), 14.0) * 0.30 * exp(-away / 170.0));
        float pool = pow(clamp(dot(n, normalize(vec3(0.20, 0.70, 0.55))), 0.0, 1.0), 3.0);
        col += tint.rgb * b * (0.13 + 0.34 * pool + 0.5 * (1.0 - nz));
    }
    float lean = dot(push, vec2(0.41, 0.91));
    float shade = smoothstep(0.02, 0.60, -lean) * 0.55;
    col = col * (1.0 - shade) + mix(vec3(0.86, 0.93, 1.0), tint.rgb, 0.35) * smoothstep(0.02, 0.60, lean) * 0.27;
    col = 1.0 - exp(-col);
    col += (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
    col = max(col, vec3(0.0));
    // body 0: only the reflections stay, the liquid below shows through.
    float cover = max(max(body, shade * 0.7), max(col.r, max(col.g, col.b)));
    fragColor = vec4(col * a, cover * a) * qt_Opacity;
}
