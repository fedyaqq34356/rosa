#version 440

// Живая погода. backdrop 1 — целая сцена с небом (фон карточки),
// 0 — только значок на прозрачном фоне (вместо глифа).
// kind: 0 ясно, 1 малооблачно, 2 облачно, 3 туман, 4 морось, 5 дождь,
// 6 снег, 7 гроза. night 0..1, warm 0..1 — рассвет/закат.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o weather.frag.qsb weather.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float time;
    float kind;
    float night;
    float warm;
    float backdrop;
    float radius;
    float wind;
    float flash;
    float seed;
    float amount;
    vec4 fade;
};

const float PI = 3.14159265;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * noise(p);
        p = p * 2.03 + vec2(17.1, 9.2);
        a *= 0.5;
    }
    return v;
}

vec4 over(vec4 top, vec4 under) {
    return top + under * (1.0 - top.a);
}

float roundBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// ── небо ────────────────────────────────────────────────────────────────
vec3 sky(vec2 uv, float cover) {
    vec3 dayTop = vec3(0.16, 0.38, 0.78);
    vec3 dayLow = vec3(0.52, 0.74, 0.96);
    vec3 warmTop = vec3(0.24, 0.20, 0.48);
    vec3 warmLow = vec3(1.00, 0.56, 0.36);
    vec3 nightTop = vec3(0.015, 0.025, 0.08);
    vec3 nightLow = vec3(0.06, 0.08, 0.19);
    float h = smoothstep(0.0, 1.0, uv.y);
    vec3 dayC = mix(dayTop, dayLow, h);
    vec3 warmC = mix(warmTop, warmLow, pow(h, 1.4));
    vec3 nightC = mix(nightTop, nightLow, h);
    vec3 c = mix(dayC, warmC, warm);
    c = mix(c, nightC, night);
    vec3 grey = mix(vec3(0.45, 0.50, 0.58), vec3(0.07, 0.08, 0.11), night);
    grey = mix(grey, grey * vec3(1.1, 0.85, 0.8), warm * 0.5);
    return mix(c, grey, cover);
}

float stars(vec2 q, float t) {
    vec2 g = q * 34.0;
    vec2 id = floor(g);
    vec2 f = fract(g) - 0.5;
    float h = hash(id + seed);
    if (h < 0.88)
        return 0.0;
    vec2 o = vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5;
    float d = length(f - o * 0.6);
    float tw = 0.55 + 0.45 * sin(t * (1.5 + h * 3.0) + h * 40.0);
    return smoothstep(0.09, 0.0, d) * tw * (h - 0.88) * 8.0;
}

// ── солнце и луна ─────────────────────────────────────────────────────────
vec4 sun(vec2 q, vec2 c, float r, float t) {
    vec2 v = q - c;
    float d = length(v);
    float ang = atan(v.y, v.x);
    float rays = 0.5 + 0.5 * cos(ang * 9.0 + t * 0.35) * cos(ang * 5.0 - t * 0.22);
    float halo = exp(-max(d - r, 0.0) / (r * 0.9)) * 0.55
               + exp(-max(d - r, 0.0) / (r * 2.4)) * 0.25 * (0.6 + 0.4 * rays);
    vec3 core = mix(vec3(1.0, 0.86, 0.45), vec3(1.0, 0.98, 0.85), smoothstep(r, 0.0, d));
    core = mix(core, vec3(1.0, 0.55, 0.30), warm * 0.7);
    float disk = smoothstep(r + 0.004, r - 0.004, d);
    vec3 glowC = mix(vec3(1.0, 0.78, 0.35), vec3(1.0, 0.50, 0.30), warm);
    vec4 col = vec4(glowC, 1.0) * clamp(halo, 0.0, 1.0);
    col = over(vec4(core, 1.0) * disk, col);
    return col;
}

