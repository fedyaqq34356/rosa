#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec2 look;
    vec2 pull;
    float gaze;
    float shut;
    float voice;
    float joy;
    float water;
    float drowse;
    float pen;
    float stride;
    vec2 lift;
    vec4 tint;
    vec4 tint2;
    vec4 sun;
    vec4 sunTint;
};

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float ball(vec3 p, vec3 c, float r) { return length(p - c) - r; }

float rod(vec3 p, vec3 a, vec3 b, float r) {
    vec3 v = p - a, w = b - a;
    return length(v - w * clamp(dot(v, w) / dot(w, w), 0.0, 1.0)) - r;
}

float brick(vec3 p, vec3 c, vec3 h, float r) {
    vec3 q = abs(p - c) - h + vec3(r);
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}

vec3 room(vec3 r) {
    vec3 s = normalize(sun.xyz);
    float a = dot(r, s);
    float box = smoothstep(0.80, 0.93, a);
    float veil = smoothstep(-0.2, 1.0, a) * 0.10;
    float strip = smoothstep(0.13, 0.02, abs(r.x + s.x * 1.6 - 0.18 + r.y * 0.2)) * smoothstep(0.75, 0.15, abs(r.y));
    float floor_ = smoothstep(0.25, 1.0, r.y);
    return sunTint.rgb * sun.w * (box * 2.4 + veil + strip * 0.45) + tint.rgb * floor_ * 0.28;
}
const float U = 0.118;

float claw(vec3 p, float up) {
    float y = -1.35 - up * 1.35;
    float arm = rod(p, vec3(4.4, -0.7, 0.0), vec3(6.0, -0.95 - up * 0.9, 0.2), 0.62);
    float hand = brick(p, vec3(6.45, y, 0.25), vec3(0.82, 1.28, 0.95), 0.78);
    return smin(arm, hand, 0.9);
}

float quill(vec3 q) {
    vec3 a = vec3(5.3, 3.9, 1.4), b = vec3(7.5, -5.8, -0.5);
    vec3 v = q - a, w = b - a;
    float h = clamp(dot(v, w) / dot(w, w), 0.0, 1.0);
    return length(v - w * h) - mix(0.07, 0.46, smoothstep(0.0, 0.22, h)) * mix(1.0, 0.72, h);
}

vec3 seat(vec3 p) {
    vec3 q = p / U;
    q.y -= 0.12 * sin(t * 1.3) * (1.0 - drowse) - 0.5 * drowse;
    return q;
}

float shell(vec3 p) {
    vec3 q = seat(p);
    float nib = pen > 0.01 ? quill(q + vec3(0.0, (1.0 - pen) * 1.5, 0.0)) + (1.0 - pen) * 0.5 : 9.0;
    q.xy -= pull * 1.2 * (0.5 - q.y * 0.1);
    vec3 m = vec3(abs(q.x), q.yz);
    float flow = 0.055 * sin(q.x * 0.75 + t * 0.8) * sin(q.y * 0.9 - t * 0.6 + 0.7) + 0.06 * voice * sin(q.x * 1.6 - t * 5.0);
    float dome = brick(m, vec3(0.0, -0.95, 0.0), vec3(5.1, 2.6, 2.7), 1.45) + flow;
    float s = sign(q.x + 0.0001);
    float hands = claw(m, s > 0.0 ? lift.y : lift.x);
    float a = sin(stride * 6.2832) * s, b = -a;
    float legs = rod(m, vec3(1.45, 1.0, 0.3), vec3(1.45, 2.85 - max(a, 0.0) * 0.8, 0.5), 0.56);
    legs = min(legs, rod(m, vec3(3.75, 1.0, 0.1), vec3(3.75, 2.85 - max(b, 0.0) * 0.8, 0.3), 0.56));
    float d = smin(dome, legs, 0.5);
    d = smin(d, hands, 0.8);
    return min(d, nib) * U * 0.80;
}

vec3 slope(vec3 p) {
    vec2 e = vec2(0.005, -0.005);
    return normalize(e.xyy * shell(p + e.xyy) + e.yyx * shell(p + e.yyx) + e.yxy * shell(p + e.yxy) + e.xxx * shell(p + e.xxx));
}

