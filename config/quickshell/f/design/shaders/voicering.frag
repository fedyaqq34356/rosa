// Ported from Libraries.dev voice-ring (MIT, Jakub Antalik)
// "ring" type (aura): tilted rings bundled into a luminous ribbon, conic spectrum, skin deformed by the voice.
// Painter simplified to analytic distance fields (halo + bloom + core + chromatic fringes + specular spot).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    float time;     // ambient clock t
    float drive;    // voice clock T (integrated 1 + driveGain*level)
    float level;    // L
    float soft;     // soft envelope
    float proc;     // processing blend 0..1
    float spin;     // processing spin angle
    float size;     // design size (200)
    vec3 tintA;
    vec3 tintB;
    float tintMix;  // 0 = original palette, 1 = recoloured toward tintA/tintB
};

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const int RINGS = 6;
const int NS = 20;       // samples per ring for mean / first harmonic

float hashD(float a, float b) { return fract(sin(a * 12.9898 + b * 78.233) * 43758.5453); }

// spectrum, read clockwise from the top: pos, rgb
vec3 spectrum(float t) {
    if (t <= 0.12) return mix(vec3(255., 150., 90.), vec3(255., 110., 120.), (t - 0.0) / (0.12 - 0.0)) / 255.0;
    if (t <= 0.24) return mix(vec3(255., 110., 120.), vec3(255., 80., 170.), (t - 0.12) / (0.24 - 0.12)) / 255.0;
    if (t <= 0.4) return mix(vec3(255., 80., 170.), vec3(190., 80., 255.), (t - 0.24) / (0.4 - 0.24)) / 255.0;
    if (t <= 0.58) return mix(vec3(190., 80., 255.), vec3(90., 92., 255.), (t - 0.4) / (0.58 - 0.4)) / 255.0;
    if (t <= 0.74) return mix(vec3(90., 92., 255.), vec3(60., 132., 255.), (t - 0.58) / (0.74 - 0.58)) / 255.0;
    if (t <= 0.84) return mix(vec3(60., 132., 255.), vec3(170., 90., 255.), (t - 0.74) / (0.84 - 0.74)) / 255.0;
    if (t <= 0.93) return mix(vec3(170., 90., 255.), vec3(240., 104., 165.), (t - 0.84) / (0.93 - 0.84)) / 255.0;
    if (t <= 1.0) return mix(vec3(240., 104., 165.), vec3(255., 150., 90.), (t - 0.93) / (1.0 - 0.93)) / 255.0;
    return vec3(255., 150., 90.) / 255.0;
}

float aLobe, aFine, kInv;
float p1, p2, p3, p4;
float field(vec3 d) {
    d *= kInv;
    return aLobe * (0.55 * sin(2.1 * d.x + 1.3 * d.y + p1) + 0.45 * sin(1.7 * d.z - 1.9 * d.y + p2))
         + aFine * sin(4.3 * d.x - 3.1 * d.z + p3) * sin(3.7 * d.y + 2.9 * d.x + p4);
}

// per ring: u=(ux,uz), v=(vx,vy,vz), sl, radius factor
vec2 R_u[RINGS]; vec3 R_v[RINGS]; float R_sl[RINGS]; float R_rk[RINGS];
float meanF, c1, s1;

void ringEval(vec2 p, out float core, out float bloom, out float halo, float lw, float sigB, float sigH) {
    core = 0.0; bloom = 0.0; halo = 0.0;
    for (int k = 0; k < RINGS; k++) {
        float ux = R_u[k].x, uz = R_u[k].y;
        float vx = R_v[k].x, vy = R_v[k].y, vz = R_v[k].z;
        float rk = R_rk[k];
        float det = ux * vy;
        vec2 q = p / rk;
        float c = (vy * q.x - vx * q.y) / det;
        float s = (ux * q.y) / det;
        float rho = max(length(vec2(c, s)), 1e-4);
        float th = atan(s, c);
        float cc = cos(th), ss = sin(th);
        vec3 d = vec3(ux * cc + vx * ss, vy * ss, uz * cc + vz * ss);
        float l = max(length(d.xy), 1e-4);
        float delta = field(d) - meanF - c1 * (d.x / l) - s1 * (d.y / l);
        float F = rho - (1.0 + delta);
        vec2 g = vec2(vy * c, -vx * c + ux * s) / det;
        float gl = max(length(g) / (rho * rk), 1e-3);
        float dist = F / gl;
        float al = 0.62 + 0.38 * clamp((d.z / R_sl[k] + 1.0) * 0.5, 0.0, 1.0);
        core += al * (1.0 - smoothstep(lw * 0.5 - 0.6, lw * 0.5 + 0.6, abs(dist)));
        bloom += al * exp(-dist * dist / (2.0 * sigB * sigB));
        halo += al * exp(-dist * dist / (2.0 * sigH * sigH));
    }
}

// recolour keeping luminance: palette position t picks between tintA and tintB
vec3 recol(vec3 c, float t) {
    float lc = dot(c, vec3(0.299, 0.587, 0.114));
    vec3 tg = mix(tintA, tintB, 0.5 - 0.5 * cos(t * TAU));
    float lt = max(dot(tg, vec3(0.299, 0.587, 0.114)), 0.04);
    return mix(c, clamp(tg * (lc / lt), 0.0, 1.4), tintMix);
}

