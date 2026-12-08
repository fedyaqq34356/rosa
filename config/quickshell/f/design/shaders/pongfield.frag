#version 440

// Поле понга поверх рабочего стола: невидимая сетка точек, которую
// проявляет свет мяча, хвост мяча, кольца от ударов и вспышка гола.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o pongfield.frag.qsb pongfield.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float time;
    float fade;
    vec4 ball;
    vec4 vel;
    vec4 t0;
    vec4 t1;
    vec4 t2;
    vec4 t3;
    vec4 t4;
    vec4 t5;
    vec4 t6;
    vec4 t7;
    vec4 r0;
    vec4 r1;
    vec4 r2;
    vec4 r3;
    vec4 goal;
    vec4 hot;
    vec4 foe;
    vec4 dotColor;
};

float segD(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-4), 0.0, 1.0);
    return length(pa - ba * h);
}

void trail(vec2 p, vec2 a, vec2 b, float k, inout float core, inout float glow) {
    if (length(b - a) < 0.01)
        return;
    float d = segD(p, a, b);
    float fall = 1.0 - k;
    float rr = ball.z * (0.85 * fall + 0.08);
    core = max(core, (1.0 - smoothstep(rr - 1.0, rr + 1.0, d)) * fall * fall * 0.7);
    glow = max(glow, exp(-d / (ball.z * 1.4 + 4.0)) * fall * 0.45);
}

void ripple(vec2 p, vec4 r, inout vec2 disp, inout float wave) {
    if (r.w <= 0.0 || r.z >= 1.0)
        return;
    vec2 v = p - r.xy;
    float l = max(length(v), 1e-3);
    float ease = 1.0 - pow(1.0 - r.z, 3.0);
    float rad = ease * 520.0 * r.w;
    float w = exp(-pow((l - rad) / (22.0 + 30.0 * r.z), 2.0)) * (1.0 - r.z) * min(r.w, 1.4);
    disp += v / l * w * 9.0;
    wave += w;
}