void main() {
    vec2 uv = (qt_TexCoord0 - 0.5) * 2.0 * size / min(size.x, size.y);
    float px = 2.0 / min(size.x, size.y);
    vec3 p = vec3(uv, 1.2);
    float near = 10.0, d = 0.0;
    for (int i = 0; i < 56; i++) {
        d = shell(p);
        near = min(near, d);
        if (d < 0.0008 || p.z < -1.0) break;
        p.z -= d;
    }
    float a = smoothstep(px * 1.2, 0.0, near);
    if (a <= 0.0) { fragColor = vec4(0.0); return; }
    if (p.z < -0.9) p.z = 0.0;
    vec3 n = slope(p);
    n.z = max(n.z, 0.02);
    n = normalize(n);
    float fres = min(0.04 + 0.96 * pow(1.0 - n.z, 4.0), 0.5);
    vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
    vec3 s = normalize(sun.xyz);

    float thick = 0.0;
    for (int i = 1; i < 6; i++) thick += clamp(-shell(p - vec3(0.0, 0.0, 0.09 * float(i))) * 5.0, 0.0, 1.0);
    thick *= 0.2;
    vec3 pure = -log(1.0 - min(tint.rgb, vec3(0.955))) / 1.45;
    vec3 warm = -log(1.0 - min(tint2.rgb, vec3(0.955))) / 1.45;
    vec3 deep = pure * vec3(0.24, 0.12, 0.15);
    vec3 base = mix(pure * 0.62, deep, smoothstep(0.05, 0.85, thick));
    float wrap = clamp(dot(n, s) * 0.55 + 0.45, 0.0, 1.0);
    float through = pow(max(dot(n, normalize(vec3(-s.x, 0.80, 0.30))), 0.0), 2.4);
    vec3 col = base * (0.42 + 0.62 * wrap * sun.w) + mix(pure, warm, 0.35) * through * (0.55 + 0.5 * voice);
    vec3 bend = refract(vec3(0.0, 0.0, -1.0), n, 0.74);
    vec2 in_ = uv + bend.xy * 0.5;
    float silk = sin(in_.x * 7.0 + sin(in_.y * 9.0 + t * 0.3) * 1.2 + t * 0.2) + sin(in_.y * 11.0 - in_.x * 4.0 - t * 0.25) * 0.6;
    col += mix(pure, warm, 0.4) * exp(-silk * silk * 5.0) * thick * (0.22 + 0.25 * voice);
    float core = exp(-dot(in_ - vec2(0.0, 0.10), in_ - vec2(0.0, 0.10)) * 6.0);
    col += pure * core * (0.14 + 0.60 * voice) * (0.75 + 0.25 * sin(t * 1.1)) * (1.0 - 0.8 * drowse);
    col += pure * pow(1.0 - n.z, 2.2) * 0.42;
    col *= 1.0 - 0.35 * drowse;

    vec2 f = p.xy / U;
    f.y -= 0.12 * sin(t * 1.3) * (1.0 - drowse) - 0.5 * drowse;
    f -= pull * 0.6;
    if (water > 0.002) {
        float level = 2.4 - water * 5.6 + 0.10 * sin(f.x * 1.3 + t * 1.6);
        float dip = smoothstep(0.0, 0.2, f.y - level);
        vec3 sea = vec3(0.02, 0.24, 0.80) * (0.45 + 0.55 * wrap) + vec3(0.10, 0.50, 0.95) * (through * 0.55 + exp(-silk * silk * 9.0) * 0.16);
        col = mix(col, sea, dip * 0.96);
        col += vec3(0.35, 0.65, 1.0) * exp(-pow((f.y - level) * 5.0, 2.0)) * 0.5;
    }
    vec2 e = vec2(abs(f.x - look.x * 0.75) - 2.45, f.y + 1.45 - look.y * 0.50);
    float tall = mix(1.0, 0.10, max(shut, drowse * 0.96));
    vec2 k = abs(e) - vec2(0.12, max(tall - 0.42, 0.0));
    float slot = length(max(k, 0.0)) - min(0.42, tall + 0.05);
    vec2 u = e - vec2(0.0, 0.42);
    float smile = max(abs(length(u) - 0.78) - 0.19, u.y + 0.22);
    float hole = mix(slot, smile, joy);
    float eye = smoothstep(px / U, -px / U, hole) * step(0.0, p.z);
    vec3 pit = vec3(0.006) + room(normalize(r + vec3(0.0, 0.25, 0.0))) * 0.05 + pure * 0.30 * smoothstep(-0.16, 0.0, hole) * smoothstep(-0.2, 0.9, e.y);
    col *= 1.0 - 0.30 * exp(-max(hole, 0.0) * 5.0) * step(0.0, p.z);
    col = mix(col, pit, eye);

    if (pen > 0.01) {
        vec3 q = seat(p);
        float on = smoothstep(0.30, 0.10, quill(q + vec3(0.0, (1.0 - pen) * 1.5, 0.0)));
        float at_ = smoothstep(-1.0, 4.3, q.y);
        vec3 ink = mix(vec3(0.03), warm * 0.9, pow(at_, 2.5)) + warm * 2.2 * smoothstep(3.3, 4.3, q.y) * (0.7 + 0.6 * voice);
        col = mix(col, ink, on * pen);
        eye *= 1.0 - on;
    }
    col += room(r) * (0.10 + 0.86 * fres) * (1.0 - 0.5 * eye);
    col += sunTint.rgb * pow(max(dot(r, s), 0.0), 120.0) * 0.9 * sun.w * (1.0 - eye);
    col = 1.0 - exp(-col * 1.45);
    col += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
    fragColor = vec4(max(col, vec3(0.0)) * a, a) * qt_Opacity;
}
