// Ported from Libraries.dev voice-glow (MIT, Jakub Antalik)
// "pill" preset (150x44 design), dark theme, colorful palette. Inner + stroke + bloom + band in one pass.
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    float time;
    float level;        // 0..1, already the "eff" level (voice + idle breathing)
    float cornerRadius; // 22
    float presence;     // 0..1
    vec2 size;          // 150 x 44
};

const float PI = 3.14159265359;

// ---- pill geometry (scale 0.45 applied) --------------------------------
const float SCALE = 0.45;
const float GLOW_W = 0.65 * 0.45;
const float GLOW_H = 0.95 * 0.45;
const float RANGE_W = 0.8 * 0.45;
const float RANGE_H = 0.7 * 0.45;
const float CORE = 0.25 * 0.45;
const float GLOW_SIZE = 0.95 * 0.45;
const float LOBE_SPACING = 0.45 * 0.45;
const float BEND = 23.0 * 0.45;
const float BAND_W = 1.85 * 0.45;
const float BAND_OFF = -16.0 * 0.45;
const float BRIGHT = 1.35;
const float SAT = 1.5;

// x, w, h, band
vec4 lobe(int i) {
    if (i == 0) return vec4(0., 74., 46., 0.);
    if (i == 1) return vec4(-36., 54., 40., 1.);
    if (i == 2) return vec4(36., 54., 40., 1.);
    if (i == 3) return vec4(-72., 48., 32., 2.);
    if (i == 4) return vec4(72., 48., 32., 2.);
    if (i == 5) return vec4(-108., 42., 26., 1.);
    return vec4(108., 42., 26., 1.);
}
vec3 pal(int i) {
    if (i == 0) return vec3(255., 70., 120.);
    if (i == 1) return vec3(60., 190., 255.);
    if (i == 2) return vec3(175., 70., 255.);
    if (i == 3) return vec3(60., 220., 130.);
    if (i == 4) return vec3(255., 150., 40.);
    if (i == 5) return vec3(90., 100., 255.);
    return vec3(40., 200., 190.);
}