void main() {
    vec2 p = qt_TexCoord0 * size;

    vec2 disp = vec2(0.0);
    float wave = 0.0;
    ripple(p, r0, disp, wave);
    ripple(p, r1, disp, wave);
    ripple(p, r2, disp, wave);
    ripple(p, r3, disp, wave);

    float gk = goal.z;
    float gWave = 0.0;
    if (goal.w != 0.0 && gk < 1.0) {
        vec2 v = p - goal.xy;
        float l = max(length(v), 1e-3);
        float rad = (1.0 - pow(1.0 - gk, 2.5)) * max(size.x, size.y) * 1.1;
        gWave = exp(-pow((l - rad) / (60.0 + 140.0 * gk), 2.0)) * (1.0 - gk);
        disp += v / l * gWave * 22.0;
    }

    vec2 pp = p - disp;

    // сетка
    float gap = 30.0;
    vec2 c = (floor(pp / gap) + 0.5) * gap;
    float dd = length(pp - c);
    float near = exp(-length(c - ball.xy) / 210.0) * ball.w;
    float breathe = 0.5 + 0.5 * sin(time * 1.1 + (c.x * 0.7 + c.y) / gap * 0.33);
    float edgeV = 1.0 - smoothstep(0.0, size.y * 0.5, abs(c.y - size.y * 0.5));
    float rad = 1.0 + 1.9 * near + 2.2 * wave + 2.0 * gWave;
    float dotA = (1.0 - smoothstep(rad - 0.7, rad + 0.7, dd))
               * (0.035 * breathe * edgeV + 0.75 * near + 0.9 * wave + 0.8 * gWave);
    vec3 goalCol = goal.w > 0.0 ? hot.rgb : foe.rgb;
    vec3 dotCol = mix(dotColor.rgb, hot.rgb, clamp(near * 1.4 + wave, 0.0, 1.0));
    dotCol = mix(dotCol, goalCol, clamp(gWave * 1.5, 0.0, 1.0));

    // средняя линия, проявляется у мяча
    float mid = abs(p.y - size.y * 0.5);
    float dash = step(0.5, fract(p.x / 26.0 - time * 0.15));
    float midNear = exp(-abs(p.x - ball.x) / 320.0) * ball.w;
    float midA = (1.0 - smoothstep(0.6, 1.6, mid)) * dash * (0.05 + 0.35 * midNear);

    // хвост
    float tc = 0.0;
    float tg = 0.0;
    trail(p, ball.xy, t0.xy, 0.0,    tc, tg);
    trail(p, t0.xy, t0.zw, 1.0/16.0, tc, tg);
    trail(p, t0.zw, t1.xy, 2.0/16.0, tc, tg);
    trail(p, t1.xy, t1.zw, 3.0/16.0, tc, tg);
    trail(p, t1.zw, t2.xy, 4.0/16.0, tc, tg);
    trail(p, t2.xy, t2.zw, 5.0/16.0, tc, tg);
    trail(p, t2.zw, t3.xy, 6.0/16.0, tc, tg);
    trail(p, t3.xy, t3.zw, 7.0/16.0, tc, tg);
    trail(p, t3.zw, t4.xy, 8.0/16.0, tc, tg);
    trail(p, t4.xy, t4.zw, 9.0/16.0, tc, tg);
    trail(p, t4.zw, t5.xy, 10.0/16.0, tc, tg);
    trail(p, t5.xy, t5.zw, 11.0/16.0, tc, tg);
    trail(p, t5.zw, t6.xy, 12.0/16.0, tc, tg);
    trail(p, t6.xy, t6.zw, 13.0/16.0, tc, tg);
    trail(p, t6.zw, t7.xy, 14.0/16.0, tc, tg);
    trail(p, t7.xy, t7.zw, 15.0/16.0, tc, tg);
    tc *= ball.w;
    tg *= ball.w;

    // мяч: эллипс, вытянутый по скорости
    vec2 bv = p - ball.xy;
    float sp = length(vel.xy);
    vec2 dir = sp > 1.0 ? vel.xy / sp : vec2(0.0, 1.0);
    float stretch = 1.0 + clamp(sp / 4200.0, 0.0, 0.32);
    vec2 local = vec2(dot(bv, dir) / stretch, dot(bv, vec2(-dir.y, dir.x)) * stretch);
    float bd = length(local);
    float r = ball.z;
    float core = (1.0 - smoothstep(r - 1.2, r + 0.8, bd)) * ball.w;
    float halo = (exp(-bd / (r * 1.3)) * 0.55 + exp(-bd / (r * 5.0)) * 0.22) * ball.w;
    float spec = (1.0 - smoothstep(0.0, r * 0.55, length(local + vec2(r * 0.28, r * 0.32)))) * core;

    vec3 ballCol = mix(hot.rgb, vec3(1.0), 0.55 + 0.45 * spec);
    float heat = clamp(vel.z, 0.0, 1.0);
    ballCol = mix(ballCol, vec3(1.0, 0.96, 0.9), heat * 0.35);

    // гол: свечение у кромки, куда влетел мяч
    float edge = 0.0;
    if (goal.w != 0.0 && gk < 1.0) {
        float fromEdge = goal.w > 0.0 ? size.y - p.y : p.y;
        edge = exp(-fromEdge / 90.0) * (1.0 - gk) * (1.0 - gk) * 0.75
             * exp(-abs(p.x - goal.x) / (size.x * 0.35));
    }

    vec3 col = vec3(0.0);
    float a = 0.0;
    col += dotCol * dotA;          a += dotA;
    col += dotColor.rgb * midA;    a += midA;
    col += goalCol * edge;         a += edge;
    col += hot.rgb * tg;           a += tg;
    col += mix(hot.rgb, vec3(1.0), 0.4) * tc; a += tc;
    col += hot.rgb * halo;         a += halo;
    col = mix(col, ballCol, core);
    a = max(a, core);

    a = clamp(a, 0.0, 1.0);
    fragColor = vec4(col, a) * fade * qt_Opacity;
}
