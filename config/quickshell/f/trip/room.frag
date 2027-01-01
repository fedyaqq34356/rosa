#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    vec4 cam;
    vec4 face;
};
layout(binding = 1) uniform sampler2D wall;
vec3 rainbow(float x) { return 0.5 + 0.5 * cos(6.28318 * (vec3(x) + vec3(0.0, 0.33, 0.67))); }
vec2 flip(vec2 v) { return 1.0 - abs(1.0 - mod(v, 2.0)); }
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 hall(vec3 ro, vec3 rd) {
    float a = max(dot(rd.xz, rd.xz), 0.0001);
    float b = dot(ro.xz, rd.xz);
    float z = (-b + sqrt(max(b * b - a * (dot(ro.xz, ro.xz) - 20.0), 0.0))) / a;
    vec3 p = ro + rd * z;
    float an = atan(p.x, -p.z) / 6.28318;
    float h = p.y;
    float rib = abs(fract(an * 14.0) - 0.5) * 2.0;
    vec3 c = mix(vec3(0.012, 0.014, 0.022), vec3(0.055, 0.06, 0.085), smoothstep(0.75, 0.98, rib) + 0.25 * smoothstep(0.1, 0.0, abs(rib - 0.7)));
    float run = 0.35 + 0.65 * pow(0.5 + 0.5 * cos(an * 6.28318 * 3.0 - t * 2.2), 3.0);
    vec3 glow = rainbow(an * 2.0 + t * 0.07);
    c += glow * run * (exp(-abs(h - 0.25) * 16.0) + exp(-abs(h - 3.05) * 13.0)) * (0.9 + 0.7 * cam.z);
    c += glow * 0.05 * exp(-abs(h - 1.6) * 0.9);
    vec2 w = vec2((fract(an * 14.0) - 0.5) * 2.0, (h - 1.75) * 1.02);
    float r = length(w);
    vec3 out1 = texture(wall, flip(vec2(an * 3.0 + t * 0.03 + 0.04 * sin(h * 6.0 + t), 0.5 - w.y * 0.3))).rgb;
    float l = dot(out1, vec3(0.333));
    out1 = mix(out1, rainbow(l * 1.4 - t * 0.12 + an) * (0.25 + l), 0.75) * 0.8;
    c = mix(c, out1, smoothstep(0.58, 0.55, r));
    c += vec3(0.5, 0.55, 0.65) * smoothstep(0.05, 0.0, abs(r - 0.60)) * (0.25 + 0.75 * smoothstep(0.0, 0.6, w.y));
    float top = smoothstep(3.2, 7.0, h);
    return mix(c, glow * 0.07 * (0.5 + 0.5 * cos(h * 5.0 - t * 2.0)), top);
}
vec4 giant(vec2 p) {
    float near = 0.84 + 0.22 * face.x;
    p = (p - vec2(0.0, -0.17 - 0.03 * face.x + 0.008 * sin(t * 0.9))) / near;
    vec2 q = vec2(p.x, p.y + 0.02);
    float body = length(q * vec2(1.0 + 0.45 * smoothstep(-0.05, 0.45, q.y), 1.28)) - 0.50;
    float a = smoothstep(0.004, -0.004, body);
    float dep = clamp(-body / 0.50, 0.0, 1.0);
    float up = sqrt(max(1.0 - (1.0 - dep) * (1.0 - dep), 0.0));
    vec2 n = normalize(q + vec2(0.0001)) * (1.0 - dep);
    vec3 c = vec3(0.010, 0.011, 0.016);
    c += rainbow(n.x * 0.5 + n.y * 0.3 + t * 0.06) * pow(1.0 - up, 2.0) * 0.75;
    c += vec3(0.75, 0.82, 0.95) * smoothstep(0.10, 0.0, abs(length(q - vec2(-0.05, 0.16)) - 0.49)) * smoothstep(-0.10, -0.34, q.y) * 0.30;
    c += rainbow(t * 0.07) * 0.16 * smoothstep(0.0, 0.42, q.y) * up;
    float sd = p.x < 0.0 ? -1.0 : 1.0;
    vec2 e = vec2(abs(p.x) - 0.205, p.y - 0.045);
    float cs = cos(0.42);
    float sn = sin(0.42);
    e = vec2(cs * e.x - sn * e.y, sn * e.x + cs * e.y);
    float xx = e.x / 0.170;
    float open = 0.118 * (1.0 - face.y) * (1.0 - xx * xx);
    float lid = open - abs(e.y);
    float in1 = smoothstep(0.0, 0.004, lid) * step(abs(xx), 1.0);
    vec2 g = p - vec2(0.205 * sd, 0.045) - face.zw;
    float r = length(g);
    float an = atan(g.y, g.x);
    float ray = 0.5 + 0.5 * sin(an * 23.0 + 3.0 * sin(r * 60.0 - t * 2.0));
    vec3 iris = rainbow(r * 7.0 - t * 0.16 + 0.15 * sd) * (0.35 + 0.65 * ray) * smoothstep(0.020, 0.075, r) * 1.15;
    vec3 ec = mix(iris, vec3(0.80, 0.82, 0.78), smoothstep(0.088, 0.093, r));
    ec *= 1.0 - 0.75 * smoothstep(0.076, 0.089, r) * smoothstep(0.100, 0.090, r);
    ec = mix(vec3(0.0), ec, smoothstep(0.036 + 0.010 * cam.z, 0.041 + 0.010 * cam.z, r));
    ec += smoothstep(0.017, 0.012, length(g - vec2(-0.030, -0.034))) + 0.5 * smoothstep(0.008, 0.004, length(g - vec2(0.026, 0.026)));
    ec *= 0.35 + 0.65 * smoothstep(0.0, 0.045, lid);
    c *= 1.0 - 0.6 * smoothstep(-0.03, 0.0, lid) * step(abs(xx), 1.15);
    c = mix(c, ec, in1);
    return vec4(c, a);
}
void main() {
    float ar = size.x / size.y;
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(ar, 1.0);
    float sw = 0.05 * cam.y;
    p = vec2(cos(sw) * p.x - sin(sw) * p.y, sin(sw) * p.x + cos(sw) * p.y);
    vec3 ro = vec3(0.35 * cam.y, 1.95, 3.55 - 0.55 * cam.x);
    vec3 f = normalize(vec3(0.0, 1.05, 0.0) - ro);
    vec3 s = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
    vec3 u = cross(s, f);
    vec3 rd = normalize(f * 1.25 + s * p.x - u * p.y);
    vec3 c = hall(ro, rd);
    if (rd.y < 0.0) {
        float z = -ro.y / rd.y;
        vec3 q = ro + rd * z;
        float r = length(q.xz);
        if (r < 4.47) {
            vec3 m = hall(q, vec3(rd.x, -rd.y, rd.z));
            float fr = pow(1.0 + rd.y, 3.0);
            c = vec3(0.010, 0.011, 0.016) + m * (0.25 + 0.6 * fr);
            float ring = 0.5 + 0.5 * cos(r * 9.0 - t * 3.2);
            c += rainbow(r * 0.18 - t * 0.08) * pow(ring, 10.0) * (0.30 + 0.35 * cam.z) * smoothstep(4.4, 2.0, r);
        }
    }
    vec4 g = giant(p);
    c = mix(c, g.rgb, g.a);
    float hole = cam.w * 0.86;
    float zt = (0.80 - ro.y) / min(rd.y, -0.0001);
    vec3 q = ro + rd * zt;
    float r = length(q.xz);
    float px = 1.6 / size.y * zt;
    vec2 o = ro.xz;
    float qa = dot(rd.xz, rd.xz);
    float qb = dot(o, rd.xz);
    float d1 = qb * qb - qa * (dot(o, o) - 1.32);
    if (rd.y < 0.0) {
        if (d1 > 0.0) {
            vec3 e = ro + rd * ((-qb - sqrt(d1)) / qa);
            if (e.y < 0.80 && e.y > 0.66) {
                float an = atan(e.x, e.z);
                c = vec3(0.02) + rainbow(an * 0.3 + t * 0.1) * smoothstep(0.045, 0.0, abs(e.y - 0.73)) * (0.8 + 0.6 * cam.z);
            }
        }
        float d2 = qb * qb - qa * (dot(o, o) - 0.10);
        if (d2 > 0.0) {
            vec3 e = ro + rd * ((-qb - sqrt(d2)) / qa);
            if (e.y < 0.66 && e.y > 0.0) c = vec3(0.02) + vec3(0.30, 0.34, 0.42) * pow(abs(e.x) / 0.32, 4.0) + vec3(0.10) * smoothstep(0.05, 0.0, abs(e.x + 0.1));
        }
        float a = smoothstep(1.149 + px, 1.149 - px, r);
        vec3 m = hall(q, vec3(rd.x, -rd.y, rd.z));
        vec3 tc = vec3(0.018, 0.02, 0.028) + m * 0.38;
        tc += vec3(0.72, 1.0, 0.88) * exp(-r * r * 2.4) * (0.26 + 0.10 * cam.z);
        tc += vec3(0.45, 1.0, 0.70) * exp(-abs(q.z - 0.75 * sin(t * 1.7)) * 34.0) * smoothstep(1.0, 0.75, r) * 0.7;
        tc += rainbow(t * 0.1 + r) * smoothstep(0.018, 0.0, abs(r - 0.98)) * 0.6;
        float dark = smoothstep(hole + px, hole - px, r) * step(0.001, cam.w);
        tc = mix(tc, rainbow(r * 1.5 + t * 0.3) * pow(r / 0.9, 5.0) * 0.7, dark);
        c = mix(c, tc, a);
    }
    float cone = smoothstep(0.30 + 0.55 * (p.y + 0.5) * 0.5, 0.0, abs(p.x)) * smoothstep(0.26, 0.02, p.y) * smoothstep(-0.6, 0.1, p.y);
    c += vec3(0.60, 1.0, 0.85) * cone * 0.10;
    c = 1.0 - exp(-c * 1.35);
    c *= 1.0 - 0.45 * smoothstep(0.45, 1.05, length(p));
    c += (hash(gl_FragCoord.xy + fract(t) * 61.0) - 0.5) * 0.018;
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * qt_Opacity;
}
