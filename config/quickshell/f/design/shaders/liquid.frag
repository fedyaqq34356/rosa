#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    float fuse;
    float corner;
    float bevel;
    float gloss;
    float fillAlpha;
    float stroke;
    float strokeAlpha;
    float lampK;
    float count;
    float swell;
    vec4 fillColor;
    vec4 strokeColor;
    vec4 tint;
    vec4 lamp;
    vec4 bead;
    vec4 r0;
    vec4 r1;
    vec4 r2;
    vec4 r3;
    mat4 modes;
    vec4 hand;
    mat4 near;
    mat4 far;
    float live;
    vec4 sun;
    vec4 sunTint;
    vec4 torch;
};

const float PI = 3.14159265;

float slab(vec2 p, vec2 c, vec2 h, float r) {
    vec2 q = abs(p - c) - h + vec2(r);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

float smin(float a, float b, float k) {
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

float one(vec2 p, vec4 r) {
    return slab(p, r.xy, r.zw, min(corner, min(r.z, r.w)));
}

float body(vec2 p) {
    float d = one(p, r0);
    if (count > 1.5) d = smin(d, one(p, r1), fuse);
    if (count > 2.5) d = smin(d, one(p, r2), fuse);
    if (count > 3.5) d = smin(d, one(p, r3), fuse);
    return d;
}

float beadAt(vec2 p) {
    if (bead.z < 1.0) return 0.0;
    float x = clamp((4.0 - slab(p, bead.xy, bead.zw, bead.w)) / (bead.w + 4.0), 0.0, 1.0);
    return x * x * (3.0 - 2.0 * x);
}

// Surface elevation (x) and its slope (yz): sum of standing modes of the basin.
vec3 sea(vec2 q) {
    vec2 L = r0.zw * 2.0;
    vec2 u = clamp(q / L, 0.0, 1.0);
    vec2 inside = step(vec2(0.0), q) * step(q, L);
    float cy1 = cos(PI * u.y), sy1 = sin(PI * u.y);
    float cy2 = cos(2.0 * PI * u.y), sy2 = sin(2.0 * PI * u.y);
    float c1 = cos(PI * u.x), s1 = sin(PI * u.x);
    float c = 1.0, s = 0.0;
    vec3 o = vec3(0.0);
    for (int n = 0; n <= 8; n++) {
        float a0 = n > 0 ? modes[(n - 1) / 4][(n - 1) - ((n - 1) / 4) * 4] : 0.0;
        float a1 = n < 5 ? modes[(n + 8) / 4][(n + 8) - ((n + 8) / 4) * 4] : 0.0;
        float a2 = n < 3 ? modes[(n + 13) / 4][(n + 13) - ((n + 13) / 4) * 4] : 0.0;
        float row = a0 + a1 * cy1 + a2 * cy2;
        o.x += c * row;
        o.y -= s * float(n) * PI / L.x * row;
        o.z -= c * PI / L.y * (a1 * sy1 + 2.0 * a2 * sy2);
        float cn = c * c1 - s * s1;
        s = s * c1 + c * s1;
        c = cn;
    }
    o.yz *= inside;
    return o * swell;
}

// Slope of one packet of capillary-gravity waves, k = 0.11 1/px:
// crests run at w/k = 492 px/s, the packet itself at dw/dk = 375 px/s.
vec2 packet(vec2 v, float age, float amp) {
    float r = length(v);
    float s = 24.0 + 46.0 * age;
    float x = (r - 375.0 * age) / s;
    if (abs(x) > 3.2) return vec2(0.0);
    float a = amp * exp(-x * x * 0.5 - 1.7 * age) * smoothstep(0.0, 0.05, age)
            * smoothstep(1.5, 1.1, age) / sqrt(1.0 + r / 60.0);
    float ph = 0.11 * (r - 492.0 * age);
    return v / max(r, 6.0) * a * (-0.11 * sin(ph) - x / s * cos(ph));
}

// Walls mirror the wave: the nearest two are drawn as image sources.
vec2 ripples(vec2 q) {
    vec2 L = r0.zw * 2.0;
    vec2 o = vec2(0.0);
    if (hand.z > 0.001) {
        vec2 v = q - hand.xy;
        o += v * hand.z / 484.0 * exp(-dot(v, v) / 968.0);
    }
    for (int i = 0; i < 8; i++) {
        if (float(i) >= live) break;
        vec4 d = i < 4 ? near[i] : far[i - 4];
        vec2 m = mix(-d.xy, 2.0 * L - d.xy, step(L * 0.5, d.xy));
        o += packet(q - d.xy, d.z, d.w)
           + packet(q - vec2(m.x, d.y), d.z, d.w)
           + packet(q - vec2(d.x, m.y), d.z, d.w);
    }
    return o;
}

float tall(vec2 p, float lift) {
    vec2 q = p - r0.xy + r0.zw;
    float deep = clamp((-body(p) + lift) / bevel, 0.0, 1.0);
    float k = 1.0 - deep;
    float h = bevel * 0.80 * sqrt(max(1.0 - k * k * k, 0.0));
    vec2 w = clamp((p - r0.xy) / r0.zw, -1.0, 1.0);
    h += min(r0.w * 0.14, 14.0) * (1.0 - w.y * w.y) * (1.0 - w.x * w.x * w.x * w.x);
    h += 0.7 * lampK * step(1.0, lamp.z) * sin(q.x * 0.021 + t) * sin(q.y * 0.034 - t);
    if (lamp.z > 1.0) h += 7.0 * lampK * exp(-max(length(q - lamp.xy) - lamp.z, 0.0) / 6.0);
    return h + 6.0 * lampK * beadAt(q);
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
    vec2 q = p - r0.xy + r0.zw;
    vec3 w = sea(q);
    float lift = clamp(w.x * 0.45, -2.5, 2.5);
    float d = body(p) - lift;
    float a = clamp(0.5 - d, 0.0, 1.0);
    if (a <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec3 col = vec3(0.0);
    if (gloss > 0.001) {
        vec2 e = vec2(0.7, 0.0);
        vec2 g = vec2(tall(p + e.xy, lift) - tall(p - e.xy, lift),
                      tall(p + e.yx, lift) - tall(p - e.yx, lift)) / 1.4;
        vec2 calm = smoothstep(0.0, 6.0, -d) * vec2(1.0);
        vec2 rip = ripples(q) * calm;
        vec2 slope = w.yz * calm + rip;
        vec3 n = normalize(vec3(-g - slope, 1.0));
        float nz = n.z;
        vec3 r = vec3(2.0 * nz * n.xy, 2.0 * nz * nz - 1.0);
        float fres = 0.045 + 0.955 * pow(1.0 - nz, 4.0);
        float b = beadAt(q) * lampK;
        float skin = smoothstep(0.0, 0.3, b);

        col = sunTint.rgb * sun.w * softbox(r) * fres * 1.7 * (1.0 - 0.75 * skin);
        col += sunTint.rgb * sun.w * pow(clamp(dot(r, sun.xyz), 0.0, 1.0), 90.0) * 0.38 * (1.0 - 0.6 * skin);

        // Ripples catch the room light only where the surface really tilts.
        float tilt = dot(slope, normalize(vec2(0.45, 1.0)));
        col += vec3(0.86, 0.93, 1.0) * smoothstep(0.02, 0.30, tilt) * 0.20;
        float crest = dot(rip, normalize(vec2(0.45, 1.0)));
        col += mix(vec3(0.86, 0.93, 1.0), tint.rgb, 0.35) * (smoothstep(0.012, 0.26, crest) * 0.26 + smoothstep(0.012, 0.30, -crest) * 0.07);

        col += sunlight(q, n);
        if (torch.z > 0.001) col += torchlight(q, r, nz);

        if (lampK > 0.001) {
            vec3 L = vec3(lamp.xy, 34.0) - vec3(q, 0.0);
            float dl = length(L.xy);
            vec3 l = L / max(length(L), 1.0);
            float away = max(dl - lamp.z, 0.0);
            col += tint.rgb * lampK * lamp.w * (0.085 * exp(-away / 34.0)
                 + (1.0 - nz) * 0.85 * exp(-away / 95.0)
                 + pow(clamp(dot(r, l), 0.0, 1.0), 14.0) * 0.30 * exp(-away / 170.0));
            float pool = pow(clamp(dot(n, normalize(vec3(0.20, 0.70, 0.55))), 0.0, 1.0), 3.0);
            col += tint.rgb * b * (0.13 + 0.34 * pool + 0.5 * (1.0 - nz));
        }
        col = (1.0 - exp(-col)) * gloss;
        col += (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * gloss;
        col = max(col, vec3(0.0));
    }

    float lum = max(col.r, max(col.g, col.b));
    vec3 rgb = fillColor.rgb * fillAlpha * (1.0 - lum) + col;
    float alpha = max(fillAlpha, lum);
    if (stroke > 0.0) {
        float band = smoothstep(-stroke - 1.0, -stroke + 1.0, d) * strokeAlpha;
        rgb = mix(rgb, strokeColor.rgb, band);
        alpha = mix(alpha, 1.0, band);
    }
    fragColor = vec4(rgb, alpha) * a * qt_Opacity;
}