void main() {
    float half_ = size * 0.5;
    vec2 pc = qt_TexCoord0 * size;           // canvas coords, y down
    vec2 p = vec2(pc.x - half_, half_ - pc.y);

    float L = level, S = soft, P = proc, t = time, T = drive;
    float lo = S * (0.8 + 0.2 * sin(t * 3.1)), mid = S * (0.7 + 0.3 * sin(t * 4.7 + 1.0));
    float hi = L * (0.5 + 0.5 * sin(t * 6.3 + 2.0));
    float lo2 = L * (0.8 + 0.2 * sin(t * 3.1));
    float voice = 0.5 * L + 0.5 * S;
    float R = half_ * 0.56 * (1.0 + 0.17 * S) * (1.0 - 0.06 * P);
    float deform = 1.45;
    aLobe = 0.02 + (0.14 * lo + 0.06 * L) * deform;
    aFine = 0.01 + (0.07 * mid + 0.03 * hi) * deform;
    kInv = 1.0 / 1.75;
    p1 = 0.9 * T; p2 = -0.7 * T + 1.3; p3 = 2.1 * T; p4 = -1.6 * T;
    float lw = max(0.6, 1.85 * pow(size / 300.0, 0.5));

    // ---- ring bases ----
    float sum = 0.0;
    for (int k = 0; k < RINGS; k++) {
        float fk = float(k);
        float sgn = (k - (k / 2) * 2 == 1) ? 1.0 : -1.0;
        float spn = 0.16 * (0.5 + hashD(fk, 2.1)) * sgn;
        float lean = max(0.02, 0.91 * (0.2 + 0.8 * hashD(fk, 3.1)) + 0.03 * sin(t * 0.27 + fk * 1.3) + 0.08 * sin(T * 0.35 + fk * 1.7));
        float dir = hashD(fk, 7.7) * TAU + t * 0.05 * sgn + T * spn;
        float nx = sin(lean) * cos(dir), ny = sin(lean) * sin(dir), nz = cos(lean);
        float ul = length(vec2(nx, nz));
        float ux = nz / ul, uz = -nx / ul;
        float vx = ny * uz, vy = nz * ux - nx * uz, vz = -ny * ux;
        R_u[k] = vec2(ux, uz);
        R_v[k] = vec3(vx, vy, vz);
        R_sl[k] = sin(lean);
        R_rk[k] = R * (1.0 + 0.02 * (fk - float(RINGS - 1) * 0.5));
    }
    // mean + first harmonic over a coarse sampling of every ring
    float cnt = 0.0; float c1a = 0.0, s1a = 0.0;
    for (int k = 0; k < RINGS; k++) {
        for (int i = 0; i < NS; i++) {
            float th = float(i) / float(NS) * TAU;
            float cc = cos(th), ss = sin(th);
            vec3 d = vec3(R_u[k].x * cc + R_v[k].x * ss, R_v[k].y * ss, R_u[k].y * cc + R_v[k].z * ss);
            float f = field(d);
            sum += f; cnt += 1.0;
        }
    }
    meanF = sum / cnt;
    for (int k = 0; k < RINGS; k++) {
        for (int i = 0; i < NS; i++) {
            float th = float(i) / float(NS) * TAU;
            float cc = cos(th), ss = sin(th);
            vec3 d = vec3(R_u[k].x * cc + R_v[k].x * ss, R_v[k].y * ss, R_u[k].y * cc + R_v[k].z * ss);
            float l = max(length(d.xy), 1e-4);
            float f = field(d) - meanF;
            c1a += f * d.x / l; s1a += f * d.y / l;
        }
    }
    c1 = 2.0 * c1a / cnt; s1 = 2.0 * s1a / cnt;

    float I = (0.62 + 0.55 * voice + 0.5 * P) * 0.78;
    float haloK = 0.5 * (1.0 + 0.6 * P) * I / float(RINGS);
    float bloomK = I * 0.55;
    float sigB = lw * 2.2 * 1.4;
    float sigH = lw * 9.0;

    float core, bloom, halo;
    ringEval(p, core, bloom, halo, lw, sigB, sigH);

    // spectrum color at this pixel
    float angle = -PI / 2.0 - 0.35 + (0.5 * sin(t * 0.07) + 0.4 * sin(T * 0.2)) + spin;
    float ca = atan(-p.y, p.x);   // canvas angle, clockwise from east
    float tt = fract((ca - angle) / TAU + 2.0);
    vec3 spec = recol(spectrum(tt), tt);

    float fr = 0.016 + 0.012 * voice;
    float c2, b2, h2, c3, b3, h3;
    ringEval(p / (1.0 + fr * 2.0), c2, b2, h2, lw, sigB, sigH);
    ringEval(p / (1.0 - fr * 2.0), c3, b3, h3, lw, sigB, sigH);

    vec3 col = spec * (haloK * halo * 0.9 + bloomK * bloom * 0.55);
    col += mix(spec, vec3(1.0), 0.5) * core * I * 0.85;
    col += recol(vec3(120., 232., 214.) / 255.0, 0.25) * c2 * 0.16 * I;
    col += recol(vec3(64., 72., 255.) / 255.0, 0.75) * c3 * 0.22 * I;
    // specular hot spot
    float specAt = 2.3 + 0.25 * sin(t * 0.21) + 2.0 * spin;
    vec2 sp = vec2(cos(specAt), -sin(specAt)) * R;   // canvas angle, y down -> up-positive
    float sr = R * (0.5 + 0.25 * P);
    float sa = (0.5 + 0.35 * voice + 0.4 * P) * 1.4;
    vec2 hv = p - sp;
    float hot = exp(-dot(hv, hv) / (2.0 * sr * sr * 0.18));
    col += vec3(1.0) * sa * hot * clamp(core * 0.8 + bloom * 0.25, 0.0, 1.0) * 0.45;

    col *= 1.0 - smoothstep(0.55 * half_, half_, length(p));   // no square edge when the canvas is tight
    col = 1.0 - exp(-col * 1.6);           // additive light, soft shoulder
    float a = max(max(col.r, col.g), col.b);
    fragColor = vec4(col, a) * qt_Opacity;
}