vec4 moon(vec2 q, vec2 c, float r, float t) {
    vec2 v = q - c;
    float d = length(v);
    float cut = length(v - vec2(r * 0.55, -r * 0.30)) - r * 0.92;
    float body = smoothstep(0.004, -0.004, d - r) * smoothstep(-0.004, 0.004, cut);
    float crater = fbm(v / r * 3.0 + 4.0);
    vec3 mc = mix(vec3(0.86, 0.88, 0.95), vec3(0.70, 0.72, 0.82), smoothstep(0.45, 0.7, crater));
    float halo = exp(-max(d - r, 0.0) / (r * 1.4)) * 0.35 * (0.9 + 0.1 * sin(t * 0.8));
    vec4 col = vec4(vec3(0.70, 0.78, 1.0), 1.0) * halo;
    col = over(vec4(mc, 1.0) * body, col);
    return col;
}

// ── облако-значок из шариков ──────────────────────────────────────────────
float puff(vec2 q, vec2 c, float s) {
    vec2 v = (q - c) / s;
    float d = length(v - vec2(-0.42, 0.10)) - 0.34;
    d = min(d, length(v - vec2(0.02, -0.08)) - 0.46);
    d = min(d, length(v - vec2(0.45, 0.10)) - 0.32);
    d = min(d, roundBox(v - vec2(0.02, 0.24), vec2(0.78, 0.20), 0.20));
    return d * s;
}

vec4 iconCloud(vec2 q, vec2 c, float s, float dark, float lit) {
    float d = puff(q, c, s);
    float a = smoothstep(0.006, -0.006, d);
    float inner = clamp(-d / (s * 0.35), 0.0, 1.0);
    float top = smoothstep(c.y + s * 0.3, c.y - s * 0.6, q.y);
    vec3 base = mix(vec3(0.92, 0.95, 1.0), vec3(0.45, 0.50, 0.60), dark);
    base = mix(base, base * vec3(0.55, 0.60, 0.80), night * 0.6);
    vec3 col = base * (0.80 + 0.25 * top + 0.08 * inner) + vec3(0.9, 0.95, 1.0) * lit;
    float edge = exp(-abs(d) / (s * 0.05)) * 0.18 * (1.0 - dark);
    col += vec3(edge);
    float shade = smoothstep(0.0, s * 0.5, -puff(q - vec2(-s * 0.06, -s * 0.10), c, s));
    col *= 0.9 + 0.1 * shade;
    return vec4(col, 1.0) * a;
}

// ── осадки ─────────────────────────────────────────────────────────────
float rainLayer(vec2 q, float t, float scale, float speed, float len, float dens) {
    vec2 p = q * scale;
    p.x += p.y * wind * 0.35;
    float col = floor(p.x);
    float h = hash(vec2(col, scale) + seed);
    if (h > dens)
        return 0.0;
    float y = fract(p.y * 0.25 - t * speed * (0.8 + h * 0.5) + h * 7.0);
    float x = abs(fract(p.x) - 0.5);
    float streak = smoothstep(0.09, 0.0, x) * smoothstep(0.0, 0.04, y) * smoothstep(len, 0.0, y);
    return streak;
}

float snowLayer(vec2 q, float t, float scale, float speed, float size) {
    vec2 p = q * scale;
    p.y -= t * speed;
    p.x += sin(p.y * 0.7 + t * 0.9) * 0.25 + t * wind * 0.25 * speed;
    vec2 id = floor(p);
    vec2 f = fract(p) - 0.5;
    float h = hash(id + seed);
    if (h < 0.35)
        return 0.0;
    vec2 o = (vec2(hash(id + 2.3), hash(id + 5.9)) - 0.5) * 0.6;
    float d = length(f - o);
    return smoothstep(size, size * 0.3, d) * (0.6 + 0.4 * h);
}

