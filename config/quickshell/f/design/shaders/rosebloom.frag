#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float bloom;
    float glow;
    float wilt;
    float burst;
    float spin;
    float px;
    vec4 petal;
    vec4 deep;
    vec4 light;
    vec4 bad;
};

const float TAU = 6.2831853;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0;
    p.y = -p.y;

    float sag = wilt * 0.10;
    vec2 q = p;
    q.y += sag * dot(q, q);
    float r = length(q);
    float th = atan(q.y, q.x);
    float aa = px * 2.0;

    vec3 col = vec3(0.0);
    float alpha = 0.0;

    float halo = glow * 0.55 + 0.12;
    float hr = mix(0.38, 0.62, bloom);
    float h = exp(-pow(r / hr, 2.0) * 1.6) * halo;
    vec3 haloCol = mix(petal.rgb, light.rgb, 0.35);
    haloCol = mix(haloCol, bad.rgb * 0.6, wilt);
    col = haloCol * h;
    alpha = h;

    float br = 0.28 + burst * 0.78;
    float ring = exp(-pow((r - br) / (0.018 + burst * 0.05), 2.0)) * (1.0 - burst) * step(0.001, burst);
    col += light.rgb * ring * 0.9;
    alpha += ring * 0.9;

    const int L = 8;
    float breath = sin(time * 1.15) * 0.012 * (1.0 - wilt * 0.7);
    for (int i = 0; i < L; i++) {
        float fi = float(i);
        float k = fi / float(L - 1);
        float start = k * 0.5;
        float o = smoothstep(start, start + 0.5, bloom);
        float n = i < 5 ? 5.0 : (i < 7 ? 3.0 : 2.0);
        float budR = 0.36 * pow(0.82, fi);
        float openR = 0.74 * pow(0.79, fi);
        float R = mix(budR, openR, o) * (1.0 + breath * (1.0 - k));
        float off = fi * 0.97 + spin * (0.25 + k * 0.6) + (1.0 - o) * 1.1 * (1.0 - k);
        float seg = TAU / n;
        float a = mod(th - off + seg * 0.5, seg) - seg * 0.5;
        float s = cos(a * n * 0.5);
        float ex = mix(0.16, mix(0.30, 0.55, k), o);
        float tip = 1.0 + 0.045 * o * sin(a * n * 1.7 + fi);
        float notch = 1.0 - 0.06 * o * exp(-pow(a * n * 1.8, 2.0));
        float edge = R * pow(max(s, 0.0), ex) * notch * tip;
        float droop = 1.0 - wilt * 0.22 * (1.0 - k) * (0.6 + 0.4 * sin(fi * 3.1 + a * 5.0));
        edge *= droop;

        float d = r - edge;
        float shadow = (1.0 - smoothstep(0.0, 0.05 + 0.05 * (1.0 - k), d)) * step(0.0, d) * alpha;
        col *= 1.0 - shadow * 0.55;

        float inside = 1.0 - smoothstep(-aa, aa, d);
        if (inside <= 0.0)
            continue;

        float inner = R * 0.79 * 0.85;
        float tt = clamp((r - inner) / max(edge - inner, 1e-3), 0.0, 1.0);
        vec3 c = mix(deep.rgb, petal.rgb, smoothstep(0.0, 0.85, tt));
        float crease = 0.70 + 0.30 * smoothstep(0.0, 0.5, s);
        c *= crease;
        float rim = smoothstep(0.86, 1.0, tt) * (0.2 + 0.4 * o);
        c = mix(c, light.rgb, rim * 0.5);
        vec2 ld = normalize(vec2(-0.55, 0.85));
        float lit = dot(q / max(r, 1e-4), ld) * 0.09 * (0.5 + 0.5 * o);
        c += lit;
        c *= mix(1.0, 0.70, k);
        float lum = dot(c, vec3(0.299, 0.587, 0.114));
        vec3 dead = mix(vec3(lum) * vec3(0.78, 0.70, 0.66), bad.rgb * lum * 1.1, 0.35);
        c = mix(c, dead, wilt * 0.85);

        col = mix(col, c, inside);
        alpha = mix(alpha, 1.0, inside);
    }

    float coreR = mix(0.03, 0.045, bloom);
    float core = 1.0 - smoothstep(coreR - aa, coreR + aa, r);
    float sw = 0.5 + 0.5 * sin(th * 2.0 + r * 70.0 - spin * 1.5);
    vec3 coreCol = mix(deep.rgb * 0.45, deep.rgb * 0.8, sw);
    coreCol = mix(coreCol, vec3(dot(coreCol, vec3(0.33))) * 0.8, wilt);
    col = mix(col, coreCol, core * (0.55 + 0.45 * (1.0 - bloom)));

    if (glow > 0.01) {
        for (int j = 0; j < 22; j++) {
            float fj = float(j);
            float sp = 0.10 + hash(fj) * 0.16;
            float life = fract(time * sp + hash(fj + 7.0));
            float ang = (hash(fj + 3.0) - 0.5) * 1.9 + 1.5708;
            float dist = 0.12 + life * 0.85;
            vec2 pp = vec2(cos(ang), sin(ang)) * dist;
            pp.x += sin(time * 1.3 + fj) * 0.04 * life;
            float sz = (0.006 + hash(fj + 11.0) * 0.010) * (1.0 - life * 0.5);
            float dd = length(p - pp);
            float dot_ = (1.0 - smoothstep(sz * 0.4, sz + aa, dd)) * sin(life * 3.14159) * glow;
            vec3 pc = mix(light.rgb, petal.rgb, hash(fj + 5.0));
            col = mix(col, pc, dot_ * (1.0 - alpha * 0.6));
            alpha = max(alpha, dot_);
        }
    }

    float fadeOut = 1.0 - smoothstep(0.92, 1.0, length(p));
    fragColor = vec4(col * fadeOut, alpha * fadeOut) * qt_Opacity;
}
