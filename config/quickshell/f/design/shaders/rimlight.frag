#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float rad;
    float t;
    float amb;
    vec2 half_;
    vec2 view;
    vec2 at;
    vec2 pad;
    vec4 hue;
    vec4 burn;
    vec4 dawn;
    vec4 run;
    vec4 runHue;
    vec4 e0;
    vec4 e1;
    vec4 e2;
    vec4 e3;
    vec4 c0;
    vec4 c1;
    vec4 c2;
    vec4 c3;
};
float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}
vec3 ember(vec2 p, vec4 e, vec4 c, float s) {
    float d = length((p - e.xy) * vec2(0.62, 1.0));
    float br = 0.78 + 0.22 * sin(t + s * 2.1);
    float core = exp(-d * d / 3.2);
    float halo = exp(-d / 5.5) * 0.55 + exp(-d / 15.0) * 0.18;
    return (mix(c.rgb, vec3(1.0), 0.65) * core + c.rgb * halo) * e.z * br;
}
void main() {
    vec2 p = qt_TexCoord0 * view + at;
    float d = box(p, half_, rad);
    float out_ = smoothstep(-1.2, 0.6, d);
    float line = exp(-d * d / 1.3);
    float low = smoothstep(-half_.y * 0.7, half_.y * 0.8, p.y);
    float u = clamp((p.x + half_.x) / max(1.0, 2.0 * half_.x), 0.0, 1.0);
    vec3 c = vec3(0.0);

    c += hue.rgb * amb * (line * 0.55 + exp(-max(d, 0.0) / 9.0) * 0.30 * out_) * (0.35 + 0.65 * low);

    float left = smoothstep(burn.x + 0.004, burn.x - 0.004, u);
    float tipx = -half_.x + burn.x * 2.0 * half_.x;
    float dx = p.x - tipx;
    float hot = exp(-dx * dx / 60.0);
    float flick = 0.88 + 0.12 * sin(t * 3.0) * sin(t * 2.0 + 1.0);
    vec3 fire = vec3(1.0, 0.62, 0.28);
    c += fire * burn.y * low * left * (line * 0.8 + exp(-max(d, 0.0) / 5.0) * 0.16 * out_);
    c += mix(fire, vec3(1.0, 0.95, 0.85), line) * burn.y * low * hot * flick * (line * 1.2 + exp(-max(d, 0.0) / 7.0) * 0.6 * out_);

    float s = p.x - mix(-half_.x - 60.0, half_.x + 60.0, dawn.x);
    float wide = exp(-s * s / (half_.x * half_.x * 0.35 + 900.0));
    float trail = smoothstep(40.0, -half_.x * 1.6 - 40.0, s) * (1.0 - smoothstep(0.55, 1.0, dawn.x));
    vec3 gold = mix(vec3(1.0, 0.55, 0.34), vec3(1.0, 0.86, 0.62), clamp(dawn.x * 1.2, 0.0, 1.0));
    c += gold * dawn.y * (wide + trail * 0.5) * (line * 0.95 + exp(-max(d, 0.0) / 14.0) * 0.55 * out_);

    float rx = p.x - mix(-half_.x - 120.0, half_.x + 120.0, run.x);
    float comet = exp(-rx * rx / 26000.0);
    c += runHue.rgb * low * out_ * comet * run.y * (line * 0.9 + exp(-max(d, 0.0) / 10.0) * 0.4);
    c += runHue.rgb * run.z * (line * 1.0 + exp(-max(d, 0.0) / 12.0) * 0.55 * out_);

    c += (ember(p, e0, c0, 0.0) + ember(p, e1, c1, 1.0) + ember(p, e2, c2, 2.0) + ember(p, e3, c3, 3.0)) * out_;

    float ps = u - mix(-0.25, 1.25, burn.z);
    float fan = 1.0 + 7.0 * smoothstep(0.02, -0.30, ps);
    float band = exp(-ps * ps / 0.030);
    vec3 off = vec3(d) - vec3(0.6, 1.0, 1.4) * fan;
    vec3 split = exp(-off * off / (1.2 + fan * 1.1));
    c += split * band * low * burn.w * 0.95;
    c += vec3(1.0) * exp(-ps * ps / 0.0016) * line * low * burn.w;

    if (dawn.z > 0.002) {
        float yy = max(0.0, p.y - half_.y);
        vec2 v = vec2(p.x, yy * 1.9) / 21.0;
        for (int i = 0; i < 3; i++) {
            float k = float(i);
            v += vec2(0.55 * sin(v.y * 1.25 + t + k * 1.7), 0.50 * cos(v.x * 0.85 - t + k * 2.3));
        }
        float web = 1.0 - min(1.0, abs(sin(v.x * 0.9)) * 1.25);
        web = web * web * (0.55 + 0.45 * sin(v.y * 1.1 + v.x * 0.4));
        float under = exp(-yy / 17.0) * smoothstep(-2.0, 5.0, p.y - half_.y) * smoothstep(half_.x + 6.0, half_.x - 46.0, abs(p.x));
        c += mix(vec3(1.0, 0.93, 0.82), hue.rgb, step(0.01, max(hue.r, max(hue.g, hue.b))) * 0.35) * (max(web, 0.0) * 0.55 + 0.05) * under * dawn.z;
    }

    c *= 1.0 - smoothstep(pad.x * 0.3, pad.x, abs(d));
    c = min(c, vec3(1.0));
    fragColor = vec4(c, max(c.r, max(c.g, c.b)) * 0.85) * qt_Opacity;
}