float bolt(vec2 q, float x0, float y0, float y1, float w) {
    if (q.y < y0 || q.y > y1)
        return 0.0;
    float k = (q.y - y0) / (y1 - y0);
    float x = x0 + (noise(vec2(q.y * 9.0, seed * 13.0)) - 0.5) * 0.18
                 + (noise(vec2(q.y * 31.0, seed * 7.0)) - 0.5) * 0.05 + k * 0.05;
    float d = abs(q.x - x);
    return exp(-d / w) * smoothstep(1.0, 0.85, k);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float asp = size.x / max(size.y, 1.0);
    vec2 q = vec2(uv.x * asp, uv.y);
    float t = time;
    float k = kind;

    bool clear = k < 0.5;
    bool partly = k > 0.5 && k < 1.5;
    bool cloudy = k > 1.5 && k < 2.5;
    bool fog = k > 2.5 && k < 3.5;
    bool drizzle = k > 3.5 && k < 4.5;
    bool rain = k > 4.5 && k < 5.5;
    bool snow = k > 5.5 && k < 6.5;
    bool storm = k > 6.5;

    float cover = clear ? 0.0 : partly ? 0.12 : fog ? 0.75 : cloudy ? 0.55
                : drizzle ? 0.72 : rain ? 0.88 : snow ? 0.62 : 0.97;

    vec4 col = vec4(0.0);

    if (backdrop > 0.5) {
        // сцена
        vec3 base = sky(uv, cover);
        col = vec4(base, 1.0);

        float st = stars(q + vec2(t * 0.002, 0.0), t) * night * (1.0 - cover * 1.1);
        col.rgb += vec3(0.9, 0.95, 1.0) * max(st, 0.0);

        vec2 bodyC = vec2(asp * 0.74, 0.30);
        float br = 0.13;
        if (!(rain || storm || fog)) {
            vec4 b = night > 0.5 ? moon(q, bodyC, br * 0.95, t) : sun(q, bodyC, br, t);
            b *= 1.0 - cover * 0.75;
            col = over(b, col);
        } else if (night < 0.5) {
            float d = length(q - bodyC);
            col.rgb += vec3(1.0, 0.92, 0.75) * exp(-d / 0.35) * 0.18 * (1.0 - night);
        }

        if (rain || storm || fog) {
            vec3 oc = mix(vec3(0.40, 0.44, 0.50), vec3(0.06, 0.07, 0.10), night);
            oc *= storm ? 0.62 : 1.0;
            col.rgb = mix(col.rgb, oc, storm ? 0.85 : 0.6);
        }

        // облака: два слоя, ближний быстрее
        if (!clear) {
            for (int i = 0; i < 2; i++) {
                float fi = float(i);
                float sp = (0.012 + 0.010 * fi) * (1.0 + wind * 1.5);
                vec2 cq = q * vec2(1.6 + fi * 0.8, 3.0 + fi * 1.4) + vec2(t * sp * 8.0 + fi * 11.0, fi * 3.0);
                float n = fbm(cq);
                float thr = mix(0.70, 0.16, cover) - fi * 0.04;
                float band = smoothstep(0.95, 0.15, uv.y) * (partly ? smoothstep(0.75, 0.25, uv.y) : 1.0);
                float dens = smoothstep(thr, thr + 0.22, n) * band;
                float litN = fbm(cq + vec2(-0.25, -0.35));
                float lit = clamp((n - litN) * 3.0 + 0.5, 0.0, 1.0);
                vec3 dark = mix(vec3(0.55, 0.60, 0.68), vec3(0.10, 0.11, 0.15), night);
                dark = mix(dark, dark * ((storm) ? 0.42 : 0.6), (rain || storm || drizzle) ? 1.0 : 0.0);
                vec3 light = mix(vec3(1.0, 1.0, 1.0), vec3(0.30, 0.34, 0.45), night);
                light = mix(light, light * (storm ? 0.55 : 0.75), (rain || storm) ? 1.0 : 0.0);
                light = mix(light, vec3(1.0, 0.72, 0.55), warm * 0.8 * (1.0 - night));
                vec3 cc = mix(dark, light, lit * (0.6 + 0.4 * (1.0 - fi)));
                cc += vec3(0.85, 0.88, 1.0) * flash * 0.9 * dens;
                col = over(vec4(cc, 1.0) * dens * (0.85 + 0.15 * fi), col);
            }
        }

        // туман
        if (fog || drizzle) {
            float f1 = fbm(vec2(q.x * 1.3 + t * 0.04, q.y * 5.0));
            float f2 = fbm(vec2(q.x * 2.1 - t * 0.06, q.y * 8.0 + 4.0));
            float fd = (smoothstep(0.3, 0.75, f1) * 0.6 + smoothstep(0.35, 0.8, f2) * 0.45)
                     * smoothstep(0.05, 0.8, uv.y) * (fog ? 1.0 : 0.45);
            vec3 fc = mix(vec3(0.86, 0.88, 0.92), vec3(0.25, 0.28, 0.36), night);
            if (fog)
                col.rgb = mix(col.rgb, fc, 0.35 * smoothstep(0.0, 1.0, uv.y));
            col = over(vec4(fc, 1.0) * clamp(fd, 0.0, 1.0), col);
        }

        // дождь
        if (drizzle || rain || storm) {
            float a = 0.0;
            float dens = drizzle ? 0.35 : storm ? 0.85 : 0.65;
            a += rainLayer(q, t, 26.0, 1.6, 0.20, dens) * 0.35;
            a += rainLayer(q + 0.37, t, 18.0, 1.9, 0.26, dens) * 0.55;
            a += rainLayer(q + 0.71, t, 11.0, 2.2, 0.32, dens * 0.8) * 0.8;
            a *= amount;
            vec3 rc = mix(vec3(0.85, 0.90, 1.0), vec3(0.55, 0.62, 0.80), night);
            col = over(vec4(rc, 1.0) * clamp(a * 1.5, 0.0, 1.0) * 0.8, col);

            // брызги у нижнего края
            for (int i = 0; i < 7; i++) {
                float fi = float(i);
                float per = 0.55 + hash(vec2(fi, 3.0)) * 0.6;
                float ph = fract(t / per + hash(vec2(fi, 9.0)));
                float cyc = floor(t / per + hash(vec2(fi, 9.0)));
                float sx = hash(vec2(fi, cyc)) * asp;
                vec2 sv = (q - vec2(sx, 0.965)) * vec2(1.0, 3.2);
                float rr = ph * 0.05;
                float ring = exp(-abs(length(sv) - rr) / 0.004) * (1.0 - ph) * step(sv.y, 0.0);
                col = over(vec4(rc, 1.0) * ring * 0.6 * amount, col);
            }
        }

        // снег
        if (snow) {
            float a = snowLayer(q, t, 22.0, 1.0, 0.07) * 0.45
                    + snowLayer(q + 0.5, t, 14.0, 1.4, 0.09) * 0.7
                    + snowLayer(q + 0.9, t, 8.0, 1.8, 0.11) * 0.95;
            col = over(vec4(vec3(1.0), 1.0) * clamp(a, 0.0, 1.0) * 0.9, col);
        }

        // молния
        if (storm && flash > 0.05) {
            float bx = (0.2 + 0.6 * fract(seed * 7.13)) * asp;
            float b = bolt(q, bx, 0.12, 0.95, 0.006) * smoothstep(0.4, 0.8, flash);
            col.rgb += vec3(0.85, 0.88, 1.0) * b * 1.6;
            col.rgb += vec3(0.7, 0.75, 1.0) * flash * 0.22;
        }

        // мягкие края: слева, справа, сверху, снизу (доля размера)
        if (fade.x > 0.0) col *= smoothstep(0.0, fade.x, uv.x);
        if (fade.y > 0.0) col *= smoothstep(0.0, fade.y, 1.0 - uv.x);
        if (fade.z > 0.0) col *= smoothstep(0.0, fade.z, uv.y);
        if (fade.w > 0.0) col *= smoothstep(0.0, fade.w, 1.0 - uv.y);

        // скруглённые углы
        if (radius > 0.0) {
            vec2 pp = uv * size - size * 0.5;
            float rd = roundBox(pp, size * 0.5, radius);
            col *= clamp(0.5 - rd, 0.0, 1.0);
        }
    } else {
        // значок
        vec2 ic = vec2(asp * 0.5, 0.5);
        float s = 0.36;
        bool showBody = clear || partly || ((cloudy || drizzle) && false);
        vec2 sunC = clear ? ic : ic + vec2(-0.16, -0.14);
        float sr = clear ? 0.20 : 0.16;
        if (clear || partly) {
            vec4 b = night > 0.5 ? moon(q, sunC, sr, t) : sun(q, sunC, sr, t);
            col = over(b, col);
        }
        if (!clear) {
            float bob = sin(t * 0.9) * 0.012;
            vec2 cc = ic + vec2(partly ? 0.06 : 0.0, (partly ? 0.08 : 0.0) + bob);
            if (rain || storm || drizzle || snow)
                cc.y -= 0.10;
            float darkK = storm ? 0.85 : rain ? 0.45 : (fog || cloudy) ? 0.2 : drizzle ? 0.3 : 0.0;
            if (cloudy || fog) {
                vec4 back = iconCloud(q, cc + vec2(0.16, -0.10), s * 0.70, darkK + 0.25, 0.0);
                col = over(back * 0.9, col);
            }
            // осадки под облаком
            if (drizzle || rain || storm || snow) {
                for (int i = 0; i < 5; i++) {
                    float fi = float(i);
                    float x = cc.x - 0.20 + fi * 0.10;
                    float per = snow ? 1.8 : 0.75;
                    float ph = fract(t / per + hash(vec2(fi, 1.0)));
                    float y = cc.y + 0.14 + ph * 0.36;
                    float fade = smoothstep(0.0, 0.15, ph) * smoothstep(1.0, 0.7, ph);
                    if (snow) {
                        float xs = x + sin(t * 1.6 + fi * 2.0) * 0.02;
                        float d = length(q - vec2(xs, y));
                        col = over(vec4(1.0) * smoothstep(0.028, 0.016, d) * fade, col);
                    } else {
                        if (drizzle && mod(fi, 2.0) > 0.5)
                            continue;
                        vec2 a = vec2(x + 0.025, y - 0.06);
                        vec2 b2 = vec2(x - 0.012, y + 0.03);
                        vec2 ab = b2 - a;
                        float hh = clamp(dot(q - a, ab) / dot(ab, ab), 0.0, 1.0);
                        float d = length(q - a - ab * hh);
                        vec3 rc = vec3(0.55, 0.75, 1.0);
                        col = over(vec4(rc, 1.0) * smoothstep(0.019, 0.010, d) * fade, col);
                    }
                }
            }
            vec4 front = iconCloud(q, cc, s, darkK, flash * 0.6);
            col = over(front, col);
            if (storm && flash > 0.05) {
                float b = bolt(q, cc.x + 0.02, cc.y + 0.12, cc.y + 0.48, 0.008) * smoothstep(0.3, 0.7, flash);
                col = over(vec4(vec3(1.0, 0.92, 0.55), 1.0) * clamp(b * 1.4, 0.0, 1.0), col);
            }
            if (fog) {
                for (int i = 0; i < 3; i++) {
                    float fi = float(i);
                    float y = cc.y + 0.18 + fi * 0.07;
                    float x = sin(t * 0.7 + fi * 1.7) * 0.04;
                    vec2 a = vec2(ic.x - 0.26 + x, y);
                    vec2 b2 = vec2(ic.x + 0.22 + x, y);
                    vec2 ab = b2 - a;
                    float hh = clamp(dot(q - a, ab) / dot(ab, ab), 0.0, 1.0);
                    float d = length(q - a - ab * hh);
                    col = over(vec4(vec3(0.85, 0.88, 0.95), 1.0) * smoothstep(0.018, 0.010, d) * 0.85, col);
                }
            }
        }
    }

    if (backdrop < 0.5) {
        col *= smoothstep(0.5, 0.36, length((uv - 0.5) * vec2(1.0, 0.82)));
    }

    fragColor = col * qt_Opacity;
}
