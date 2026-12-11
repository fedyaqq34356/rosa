#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    vec4 slot;
    vec4 pill;
    vec4 gapx;
    float t;
    float phase;
    float prate;
    float flow;
    float lit;
    float reach;
    float rush;
    float life;
    float steady;
    vec4 tone;
    vec4 tone2;
};

float hash(float n) { return fract(sin(n * 91.7) * 43758.5453); }

float box(vec2 p, vec2 c, vec2 hs, float r) {
    vec2 q = abs(p - c) - hs + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

const int NP = 6;
const int NM = 8;

void main() {
    vec2 p = qt_TexCoord0 * size;
    float W = size.x;
    float cy = pill.z;
    float ph = pill.w * 0.5;

    float dPill = box(p, vec2((pill.x + pill.y) * 0.5, cy), vec2((pill.y - pill.x) * 0.5, ph), ph);
    float sk = slot.w;
    float dSlot = sk > 0.02 ? length(p - slot.xy) - slot.z * sk : 1e5;
    float dIsle = min(dPill, dSlot);

    float leftEnd = mix(pill.x, slot.x - slot.z * sk, sk);
    float rightEnd = pill.y;
    bool L = p.x < (leftEnd + rightEnd) * 0.5;
    float edge = L ? leftEnd : rightEnd;
    float span = max(max(leftEnd, W - rightEnd), 1.0);
    float dx = abs(p.x - edge);
    float far = dx / span;

    float calm = smoothstep(0.0, 0.12, far) * (1.0 - smoothstep(0.85, 1.0, far));
    float yw = cy + calm * (1.3 * sin(p.x * 0.011 - t * 0.55) + 0.7 * sin(p.x * 0.027 + t * 0.38));
    float dy = abs(p.y - yw);

    float packets = 0.0;
    float swell = 0.0;
    for (int i = 0; i < NP; i++) {
        float fi = float(i);
        float h = hash(fi + 1.0);
        float wgt = smoothstep(h - 0.15, h + 0.15, 0.3 + 0.7 * flow);
        if (wgt < 0.001)
            continue;
        float sp = 0.06 + 0.045 * hash(fi + 3.0);
        float u = fract(phase * sp + hash(fi + 7.0));
        float e = u * u * u * (u * (u * 6.0 - 15.0) + 10.0);
        float xd = mix(1.0, 0.0, e) * span;
        float len = mix(120.0, 18.0, e) * (0.7 + 0.6 * hash(fi + 11.0));
        float bright = smoothstep(0.0, 0.2, u) * mix(0.5, 1.25, e) * wgt;
        float k = (dx - xd) / len;
        packets += exp(-k * k) * bright;
        float age = u / (sp * max(prate, 0.05));
        swell += exp(-age * 1.6) * smoothstep(0.0, 0.12, age) * wgt;
    }

    float motes = 0.0;
    for (int j = 0; j < NM; j++) {
        float fj = float(j) + 100.0;
        float h = hash(fj + 2.0);
        float wgt = smoothstep(h - 0.2, h + 0.2, 0.25 + 0.75 * flow);
        if (wgt < 0.001)
            continue;
        float sp = 0.28 + 0.26 * hash(fj + 5.0);
        float u = fract(phase * sp + hash(fj + 9.0));
        float e = pow(u, 1.35);
        float xd = (1.0 - e) * span;
        float len = mix(26.0, 8.0, e);
        float k = (dx - xd) / len;
        float off = (1.0 - e) * 2.4 * sin(u * 11.0 + fj * 1.7);
        float vy = p.y - yw - off;
        motes += exp(-k * k) * exp(-vy * vy / 0.7) * smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.9, 1.0, u)) * wgt * 0.75;
    }

    float cr = clamp(rush / 0.22, 0.0, 1.0);
    float cx = (1.0 - cr * cr) * span;
    float behind = dx - cx;
    float comet = (exp(-pow(behind / 26.0, 2.0)) * 1.6 + exp(-max(behind, 0.0) / 240.0) * step(0.0, behind) * 0.55)
                * smoothstep(0.0, 0.04, rush) * (1.0 - smoothstep(0.92, 1.0, cr));
    float impact = exp(-pow((rush - 0.235) / 0.045, 2.0));
    swell = min(swell, 1.4);

    float shown = 1.0 - smoothstep(reach - 0.08, reach, far);
    float edgeFade = smoothstep(0.0, 140.0, min(p.x, W - p.x));
    float hole = 1.0 - step(gapx.x, p.x) * step(p.x, gapx.y);
    float outside = smoothstep(-0.5, 1.0, dIsle);

    float base = mix(0.16, 0.42, 1.0 - smoothstep(lit - 0.15, lit + 0.05, far));
    float glowI = base + packets * 1.1 + comet;
    float core = exp(-dy * dy / 0.9) * glowI;
    float bloom = exp(-dy * dy / (2.0 * 4.5 * 4.5)) * glowI * 0.45
                + exp(-dy / 9.0) * (packets * 0.12 + comet * 0.3);
    core += motes;
    bloom += exp(-dy * dy / 8.0) * motes * 0.35;

    float wr = clamp((rush - 0.22) / 0.5, 0.0, 1.0);
    float front = wr * span * 1.15;
    float wv = exp(-pow((dx - front) / 80.0, 2.0)) * sin(3.14159 * wr);
    core += exp(-dy * dy / 1.4) * wv * 1.2;
    bloom += exp(-dy * dy / 60.0) * wv * 0.5;

    float m = shown * edgeFade * hole * outside;
    vec3 ribC = mix(tone2.rgb, tone.rgb, smoothstep(0.9, 0.1, far));
    vec3 hotC = mix(ribC, vec3(1.0), clamp(0.55 + 0.3 * comet, 0.0, 0.95));
    vec3 cRib = hotC * core + ribC * bloom;
    float aRib = clamp(core + bloom, 0.0, 1.0) * m;

    vec2 pc = vec2((pill.x + pill.y) * 0.5, cy);
    vec2 rel = (p - pc) / vec2(max((pill.y - pill.x) * 0.5 + 24.0, 1.0), ph + 2.0);
    float ang = atan(rel.y, rel.x);
    float sweep = pow(0.5 + 0.5 * cos(ang - t * 0.35), 14.0);
    float on = life * (1.0 - smoothstep(0.0, 0.8, rush));
    float rim = exp(-abs(dIsle) / 1.3) * (0.18 + 0.5 * sweep + 0.45 * swell) * on;
    float bloomBell = sin(3.14159 * clamp((rush - 0.18) / 0.6, 0.0, 1.0));
    float halo = exp(-max(dIsle, 0.0) / (6.0 + 6.0 * swell)) * step(0.0, dIsle)
               * (0.10 * on + 0.32 * swell * on + 0.55 * bloomBell);
    rim += exp(-abs(dIsle) / 1.6) * bloomBell * 0.9 + exp(-abs(dIsle) / 2.2) * impact * 1.6;
    halo += exp(-max(dIsle, 0.0) / 16.0) * step(0.0, dIsle) * impact * 0.8;
    vec3 isleC0 = mix(tone.rgb, vec3(1.0), clamp(0.35 + 0.3 * sweep + 0.6 * impact, 0.0, 1.0)) * rim + mix(tone.rgb, tone2.rgb, 0.3) * halo;
    rim *= steady;
    halo *= steady;
    vec3 isleC = isleC0 * steady;
    float isleA = clamp(rim + halo, 0.0, 1.0) * hole;

    vec4 ribbon = vec4(cRib * m, aRib) * life;
    vec4 isle = vec4(isleC * hole, isleA);
    fragColor = (isle + ribbon * (1.0 - isle.a)) * qt_Opacity;
}
