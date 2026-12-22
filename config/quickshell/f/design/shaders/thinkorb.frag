// Ported from Libraries.dev thinking-orbs (MIT, Jakub Antalik)
// Modes: 0 = wave (listening), 1 = globe (searching), 2 = ring (breathing). Dots evaluated per pixel,
// nearest dot picks the ink, coverage of all dots accumulates. Dark substrate, grayscale ink (optional tint).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    float time;      // seconds * preset speed
    float mode;
    float pxScale;   // display px per design px
    float rings;     // wave: rings | globe: latRings | ring: lanes
    float lonDens;   // wave/globe: lonDensity | ring: segs
    float rBase;
    float rDepth;
    float scanMul;
    float dimBase;
    float wobMul;
    vec3 tint;       // 1,1,1 = grayscale ink
};

const float PI = 3.14159265359;
const float SIZE = 64.0;

// accumulators
float gCover = 0.0;       // 1 - prod(1 - cov*a)
float gTopZ = -1e9;
float gInk = 0.0;
float gAA;

void addDot(vec2 pc, vec3 pp, float r, float white, float a) {
    r = max(max(0.3, r), 0.6 / pxScale);   // keep dots >= ~1 real px at small sizes
    float d = length(pc - pp.xy);
    float cov = 1.0 - smoothstep(r - gAA, r + gAA, d);
    if (cov <= 0.0) return;
    float al = cov * clamp(a, 0.0, 1.0);
    if (al < 0.02 * cov) return;
    gCover = 1.0 - (1.0 - gCover) * (1.0 - al);
    if (pp.z > gTopZ) { gTopZ = pp.z; gInk = clamp(white, 0.0, 1.0); }
}

vec3 proj(vec3 q, float yaw, float tilt, vec2 c, float sc) {
    float st = sin(tilt), ct = cos(tilt), sy = sin(yaw), cy = cos(yaw);
    float x1 = q.x * cy + q.z * sy;
    float z1 = -q.x * sy + q.z * cy;
    float y1 = q.y * ct - z1 * st;
    float z2 = q.y * st + z1 * ct;
    return vec3(c.x + x1 * sc, c.y - y1 * sc, z2);
}
float angleDelta(float a, float b) { return atan(sin(a - b), cos(a - b)); }

void main() {
    vec2 pc = qt_TexCoord0 * SIZE;
    gAA = 0.5 / pxScale;
    float t = time;
    float rs = pow(SIZE / 300.0, 0.6);
    vec2 c = vec2(SIZE * 0.5);
    int m = int(mode + 0.5);
    int nA = int(rings + 0.5);
    int nB = int(lonDens + 0.5);

    if (m == 1) {
        // ---- globe: searching ----
        float spin = 0.5;
        float radius = (SIZE * 0.5) * 0.82;
        float tilt = 0.4 + 0.06 * sin(t * 0.35);
        float scan = t * (spin + (1.7 - spin) * scanMul);
        for (int li = 0; li <= 18; li++) {
            if (li > nA) break;
            float lat = -PI * 0.5 + float(li) / float(nA) * PI;
            float cl = cos(lat), sl = sin(lat);
            int cnt = int(max(1.0, floor(abs(cl) * float(nB) + 0.5)));
            for (int lj = 0; lj < 48; lj++) {
                if (lj >= cnt) break;
                float lon = float(lj) / float(cnt) * 2.0 * PI;
                vec3 pp = proj(vec3(cl * cos(lon), sl, cl * sin(lon)), t * spin, tilt, c, radius);
                float depth = (pp.z + 1.0) * 0.5;
                float d = angleDelta(lon + t * spin, scan);
                float boost = exp(-(d * d) / 0.18) * max(0.0, pp.z);
                float r = (rBase + rDepth * depth + 1.0 * boost) * rs;
                float white = 0.62 - 0.54 * depth;
                float a = dimBase + (1.0 - dimBase) * min(1.0, boost);
                addDot(pc, pp, r, white, a);
            }
        }
    } else if (m == 0) {
        // ---- wave: listening ----
        float R = (SIZE * 0.5) * 0.874;
        for (int ri = 0; ri <= 18; ri++) {
            if (ri > nA) break;
            float lat = -PI * 0.5 + float(ri) / float(nA) * PI;
            float cl = cos(lat), sl = sin(lat);
            float w = 0.62 * sin(t * 2.1 - float(ri) * 0.52) + 0.38 * sin(t * 1.27 + float(ri) * 0.83);
            float rr = R * (0.88 + 0.105 * w);
            int cnt = int(max(1.0, floor(abs(cl) * float(nB) + 0.5)));
            for (int lj = 0; lj < 48; lj++) {
                if (lj >= cnt) break;
                float lon = float(lj) / float(cnt) * 2.0 * PI;
                vec3 pp = proj(vec3(cl * cos(lon) * rr, sl * rr, cl * sin(lon) * rr), t * 0.18, 0.38, c, 1.0);
                float depth = (pp.z / R + 1.0) * 0.5;
                float crest = max(0.0, w);
                float r = (rBase + rDepth * depth) * (1.0 + 0.4 * crest) * rs;
                float white = 0.66 - 0.56 * depth - 0.1 * crest;
                addDot(pc, pp, r, white, 1.0);
            }
        }
    } else {
        // ---- ring (face-on ribbon): breathing ----
        float R = (SIZE * 0.5) * 0.78;
        float camTilt = 0.3;
        float ta = -camTilt;
        vec3 u = vec3(1.0, 0.0, 0.0);
        vec3 v = vec3(0.0, cos(ta), sin(ta));
        vec3 n = cross(u, v);
        float wobAmp = 0.23 * wobMul;
        float baseR = R / (1.0 + 0.85 * wobAmp);
        for (int w = 0; w < 14; w++) {
            if (w >= nA) break;
            float mid = float(nA - 1) * 0.5;
            float laneOff = (float(w) - mid) * 0.075;
            float edge = abs(float(w) - mid) / max(1.0, mid);
            for (int k = 0; k < 48; k++) {
                if (k >= nB) break;
                float a = float(k) / float(nB) * 2.0 * PI;
                float wob = (0.16 * sin(a * 3.0 - t * 1.7 + float(w) * 0.22) + 0.07 * sin(a * 5.0 + t * 1.1)) * wobMul;
                vec3 q = u * cos(a) + v * sin(a) + n * laneOff;
                q = normalize(q) * baseR * (1.0 + wob);
                vec3 pp = proj(q, 0.0, camTilt, c, 1.0);
                float depth = (pp.z / R + 1.0) * 0.5;
                float r = (rBase + rDepth * depth) * (1.0 - 0.25 * edge) * rs;
                float white = 0.52 - 0.44 * depth + 0.18 * edge;
                addDot(pc, pp, r, white, 0.4 + 0.6 * depth);
            }
        }
    }
    float g = 1.0 - gInk;                 // dark substrate: near dots bright
    vec3 col = tint * g;
    fragColor = vec4(col * gCover, gCover) * qt_Opacity;
}
