#version 440

// Змейка: объёмная трубка по ломаной из 96 точек (q0..q47, по две точки в vec4,
// голова первой). Толщина сужается к хвосту, голова — сплюснутый овал, слитый
// с телом. Свет сверху-слева, чешуя, перелив цветов темы, глаза с моргом,
// язык, мягкая тень, глоток (бугорок, бегущий по телу), ягода с кольцами,
// растворение при смерти. Генерируется scratchpad gen_snake.py.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o snake.frag.qsb snake.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float count;
    float time;
    float radius;
    float bodyLen;
    float dissolve;
    float glow;
    float gulp;
    float shadow;
    vec4 colA;
    vec4 colB;
    vec4 colC;
    vec4 colFood;
    vec4 food;
    vec4 face;
    vec4 look;
    vec4 q0;
    vec4 q1;
    vec4 q2;
    vec4 q3;
    vec4 q4;
    vec4 q5;
    vec4 q6;
    vec4 q7;
    vec4 q8;
    vec4 q9;
    vec4 q10;
    vec4 q11;
    vec4 q12;
    vec4 q13;
    vec4 q14;
    vec4 q15;
    vec4 q16;
    vec4 q17;
    vec4 q18;
    vec4 q19;
    vec4 q20;
    vec4 q21;
    vec4 q22;
    vec4 q23;
    vec4 q24;
    vec4 q25;
    vec4 q26;
    vec4 q27;
    vec4 q28;
    vec4 q29;
    vec4 q30;
    vec4 q31;
    vec4 q32;
    vec4 q33;
    vec4 q34;
    vec4 q35;
    vec4 q36;
    vec4 q37;
    vec4 q38;
    vec4 q39;
    vec4 q40;
    vec4 q41;
    vec4 q42;
    vec4 q43;
    vec4 q44;
    vec4 q45;
    vec4 q46;
    vec4 q47;
};

float bestD = 1e9;
float bestS = 0.0;
float bestSide = 1.0;
float shD = 1e9;

void seg(vec2 p, vec2 ps, vec2 a, vec2 b, float i) {
    if (i >= count - 1.0)
        return;
    vec2 ab = b - a;
    float l2 = max(dot(ab, ab), 1e-4);
    vec2 pa = p - a;
    float h = clamp(dot(pa, ab) / l2, 0.0, 1.0);
    float d = length(pa - ab * h);
    if (d < bestD) {
        bestD = d;
        bestS = (i + h) / max(count - 1.0, 1.0);
        bestSide = (ab.x * pa.y - ab.y * pa.x) >= 0.0 ? 1.0 : -1.0;
    }
    vec2 sa = ps - a;
    float hs = clamp(dot(sa, ab) / l2, 0.0, 1.0);
    shD = min(shD, length(sa - ab * hs));
}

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

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float rad(float s) {
    float tail = 1.0 - smoothstep(0.42, 1.0, s);
    float r = radius * mix(0.26, 1.0, pow(tail, 0.7));
    if (gulp >= 0.0) {
        float g = (s - gulp) * bodyLen / (radius * 2.4);
        r += radius * 0.42 * exp(-g * g) * (1.0 - gulp * 0.6);
    }
    return r;
}

vec4 over(vec4 top, vec4 under) {
    return top + under * (1.0 - top.a);
}

