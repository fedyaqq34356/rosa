#version 440

// Store install: light streams spiral from the screen edges into the tile,
// progress ring with a hot spark around it, shockwave when done.
//
//   /usr/lib/qt6/bin/qsb --glsl 100es,120,150,300es --hlsl 50 --msl 12 \
//       -o forge.frag.qsb forge.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;
    vec2 center;
    float time;
    float prog;
    float energy;
    float burst;
    float tileR;
    float rush;

    vec4 colA;
    vec4 colB;
    vec4 colC;
};

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

vec3 streams(float r, float ang, float seed, float dens, float spd, float twist, float flow) {
    float lr = log(max(r, 1.0));
    float u = lr * dens - flow * spd;
    float N = floor(dens * 7.0);
    float v = (ang / 6.2831853 + 0.5 + twist * lr) * N;
    vec2 cell = floor(vec2(u, v));
    cell.y = mod(cell.y, N);
    vec2 f = fract(vec2(u, v));
    float h = hash(cell + seed);
    float on = step(0.62, h);
    float cy = 0.25 + 0.5 * hash(cell + seed + 7.13);
    vec2 q = vec2((f.x - 0.5) * 0.55, f.y - cy);
    float core = exp(-dot(q, q) * 160.0);
    float tail = exp(-q.y * q.y * 260.0) * smoothstep(0.5, -0.5, q.x / 0.55) * smoothstep(-0.5, 0.2, q.x / 0.55);
    float k = hash(cell + seed + 3.7);
    vec3 c = k < 0.45 ? colA.rgb : (k < 0.8 ? colB.rgb : colC.rgb);
    float tw = 0.6 + 0.4 * sin(time * (3.0 + 4.0 * k) + h * 40.0);
    return c * on * (core * 1.6 + tail * 0.55) * tw;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 d = p - center;
    float r = length(d);
    float ang = atan(d.y, d.x);
    float far = length(size) * 0.62;

    float flow = time + rush;
    vec3 col = vec3(0.0);

    float near = smoothstep(tileR * 1.45, tileR * 2.2, r);
    float fade = near * (1.0 - smoothstep(far * 0.55, far * 1.05, r));
    float bl = (burst > 0.0 && burst < 1.0) ? pow(1.0 - burst, 1.2) : 0.0;
    float dir = 1.0 - 3.5 * smoothstep(0.0, 0.08, burst) * step(0.0001, burst) * step(burst, 0.9999);
    float amt = max(energy, bl * 1.4);
    col += streams(r, ang, 1.0, 3.2, 0.55 * dir, 0.22, flow) * fade;
    col += streams(r, ang + 1.3, 17.0, 5.0, 0.8 * dir, 0.32, flow) * fade * 0.8;
    col += streams(r, ang + 2.1, 41.0, 8.0, 1.15 * dir, 0.45, flow) * fade * 0.55;
    col *= amt;

    float halo = exp(-max(r - tileR * 1.25, 0.0) / (tileR * 0.5)) * smoothstep(tileR * 1.15, tileR * 1.4, r);
    col += mix(colA.rgb, colB.rgb, 0.4) * halo * (0.35 + 0.15 * sin(time * 2.4)) * energy;

    float R = tileR * 1.62;
    float dr = r - R;
    float a0 = atan(d.x, -d.y) / 6.2831853;
    float fa = fract(a0 + 1.0);
    float pr = clamp(prog, 0.0, 1.0);
    float aa = 1.5 / R;
    float filled = smoothstep(fa - aa, fa + aa, pr);
    float ringCore = exp(-dr * dr / 5.0);
    float ringGlow = exp(-abs(dr) / 16.0);
    col += colB.rgb * 0.10 * ringCore * energy;
    float start = smoothstep(0.0, 0.035, fa) * smoothstep(0.0, 0.035, pr);
    col += mix(colA.rgb, vec3(1.0), 0.35) * (ringCore * 1.3 * (0.35 + 0.65 * start) + ringGlow * 0.45 * start) * filled * energy;
    float da = abs(fa - pr);
    da = min(da, 1.0 - da) * 6.2831853 * R;
    float spark = exp(-(da * da + dr * dr) / 70.0) * step(0.002, pr) * (1.0 - step(0.999, pr));
    col += (vec3(1.0) * 1.4 + colB.rgb) * spark * energy;
    col += colA.rgb * exp(-(da * da) / 2600.0) * ringGlow * 0.6 * step(0.002, pr) * energy;

    if (burst > 0.0 && burst < 1.0) {
        float e = 1.0 - pow(1.0 - burst, 2.2);
        float S = e * far * 1.3;
        float S2 = S * 0.72;
        float w = 8.0 + 26.0 * burst;
        float life = pow(1.0 - burst, 1.4);
        float band = exp(-pow((r - S) / w, 2.0));
        float core = exp(-pow((r - S) / (w * 0.22), 2.0));
        float band2 = exp(-pow((r - S2) / (w * 0.7), 2.0)) * 0.45;
        col += colA.rgb * (band * 2.2 + band2 * 1.6) * life;
        col += mix(vec3(1.0), colB.rgb, 0.3) * core * life * 2.6;
        col += colB.rgb * smoothstep(S, S2, r) * step(r, S) * near * 0.12 * life;
        col += mix(vec3(1.0), colB.rgb, 0.4) * exp(-burst * 8.0) * exp(-max(r - tileR, 0.0) / (tileR * 0.7)) * smoothstep(tileR * 1.2, tileR * 1.5, r) * 1.6;
    }

    float a = clamp(max(col.r, max(col.g, col.b)), 0.0, 1.0);
    col = min(col, vec3(a));
    fragColor = vec4(col, a) * qt_Opacity;
}