float rrSDF(vec2 p, vec2 hs, float r) {
    vec2 q = abs(p) - hs + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec4 over(vec4 s, vec4 d) { return s + d * (1.0 - s.a); }

mat3 colorMatrix(float hueDeg) {
    float rad = hueDeg * PI / 180.0, c = cos(rad), s = sin(rad);
    vec3 h0 = vec3(0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715, 0.072 - c * 0.072 + s * 0.928);
    vec3 h1 = vec3(0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140, 0.072 - c * 0.072 - s * 0.283);
    vec3 h2 = vec3(0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715, 0.072 + c * 0.928 + s * 0.072);
    h0 *= BRIGHT; h1 *= BRIGHT; h2 *= BRIGHT;
    float k = SAT;
    vec3 s0 = vec3(0.213 + 0.787 * k, 0.715 - 0.715 * k, 0.072 - 0.072 * k);
    vec3 s1 = vec3(0.213 - 0.213 * k, 0.715 + 0.285 * k, 0.072 - 0.072 * k);
    vec3 s2 = vec3(0.213 - 0.213 * k, 0.715 - 0.715 * k, 0.072 + 0.928 * k);
    return transpose(mat3(s0.x * h0 + s0.y * h1 + s0.z * h2,
                          s1.x * h0 + s1.y * h1 + s1.z * h2,
                          s2.x * h0 + s2.y * h1 + s2.z * h2));
}

float maskAlpha(float d, float mid, float tail) {
    if (d >= 1.0) return 0.0;
    if (d <= mid) return mix(1.0, 0.5, d / max(mid, 1e-4));
    if (tail < 0.0) return mix(0.5, 0.0, (d - mid) / max(1.0 - mid, 1e-4));
    if (d <= 0.85) return mix(0.5, tail, (d - mid) / max(0.85 - mid, 1e-4));
    return mix(tail, 0.0, (d - 0.85) / 0.15);
}

float ellD(vec2 p, vec2 c, vec2 r) {
    if (r.x <= 0.0 || r.y <= 0.0) return 1e6;
    return length((p - c) / r);
}

float bell(float t, float p, float sigma, float skew) {
    float side = t < 0.0 ? 1.0 - skew : 1.0 + skew;
    float s = max(0.05, sigma * side);
    float v = exp(-pow(abs(t) / s, p));
    float tail = exp(-pow(1.0 / s, p));
    return max(0.0, (v - tail) / (1.0 - tail));
}

// gaussian-blurred stroke coverage, d = distance across the stroke, hw = half width
float cdf(float z) { return 0.5 + 0.5 * tanh(0.8 * z); }
float strokeCov(float d, float hw, float sig) {
    return clamp(cdf((hw - d) / sig) + cdf((hw + d) / sig) - 1.0, 0.0, 1.0);
}

void main() {
    vec2 pos = qt_TexCoord0 * size;
    float W = size.x, H = size.y;
    vec2 rel = pos - size * 0.5;
    float outerSDF = rrSDF(rel, size * 0.5, cornerRadius);
    float outerCov = 1.0 - smoothstep(-0.5, 0.5, outerSDF);
    if (outerCov <= 0.0) { fragColor = vec4(0.0); return; }

    float L = clamp(level, 0.0, 1.0);
    float eff = L;
    // ---- frame values (voiceGlowEngine.step) ----
    float fGlow = 0.15 + 0.85 * eff;
    float fh = 0.5 + 1.35 * eff;
    float fw = 0.85 + 1.1 * eff;
    float lift = BEND * eff;
    float bendA = min(1.0, lift / BEND);
    float presenceS = presence * presence * (3.0 - 2.0 * presence);
    float base = presenceS * fGlow;

    float hue = -24.0 + 48.0 * (1.0 - cos(2.0 * PI * time / 12.0)) * 0.5;
    mat3 cm = colorMatrix(hue);
    float span = 36.0 * 7.0 * LOBE_SPACING;
    float bandB[3];
    bandB[0] = eff;
    bandB[1] = eff * (0.72 + 0.28 * sin(time * 9.1));
    bandB[2] = eff * (0.6 + 0.4 * sin(time * 13.7 + 2.0));

    float lobeCx[7]; float lobeL[7]; vec3 lobeC[7];
    for (int i = 0; i < 7; i++) {
        float x = lobe(i).x * LOBE_SPACING;
        float tt = x / (span * 0.5 + 4.0);
        float env = max(0.0, 1.0 - tt * tt);
        int band = int(lobe(i).w);
        lobeCx[i] = W * 0.5 + x * fw;
        lobeL[i] = (0.6 + 0.7 * bandB[band]) * env;
        lobeC[i] = clamp(cm * (pal(i) / 255.0), 0.0, 1.0);
    }
    float beamX = W * 0.5;

    float fade = clamp(floor(70.0 * 0.88 + 0.5), 40.0, 95.0) / 100.0;
    float bloomFade = min(95.0, fade * 100.0 + 2.0) / 100.0;

    vec4 outc = vec4(0.0);

    // ================= inner light (kind 1) =================
    {
        float sw = GLOW_W * 0.9 * 0.95, sh = GLOW_H * 0.9 * 0.95;
        float cf = 28.0 * SCALE;
        float d = ellD(pos, vec2(beamX, H), vec2(170.0 * RANGE_W * fw, 64.0 * RANGE_H * fh + lift));
        float m = maskAlpha(d, 0.45, 0.3);
        float v = max(max(0.0, 1.0 - pos.y / cf), max(0.0, 1.0 - (H - pos.y) / cf));
        float h = max(max(0.0, 1.0 - pos.x / cf), max(0.0, 1.0 - (W - pos.x) / cf));
        float geom = outerCov * (v + h * (1.0 - v));
        vec4 col = vec4(0.0);
        for (int i = 6; i >= 0; i--) {
            vec2 r = vec2(floor(lobe(i).y * sw + 0.5) * fw, floor(lobe(i).z * sh + 0.5) * fh * lobeL[i]);
            float a = 0.46 * max(0.0, 1.0 - ellD(pos, vec2(lobeCx[i], H), r) / fade);
            if (a > 0.0) col = over(vec4(lobeC[i] * a, a), col);
        }
        // inset shadow, white 0.1
        float e = -outerSDF; float ib = 9.0 * SCALE;
        float s = 0.1 * (1.0 - smoothstep(1.0 - ib, 1.0 + ib, e));
        col = over(vec4(clamp(cm * vec3(1.0), 0.0, 1.0) * s, s), col);
        float k = geom * m * min(1.0, base * 0.47 * 0.85);
        outc = over(col * k, outc);
    }
    // ================= stroke ring + highlight (kind 0) =================
    {
        float sw = GLOW_W * 1.25, sh = GLOW_H * 1.25;
        float d = ellD(pos, vec2(beamX, H), vec2(170.0 * RANGE_W * fw, 64.0 * RANGE_H * fh + lift));
        float m = maskAlpha(d, 0.45, -1.0);
        float innerSDF = rrSDF(rel, size * 0.5 - 1.0, max(cornerRadius - 1.0, 0.0));
        float geom = max(outerCov - (1.0 - smoothstep(-0.5, 0.5, innerSDF)), 0.0);
        vec4 col = vec4(0.0);
        for (int i = 6; i >= 0; i--) {
            vec2 r = vec2(floor(lobe(i).y * sw + 0.5) * fw, floor(lobe(i).z * sh + 0.5) * fh * lobeL[i]);
            float a = 1.0 * max(0.0, 1.0 - ellD(pos, vec2(lobeCx[i], H), r) / fade);
            if (a > 0.0) col = over(vec4(lobeC[i] * a, a), col);
        }
        // highlight (dark: white through the filter chain), first on top => composite last... drawn above lobes
        vec2 hr = vec2(30.0 * CORE * fw, 30.0 * CORE * fh);
        float hd = ellD(pos, vec2(beamX, H + 2.0), hr);
        float a0 = 0.45, p1 = 0.30, a1 = 0.14, p2 = 0.65;
        float ha = hd <= p1 ? mix(a0, a1, hd / max(p1, 1e-4)) : (hd < p2 ? mix(a1, 0.0, (hd - p1) / max(p2 - p1, 1e-4)) : 0.0);
        if (ha > 0.0) col = over(vec4(clamp(cm * vec3(1.0), 0.0, 1.0) * ha, ha), col);
        float k = geom * m * min(1.0, base * 1.16 * 1.2);
        outc = over(col * k, outc);
    }
    // ================= bloom (kind 2, blur approximated by inflated lobes) =================
    {
        float sig = max(0.5, 10.0 * GLOW_SIZE);
        float sw = GLOW_W * 1.15 * 1.05, sh = GLOW_H * 1.5 * 1.05 * 2.25;
        float d = ellD(pos, vec2(beamX, H), vec2(200.0 * RANGE_W * fw, 130.0 * RANGE_H * fh + lift));
        float m = maskAlpha(d, 0.35, -1.0);
        vec4 col = vec4(0.0);
        for (int i = 6; i >= 0; i--) {
            vec2 r = vec2(floor(lobe(i).y * sw + 0.5) * fw, floor(lobe(i).z * sh + 0.5) * fh * lobeL[i]);
            vec2 rb = r + sig * 1.2;
            float amp = (r.x * r.y) / (rb.x * rb.y) * 1.0 + 0.0;
            amp = mix(amp, 1.0, 0.5);
            float a = 0.9 * amp * max(0.0, 1.0 - ellD(pos, vec2(lobeCx[i], H), rb) / bloomFade);
            if (a > 0.0) col = over(vec4(lobeC[i] * a, a), col);
        }
        float k = m * min(1.0, base * 0.89);
        outc = over(col * k, outc);
    }
    // ================= band =================
    {
        float centre = W * 0.5;
        float half_ = 170.0 * RANGE_W * fw;
        float apexCap = H * 0.82 * min(1.0, SCALE);
        float apex = min(apexCap, (64.0 * RANGE_H * fh + lift) * 0.35);
        float baseY = H - BAND_OFF;
        float t = clamp((pos.x - centre) / max(1.0, half_), -1.0, 1.0);
        float inside = step(abs(pos.x - centre), half_);
        float yc = baseY - apex * bell(t, 1.95, 0.38, 0.12);
        float t2 = clamp((pos.x + 1.0 - centre) / max(1.0, half_), -1.0, 1.0);
        float slope = (baseY - apex * bell(t2, 1.95, 0.38, 0.12)) - yc;
        float norm = inversesqrt(1.0 + slope * slope);
        float alpha = min(1.0, 0.6 * 1.55 * bendA);
        float u = (pos.x - (centre - half_)) / (2.0 * half_);
        float fx = clamp(min(u / 0.18, (1.0 - u) / 0.18), 0.0, 1.0);
        float bw = BAND_W * (1.0 + 0.35 * L);
        float split = 0.89 * (0.35 + 0.65 * L);
        float dyo = (4.0 + 12.0 * split) * SCALE, dxo = 4.0 * split * SCALE;
        float bAl = 0.42 * alpha;
        float thick = 14.0 * bw;
        float blur = 3.5 * BAND_W / 2.0;
        vec3 cCore = clamp(cm * vec3(1.0), 0.0, 1.0);
        vec3 cAbove = clamp(cm * (vec3(255., 70., 80.) / 255.0), 0.0, 1.0);
        vec3 cMid = clamp(cm * (vec3(90., 255., 150.) / 255.0), 0.0, 1.0);
        vec3 cBelow = clamp(cm * (vec3(80., 140., 255.) / 255.0), 0.0, 1.0);
        vec4 col = vec4(0.0);
        // halo
        {
            float dd = (pos.y - yc) * norm;
            float cov = strokeCov(abs(dd), thick * 2.2 * 0.5, blur * 3.0);
            float a = bAl * 0.3 * cov * fx * inside;
            col = over(vec4(cCore * a, a), col);
        }
        float RW[4]; RW[0] = 1.0; RW[1] = 0.72; RW[2] = 0.46; RW[3] = 0.22;
        float RA[4]; RA[0] = 0.16; RA[1] = 0.2; RA[2] = 0.26; RA[3] = 0.34;
        vec3 rc[4]; rc[0] = cAbove; rc[1] = cMid; rc[2] = cBelow; rc[3] = cCore;
        float ra[4]; ra[0] = 1.0; ra[1] = 0.55; ra[2] = 1.0; ra[3] = 0.9;
        vec2 ro[4]; ro[0] = vec2(dxo, -dyo); ro[1] = vec2(dxo * 0.35, -dyo * 0.35); ro[2] = vec2(-dxo, dyo); ro[3] = vec2(0.0);
        for (int r = 0; r < 4; r++) {
            float dd = (pos.y - (yc + ro[r].y)) * norm;
            for (int k = 0; k < 4; k++) {
                float cov = strokeCov(abs(dd), max(0.6, thick * RW[k]) * 0.5, blur);
                float a = bAl * ra[r] * RA[k] * cov * fx * inside;
                col = over(vec4(rc[r] * a, a), col);
            }
        }
        outc = over(col * presenceS, outc);
    }
    fragColor = outc * outerCov * qt_Opacity;
}
