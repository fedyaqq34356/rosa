#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 cam;
    vec4 look;
};
layout(binding = 1) uniform sampler2D wall;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 rainbow(float x) { return 0.5 + 0.5 * cos(6.28318 * (vec3(x) + vec3(0.0, 0.33, 0.67))); }
float tall(vec2 id) {
    if (abs(id.x) < 0.5) return 0.0;
    if (abs(id.x) < 1.5 && abs(id.y + 0.5 - look.w) < 1.6) return 0.0;
    float h = hash(id);
    return 0.7 + 3.4 * h * h + 0.35 * look.z * step(0.6, hash(id + 4.0));
}
void main() {
    float ar = size.x / size.y;
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(ar, -1.0);
    float cs = cos(cam.w);
    float sn = sin(cam.w);
    p = vec2(cs * p.x - sn * p.y, sn * p.x + cs * p.y);
    float cy = cos(look.x);
    float sy = sin(look.x);
    float cp = cos(look.y);
    float sp = sin(look.y);
    vec3 rd = normalize(vec3(sy * cp, sp, cy * cp) * 1.1 + vec3(cy, 0.0, -sy) * p.x + vec3(-sy * sp, cp, -cy * sp) * p.y);
    rd += vec3(0.00013, 0.00017, 0.00011);
    vec3 ro = cam.xyz;
    vec3 iv = 1.0 / rd;
    vec2 id = floor(ro.xz);
    vec2 sg = sign(rd.xz);
    vec2 sd = (sg * (id - ro.xz) + sg * 0.5 + 0.5) * abs(iv.xz);
    float far = 60.0;
    vec3 n = vec3(0.0);
    float h = 0.0;
    float hit = 0.0;
    float at = 0.0;
    for (int i = 0; i < 52; i++) {
        h = tall(id);
        if (h > 0.0) {
            vec3 lo = (vec3(id.x + 0.10, 0.0, id.y + 0.10) - ro) * iv;
            vec3 hi = (vec3(id.x + 0.90, h, id.y + 0.90) - ro) * iv;
            vec3 a = min(lo, hi);
            vec3 b = max(lo, hi);
            float zn = max(max(a.x, a.y), a.z);
            float zf = min(min(b.x, b.y), b.z);
            if (zn < zf && zn > 0.0) {
                far = zn;
                hit = 1.0;
                n = zn == a.y ? vec3(0.0, 1.0, 0.0) : (zn == a.x ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0));
                break;
            }
        }
        if (sd.x < sd.y) { at = sd.x; sd.x += abs(iv.x); id.x += sg.x; }
        else { at = sd.y; sd.y += abs(iv.z); id.y += sg.y; }
        float y = ro.y + rd.y * at;
        if (y < 0.0 || (y > 4.6 && rd.y > 0.0)) break;
    }
    vec3 haze = rainbow(rd.x * 0.25 + t * 0.03 + 0.62) * 0.34 + vec3(0.10, 0.0, 0.16);
    float up = clamp(rd.y, 0.0, 1.0);
    vec3 c = mix(haze, vec3(0.015, 0.005, 0.05), smoothstep(0.0, 0.45, up));
    vec2 st = rd.xy / max(abs(rd.z), 0.1) * 70.0;
    c += step(0.985, hash(floor(st))) * smoothstep(0.45, 0.1, length(fract(st) - 0.5)) * up * 2.0;
    float moon = length(rd.xy / max(rd.z, 0.05) - vec2(0.30, 0.34));
    c = mix(c, mix(vec3(1.0, 0.92, 0.75), rainbow(moon * 5.0 - t * 0.2), 0.45), smoothstep(0.135, 0.128, moon) * step(0.05, rd.z));
    c += rainbow(t * 0.1) * 0.30 * exp(-max(moon - 0.13, 0.0) * 9.0) * step(0.05, rd.z);
    if (hit < 0.5 && rd.y < 0.0) far = -ro.y / rd.y;
    if (hit > 0.5 || rd.y < 0.0) {
        vec3 q = ro + rd * far;
        float soft = exp(-far * mix(0.15, 0.022, smoothstep(0.10, 0.9, -look.y)));
        vec3 g;
        if (hit > 0.5) {
            vec3 tone = rainbow(hash(id + 1.7) + t * 0.05);
            vec2 f = q.xz - id;
            g = vec3(0.012, 0.010, 0.025);
            vec2 e2 = min(f - 0.10, 0.90 - f);
            if (n.y > 0.5) {
                g += tone * exp(-min(e2.x, e2.y) * 45.0) * 1.5;
                float roof = max(abs(f.x - 0.5), abs(f.y - 0.5));
                g += tone * (0.10 + 0.55 * pow(0.5 + 0.5 * cos(roof * 38.0 - t * 4.0), 6.0));
            } else {
                float u = n.x > 0.5 ? f.y : f.x;
                float edge = min(u - 0.10, 0.90 - u);
                vec2 w = vec2((u - 0.10) / 0.8 * 7.0, q.y * 9.0);
                vec2 fw = abs(fract(w) - 0.5);
                float lamp = hash(floor(w) + id * 7.0 + (n.x > 0.5 ? 31.0 : 0.0));
                float pane = smoothstep(0.36, 0.28, fw.x) * smoothstep(0.34, 0.26, fw.y);
                float bar = step(q.y / h, 0.35 + 0.5 * hash(vec2(floor(w.x), id.x + id.y)) + 0.35 * look.z);
                g += mix(tone, vec3(1.0, 0.85, 0.6), 0.35) * mix(0.22, pane * step(0.38, lamp), soft) * (0.35 + 0.9 * bar);
                g += tone * (exp(-edge * 55.0) * 0.9 + exp(-abs(h - q.y) * 38.0) * 1.5) * (0.8 + 0.6 * look.z);
                g += rainbow(q.z * 0.1 + t * 0.2) * exp(-q.y * 5.0) * 0.35;
            }
        } else {
            vec2 f = fract(q.xz);
            g = vec3(0.012, 0.008, 0.028);
            float lane = smoothstep(0.035, 0.0, abs(f.x - 0.5)) * step(0.5, fract(q.z * 3.0));
            float car = pow(0.5 + 0.5 * sin(q.z * 5.0 - t * 9.0 * sign(f.x - 0.5)), 18.0) * smoothstep(0.05, 0.0, abs(abs(f.x - 0.5) - 0.22));
            g += (rainbow(q.z * 0.07 + t * 0.15) * lane * 0.8 + mix(vec3(1.0, 0.25, 0.2), vec3(1.0, 0.95, 0.8), step(0.5, f.x)) * car * 1.8) * step(abs(q.x - 0.5), 0.5);
            float cross1 = exp(-min(min(f.y, 1.0 - f.y), min(f.x, 1.0 - f.x)) * 22.0);
            g += rainbow(q.x * 0.1 + q.z * 0.1 - t * 0.2) * cross1 * 0.45;
            vec2 d = vec2((q.x - 0.5) / ar, look.w - q.z);
            vec2 b = abs(d) - 0.5;
            float o = max(b.x, b.y);
            if (o < 0.0) g = -log(max(1.0 - texture(wall, d + 0.5).rgb, 0.02)) / 1.35;
            else g += rainbow(o * 3.0 - t * 0.6) * exp(-o * 14.0) * 1.2;
            if (o < 0.0) soft = 1.0;
        }
        c = mix(haze, g, soft);
    }
    c = 1.0 - exp(-c * 1.35);
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * qt_Opacity;
}