float segLine(vec2 p, vec2 a, vec2 b) {
    vec2 ab = b - a;
    float h = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
    return length(p - a - ab * h);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 ps = p - vec2(radius * 0.30, radius * 0.75);
    vec4 col = vec4(0.0);

    // ягода
    if (food.w > 0.001) {
        vec2 fv = p - food.xy;
        float fl = length(fv);
        float fr = food.z * (1.0 + 0.05 * sin(time * 4.2));
        float fd = fl - fr;

        float halo = exp(-max(fd, 0.0) / (food.z * 1.4)) * 0.45;
        float cyc = fract(time * 0.55);
        float rr = fr * (1.3 + cyc * 2.6);
        float ring = exp(-abs(fl - rr) / 1.4) * (1.0 - cyc) * 0.55;
        col = over(vec4(colFood.rgb, 1.0) * (halo + ring) * food.w, col);

        float fs = 1.0 - smoothstep(-0.8, 0.8, fd);
        if (fs > 0.0) {
            float q = clamp(-fd / fr, 0.0, 1.0);
            float hz = sqrt(max(0.0, 1.0 - (1.0 - q) * (1.0 - q)));
            vec2 g = fl > 0.0 ? fv / fl : vec2(0.0);
            vec3 n = normalize(vec3(g * sqrt(max(0.0, 1.0 - hz * hz)), hz));
            vec3 L = normalize(vec3(-0.45, -0.6, 0.66));
            float dif = max(dot(n, L), 0.0);
            float spec = pow(max(dot(reflect(-L, n), vec3(0.0, 0.0, 1.0)), 0.0), 30.0);
            vec3 c = colFood.rgb * (0.35 + 0.8 * dif) + vec3(1.0) * spec * 0.9
                   + colFood.rgb * pow(1.0 - hz, 3.0) * 0.6;
            col = over(vec4(c, 1.0) * fs * food.w, col);
        }
    }

    if (count < 2.0) {
        fragColor = col * qt_Opacity;
        return;
    }

    seg(p, ps, q0.xy, q0.zw, 0.0);
    seg(p, ps, q0.zw, q1.xy, 1.0);
    seg(p, ps, q1.xy, q1.zw, 2.0);
    seg(p, ps, q1.zw, q2.xy, 3.0);
    seg(p, ps, q2.xy, q2.zw, 4.0);
    seg(p, ps, q2.zw, q3.xy, 5.0);
    seg(p, ps, q3.xy, q3.zw, 6.0);
    seg(p, ps, q3.zw, q4.xy, 7.0);
    seg(p, ps, q4.xy, q4.zw, 8.0);
    seg(p, ps, q4.zw, q5.xy, 9.0);
    seg(p, ps, q5.xy, q5.zw, 10.0);
    seg(p, ps, q5.zw, q6.xy, 11.0);
    seg(p, ps, q6.xy, q6.zw, 12.0);
    seg(p, ps, q6.zw, q7.xy, 13.0);
    seg(p, ps, q7.xy, q7.zw, 14.0);
    seg(p, ps, q7.zw, q8.xy, 15.0);
    seg(p, ps, q8.xy, q8.zw, 16.0);
    seg(p, ps, q8.zw, q9.xy, 17.0);
    seg(p, ps, q9.xy, q9.zw, 18.0);
    seg(p, ps, q9.zw, q10.xy, 19.0);
    seg(p, ps, q10.xy, q10.zw, 20.0);
    seg(p, ps, q10.zw, q11.xy, 21.0);
    seg(p, ps, q11.xy, q11.zw, 22.0);
    seg(p, ps, q11.zw, q12.xy, 23.0);
    seg(p, ps, q12.xy, q12.zw, 24.0);
    seg(p, ps, q12.zw, q13.xy, 25.0);
    seg(p, ps, q13.xy, q13.zw, 26.0);
    seg(p, ps, q13.zw, q14.xy, 27.0);
    seg(p, ps, q14.xy, q14.zw, 28.0);
    seg(p, ps, q14.zw, q15.xy, 29.0);
    seg(p, ps, q15.xy, q15.zw, 30.0);
    seg(p, ps, q15.zw, q16.xy, 31.0);
    seg(p, ps, q16.xy, q16.zw, 32.0);
    seg(p, ps, q16.zw, q17.xy, 33.0);
    seg(p, ps, q17.xy, q17.zw, 34.0);
    seg(p, ps, q17.zw, q18.xy, 35.0);
    seg(p, ps, q18.xy, q18.zw, 36.0);
    seg(p, ps, q18.zw, q19.xy, 37.0);
    seg(p, ps, q19.xy, q19.zw, 38.0);
    seg(p, ps, q19.zw, q20.xy, 39.0);
    seg(p, ps, q20.xy, q20.zw, 40.0);
    seg(p, ps, q20.zw, q21.xy, 41.0);
    seg(p, ps, q21.xy, q21.zw, 42.0);
    seg(p, ps, q21.zw, q22.xy, 43.0);
    seg(p, ps, q22.xy, q22.zw, 44.0);
    seg(p, ps, q22.zw, q23.xy, 45.0);
    seg(p, ps, q23.xy, q23.zw, 46.0);
    seg(p, ps, q23.zw, q24.xy, 47.0);
    seg(p, ps, q24.xy, q24.zw, 48.0);
    seg(p, ps, q24.zw, q25.xy, 49.0);
    seg(p, ps, q25.xy, q25.zw, 50.0);
    seg(p, ps, q25.zw, q26.xy, 51.0);
    seg(p, ps, q26.xy, q26.zw, 52.0);
    seg(p, ps, q26.zw, q27.xy, 53.0);
    seg(p, ps, q27.xy, q27.zw, 54.0);
    seg(p, ps, q27.zw, q28.xy, 55.0);
    seg(p, ps, q28.xy, q28.zw, 56.0);
    seg(p, ps, q28.zw, q29.xy, 57.0);
    seg(p, ps, q29.xy, q29.zw, 58.0);
    seg(p, ps, q29.zw, q30.xy, 59.0);
    seg(p, ps, q30.xy, q30.zw, 60.0);
    seg(p, ps, q30.zw, q31.xy, 61.0);
    seg(p, ps, q31.xy, q31.zw, 62.0);
    seg(p, ps, q31.zw, q32.xy, 63.0);
    seg(p, ps, q32.xy, q32.zw, 64.0);
    seg(p, ps, q32.zw, q33.xy, 65.0);
    seg(p, ps, q33.xy, q33.zw, 66.0);
    seg(p, ps, q33.zw, q34.xy, 67.0);
    seg(p, ps, q34.xy, q34.zw, 68.0);
    seg(p, ps, q34.zw, q35.xy, 69.0);
    seg(p, ps, q35.xy, q35.zw, 70.0);
    seg(p, ps, q35.zw, q36.xy, 71.0);
    seg(p, ps, q36.xy, q36.zw, 72.0);
    seg(p, ps, q36.zw, q37.xy, 73.0);
    seg(p, ps, q37.xy, q37.zw, 74.0);
    seg(p, ps, q37.zw, q38.xy, 75.0);
    seg(p, ps, q38.xy, q38.zw, 76.0);
    seg(p, ps, q38.zw, q39.xy, 77.0);
    seg(p, ps, q39.xy, q39.zw, 78.0);
    seg(p, ps, q39.zw, q40.xy, 79.0);
    seg(p, ps, q40.xy, q40.zw, 80.0);
    seg(p, ps, q40.zw, q41.xy, 81.0);
    seg(p, ps, q41.xy, q41.zw, 82.0);
    seg(p, ps, q41.zw, q42.xy, 83.0);
    seg(p, ps, q42.xy, q42.zw, 84.0);
    seg(p, ps, q42.zw, q43.xy, 85.0);
    seg(p, ps, q43.xy, q43.zw, 86.0);
    seg(p, ps, q43.zw, q44.xy, 87.0);
    seg(p, ps, q44.xy, q44.zw, 88.0);
    seg(p, ps, q44.zw, q45.xy, 89.0);
    seg(p, ps, q45.xy, q45.zw, 90.0);
    seg(p, ps, q45.zw, q46.xy, 91.0);
    seg(p, ps, q46.xy, q46.zw, 92.0);
    seg(p, ps, q46.zw, q47.xy, 93.0);
    seg(p, ps, q47.xy, q47.zw, 94.0);

    vec2 h0 = q0.xy;
    vec2 dir = normalize(q0.xy - q0.zw + vec2(1e-4, 0.0));
    vec2 perp = vec2(-dir.y, dir.x);
    vec2 hc = h0 - dir * radius * 0.10;
    vec2 hv = p - hc;
    float along = dot(hv, dir);
    float across = dot(hv, perp);
    float dHead = length(vec2(along / 1.18, across / 1.0)) - radius * 1.30;

    float rb = rad(bestS);
    float dBody = bestD - rb;
    float d = smin(dBody, dHead, radius * 0.7);
    float headW = smoothstep(radius * 0.6, -radius * 0.3, dHead - dBody);
    float s = mix(bestS, 0.0, headW);
    float r = mix(rb, radius * 1.30, headW);

    float u = s * bodyLen;
    float side = bestD / max(rb, 1e-3) * bestSide;

    // растворение
    float dis = 1.0;
    float burn = 0.0;
    if (dissolve > 0.0) {
        float n = noise(vec2(u / (radius * 0.9), side * 2.0 + 7.0)) * 0.7
                + noise(p / (radius * 0.5)) * 0.3;
        float th = dissolve * 1.15 - 0.05;
        dis = smoothstep(th, th + 0.04, n);
        burn = smoothstep(th + 0.14, th, n) * (1.0 - smoothstep(0.85, 1.0, dissolve));
    }

    // тень
    float sd = shD - radius * 0.82;
    float sh = (1.0 - smoothstep(-radius * 0.5, radius * 1.4, sd)) * shadow * (1.0 - dissolve);
    col = over(vec4(0.0, 0.0, 0.0, sh * 0.55), col);

    // свечение вокруг
    float halo = exp(-max(d, 0.0) / (radius * 1.3)) * glow * (1.0 - dissolve);
    col = over(vec4(colC.rgb, 1.0) * halo * 0.35, col);

    // язык
    if (face.y > 0.01) {
        float w = face.y;
        vec2 tb = h0 + dir * radius * 1.35;
        vec2 tt = tb + dir * radius * 1.5 * w;
        vec2 f1 = tt + (dir * 0.55 + perp * 0.42) * radius * 0.75 * w;
        vec2 f2 = tt + (dir * 0.55 - perp * 0.42) * radius * 0.75 * w;
        float tl = min(segLine(p, tb, tt), min(segLine(p, tt, f1), segLine(p, tt, f2)));
        float ta = 1.0 - smoothstep(0.6, 1.6, tl - radius * 0.07);
        col = over(vec4(colFood.rgb * 0.95, 1.0) * ta * (1.0 - dissolve), col);
    }

    // тело
    float fw = max(fwidth(d), 0.6);
    float a = clamp(0.5 - d / fw, 0.0, 1.0) * dis;
    if (a > 0.0) {
        float q = clamp(-d / r, 0.0, 1.0);
        float hz = sqrt(max(0.0, 1.0 - (1.0 - q) * (1.0 - q)));
        vec2 g = vec2(dFdx(d), dFdy(d));
        float gl = length(g);
        g = gl > 1e-5 ? g / gl : vec2(0.0);
        vec3 n = normalize(vec3(g * sqrt(max(0.0, 1.0 - hz * hz)), hz + 0.02));
        vec3 L = normalize(vec3(-0.45, -0.6, 0.66));
        float dif = max(dot(n, L), 0.0);
        float spec = pow(max(dot(reflect(-L, n), vec3(0.0, 0.0, 1.0)), 0.0), 26.0);
        float sheen = pow(max(dot(reflect(-L, n), vec3(0.0, 0.0, 1.0)), 0.0), 5.0);
        float rim = pow(1.0 - hz, 3.0);

        float flow = 0.5 + 0.5 * sin(s * 16.0 - time * 2.0);
        vec3 base = mix(colA.rgb, colB.rgb, smoothstep(0.0, 1.0, s));
        base = mix(base, colC.rgb, flow * 0.24 * (1.0 - s * 0.6));

        // чешуя
        float sl = radius * 0.62;
        float row = floor(u / sl);
        vec2 sc = vec2(u / sl, side * 2.4 + 0.5 * mod(row, 2.0));
        vec2 f = fract(sc) - 0.5;
        float seam = smoothstep(0.36, 0.5, abs(f.x) + abs(f.y));
        float scales = seam * 0.16 * (1.0 - headW) * smoothstep(1.0, 0.55, abs(side));

        // узор вдоль хребта
        float dia = abs(fract(u / (radius * 2.6) - time * 0.0) - 0.5) * 2.0;
        float spine = smoothstep(0.62, 0.48, abs(side) * 1.4 + dia * 0.7) * (1.0 - headW);
        base = mix(base, colB.rgb * 0.55, spine * 0.35);

        vec3 c = base * (0.30 + 0.85 * dif) * (1.0 - scales)
               + vec3(1.0) * spec * 0.75
               + mix(vec3(1.0), colC.rgb, 0.5) * sheen * 0.12
               + colC.rgb * rim * 0.55;

        // мордочка: щёки, улыбка, глаза. mood: 0 обычная, 1 довольная, 2 всё
        if (headW > 0.05) {
            float mood = face.z;
            for (int k = 0; k < 2; k++) {
                float sg = k == 0 ? 1.0 : -1.0;
                vec2 ch = hc + dir * radius * 0.78 + perp * radius * 0.66 * sg;
                float cd = length(p - ch) / (radius * 0.30);
                vec3 blush = mix(colFood.rgb, vec3(1.0, 0.55, 0.65), 0.5);
                c = mix(c, blush, exp(-cd * cd * 1.4) * headW * 0.75);
            }

            vec2 mc = hc + dir * radius * 0.62;
            vec2 mv = p - mc;
            float ml = length(mv);
            float mr = radius * (mood > 0.5 && mood < 1.5 ? 0.58 : 0.48);
            float mAng = dot(mv / max(ml, 1e-3), dir);
            float smile = abs(ml - mr) - radius * 0.07;
            float smileA = clamp(0.5 - smile / max(fwidth(smile), 0.6), 0.0, 1.0)
                         * smoothstep(0.50, 0.68, mAng) * headW;
            if (mood > 1.5) smileA = 0.0;
            c = mix(c, vec3(0.08, 0.05, 0.08), smileA * 0.85);

            float er = radius * 0.50;
            for (int k = 0; k < 2; k++) {
                float sg = k == 0 ? 1.0 : -1.0;
                vec2 e = hc + dir * radius * 0.10 + perp * radius * 0.60 * sg;
                vec2 ev = p - e;
                float lid = max(face.x, 0.07);
                float ed = length(vec2(ev.x, ev.y / lid)) - er;
                float rim = ed - radius * 0.12;
                if (mood < 0.5)
                    c *= 1.0 - 0.45 * exp(-max(rim, 0.0) / (radius * 0.16)) * headW;
                float edge = clamp(0.5 - rim / max(fwidth(rim), 0.6), 0.0, 1.0);
                if (edge <= 0.0)
                    continue;
                vec3 ec3 = mix(vec3(0.08, 0.06, 0.12), colB.rgb * 0.25, 0.4);
                float em = clamp(0.5 - ed / max(fwidth(ed), 0.6), 0.0, 1.0);
                if (mood > 1.5) {
                    vec2 xv = ev / er;
                    float x1 = abs(xv.x - xv.y) * 0.7071;
                    float x2 = abs(xv.x + xv.y) * 0.7071;
                    float xd = min(x1, x2) - 0.13;
                    float xin = step(length(xv), 0.85);
                    float xa = clamp(0.5 - xd * er / 1.0, 0.0, 1.0) * xin;
                    vec3 base2 = c;
                    ec3 = mix(base2, vec3(0.10, 0.07, 0.12), xa);
                    em = 0.0;
                    c = mix(c, ec3, 1.0);
                    continue;
                } else if (mood > 0.5) {
                    vec2 hv2 = ev / er;
                    float arc = abs(length(hv2 - vec2(0.0, 0.55)) - 0.62) - 0.12;
                    float up = step(hv2.y, 0.25);
                    float aa = clamp(0.5 - arc * er, 0.0, 1.0) * up;
                    c = mix(c, vec3(0.10, 0.07, 0.12), aa);
                    continue;
                }
                vec3 white = vec3(0.97, 0.98, 1.0);
                float sh = smoothstep(-er, er, ev.y) * 0.12;
                vec3 sclera = white - sh;
                vec2 lk = look.xy * er * 0.36;
                float pd = length(ev - lk) - er * 0.56;
                float pm = clamp(0.5 - pd / max(fwidth(pd), 0.6), 0.0, 1.0);
                vec3 pupil = mix(vec3(0.06, 0.05, 0.10), colB.rgb * 0.35, smoothstep(er * 0.56, er * 0.1, length(ev - lk)) * 0.0);
                float ring = smoothstep(er * 0.56, er * 0.40, length(ev - lk)) * (1.0 - smoothstep(er * 0.40, er * 0.30, length(ev - lk)));
                pupil = mix(pupil, colC.rgb * 0.6, ring * 0.5);
                vec3 inner = mix(sclera, pupil, pm);
                float g1 = 1.0 - smoothstep(er * 0.13, er * 0.21, length(ev - lk - vec2(-0.22, -0.26) * er));
                float g2 = 1.0 - smoothstep(er * 0.05, er * 0.10, length(ev - lk - vec2(0.18, 0.20) * er));
                inner += vec3(1.0) * (g1 + g2 * 0.8) * pm;
                ec3 = mix(ec3, inner, em);
                c = mix(c, ec3, edge);
            }
        }

        c += colC.rgb * burn * 2.2;
        col = over(vec4(c, 1.0) * a, col);
    }

    fragColor = col * qt_Opacity;
}
