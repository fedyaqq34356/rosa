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
float cone(vec3 p, vec3 a, vec3 b, float r1, float r2) {
    vec3 ba = b - a;
    float l2 = dot(ba, ba), rr = r1 - r2, a2 = l2 - rr * rr, il2 = 1.0 / l2;
    vec3 pa = p - a;
    float y = dot(pa, ba), z = y - l2;
    vec3 xv = pa * l2 - ba * y;
    float x2 = dot(xv, xv), y2 = y * y * l2, z2 = z * z * l2;
    float k = sign(rr) * rr * rr * x2;
    if (sign(z) * a2 * z2 > k) return sqrt(x2 + z2) * il2 - r2;
    if (sign(y) * a2 * y2 < k) return sqrt(x2 + y2) * il2 - r1;
    return (sqrt(x2 * a2 * il2) + y * rr) * il2 - r1;
}

float body(vec3 p) {
    vec3 q = p;
    float sp = length(pull);
    if (sp > 0.001) {
        vec2 d = pull / sp;
        float along = dot(q.xy, d);
        q.xy += d * along * (1.0 / (1.0 + sp * 0.45) - 1.0);
        q.xy += (q.xy - d * dot(q.xy, d)) * sp * 0.22;
    }
    float soft = 0.010 + 0.016 * voice;
    float w = sin(q.x * 3.4 + t * 0.9) * sin(q.y * 3.0 - t * 0.7 + 0.8) * sin(q.z * 3.2 + t * 0.6 + 0.9) * soft;
    w += voice * 0.007 * sin(length(q.xy) * 15.0 - t * 6.0) * (1.0 - pen * 0.6);
    float sag = 0.05 + 0.10 * drowse + 0.12 * water;
    float orb = length(q * vec3(1.0 - sag * 0.5, 1.0 + sag, 1.0) - vec3(0.0, sag * 0.6, 0.0)) - 0.66;
    if (pen > 0.001) {
        vec3 tip = vec3(-0.50, 0.72, 0.0), top = vec3(0.24, -0.34, 0.0);
        float drop = smin(length(q - top) - 0.43, cone(q, tip, mix(tip, top, 0.80), 0.014, 0.23), 0.42);
        orb = mix(orb, drop * 0.86, pen);
    }
    return orb + w;
}

vec3 slope(vec3 p) {
    vec2 e = vec2(0.004, -0.004);
    return normalize(e.xyy * body(p + e.xyy) + e.yyx * body(p + e.yyx) + e.yxy * body(p + e.yxy) + e.xxx * body(p + e.xxx));
}

vec3 within(vec3 p, vec3 n) {
    vec3 d = refract(vec3(0.0, 0.0, -1.0), n, 0.74);
    vec3 centre = mix(vec3(0.0), vec3(0.22, -0.32, 0.0), pen);
    float room_ = mix(1.0, 0.62, pen);
    vec3 g = normalize(vec3(look * 0.72, 0.86));
    vec3 up = normalize(vec3(0.0, 1.0, 0.0) - g * g.y);
    vec3 side = cross(up, g);
    float open = max(1.0 - shut, 0.04);
    float hole = 0.105 + 0.05 * voice - 0.02 * joy;
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 26; i++) {
        vec3 q = (p + d * (0.02 + float(i) * 0.046) - centre) / room_;
        float deep = 1.0 - smoothstep(0.42, 0.66, length(q));
        vec3 w = q * 2.6 + vec3(0.0, t * 0.10, 0.0);
        w += 0.62 * sin(w.yzx * 1.7 + vec3(t * 0.23, 1.3, 2.1 - t * 0.17));
        w += 0.34 * sin(w.zxy * 3.1 + vec3(2.0, t * 0.31, 0.4));
        float band = abs(sin(w.x + w.y * 0.6) + sin(w.z * 1.2 - w.y) * 0.7);
        float silk = exp(-band * band * 14.0) * deep;
        vec3 hue = mix(tint.rgb, tint2.rgb, 0.5 + 0.5 * sin(w.y + 1.0));
        sum += hue * silk * (0.030 + 0.10 * voice) * (1.0 - 0.72 * gaze) * (1.0 - 0.75 * drowse);

        float z = dot(q, g) - 0.30;
        vec2 e = vec2(dot(q, side), dot(q, up) / open);
        float l = length(e);
        float a = atan(e.y, e.x);
        float hair = 0.74 + 0.26 * sin(a * 5.0 + 1.4 * sin(a * 2.0 - t * 0.21) + l * 13.0 - t * 0.35) * sin(a * 3.0 - l * 8.0 + t * 0.27);
        float plate = exp(-z * z * 160.0);
        float iris = smoothstep(hole - 0.02, hole + 0.035, l) * pow(smoothstep(0.36, 0.10, l), 1.6);
        float rim = exp(-pow((l - hole - 0.018) * 34.0, 2.0));
        float veil = exp(-l * 5.5) * 0.10;
        sum += mix(mix(tint2.rgb, sunTint.rgb, 0.10), tint.rgb, smoothstep(hole, 0.30, l)) * plate * gaze * (iris * hair * 0.24 + rim * 0.34 + veil * 0.35) * (0.35 + 0.65 * open);

        float level = 0.62 - water * 1.05 + 0.018 * sin(q.x * 9.0 + t * 1.6) + 0.012 * sin(q.z * 11.0 - t * 1.3);
        float under = smoothstep(0.0, 0.03, q.y - level) * deep * step(0.002, water);
        float skin = exp(-pow((q.y - level) * 46.0, 2.0)) * deep * step(0.002, water);
        sum += vec3(0.20, 0.52, 1.0) * (under * 0.050 + skin * 0.16);
    }
    return sum;
}

void main() {
    vec2 uv = (qt_TexCoord0 - 0.5) * 2.0 * size / min(size.x, size.y);
    float px = 2.0 / min(size.x, size.y);
    vec3 p = vec3(uv, 1.4);
    float near = 10.0, d = 0.0;
    for (int i = 0; i < 48; i++) {
        d = body(p);
        near = min(near, d);
        if (d < 0.0008 || p.z < -1.0) break;
        p.z -= d * 0.9;
    }
    float a = smoothstep(px * 1.2, 0.0, near);
    if (a <= 0.0) { fragColor = vec4(0.0); return; }
    if (p.z < -0.9) p.z = 0.0;
    vec3 n = slope(p);
    n.z = max(n.z, 0.02);
    n = normalize(n);
    float fres = min(0.04 + 0.96 * pow(1.0 - n.z, 4.0), 0.5);
    vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
    vec3 col = room(r) * (0.09 + 0.84 * fres);
    col += within(p, n) * (1.0 - fres);
    float spec = pow(max(dot(r, normalize(sun.xyz)), 0.0), 220.0);
    col += sunTint.rgb * spec * 1.3 * sun.w;
    float caustic = pow(max(dot(n, normalize(vec3(-sun.x, 0.80, 0.34))), 0.0), 5.0);
    col += mix(tint.rgb, tint2.rgb, 0.4) * caustic * (0.15 + 0.4 * voice) * (1.0 - 0.6 * drowse);
    float nib = exp(-length(uv - vec2(-0.50, 0.70)) * 3.2) * pen;
    col += mix(tint.rgb, tint2.rgb, 0.5) * nib * (1.1 + 2.2 * voice) + tint.rgb * pen * (0.03 + 0.10 * voice) * n.z;
    col = 1.0 - exp(-col * 1.5);
    col += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
    fragColor = vec4(max(col, vec3(0.0)) * a, a) * qt_Opacity;
}
