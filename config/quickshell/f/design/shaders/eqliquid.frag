#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    float time;
    float fill;
    float range;
    float padX;
    float padY;
    float focusX;
    float energy;
    vec2 size;
    vec4 g0;
    vec4 g1;
    vec4 g2;
    vec4 m0;
    vec4 m1;
    vec4 m2;
    vec4 ripA;
    vec4 ripB;
    vec4 accent;
    vec4 accent2;
    vec4 light;
    vec4 deep;
};

const float LF[10] = float[10](5.0, 6.0, 6.9658, 7.9658, 8.9658,
                               9.9658, 10.9658, 11.9658, 12.9658, 13.9658);

float gainAt(int i) {
    float g[10] = float[10](g0.x, g0.y, g0.z, g0.w, g1.x, g1.y, g1.z, g1.w, g2.x, g2.y);
    return g[i];
}

float levelAt(int i) {
    float m[12] = float[12](m0.x, m0.y, m0.z, m0.w, m1.x, m1.y, m1.z, m1.w,
                            m2.x, m2.y, m2.z, m2.w);
    return m[i];
}

float response(float x) {
    float f = (x - padX) / (size.x - 2.0 * padX);
    float l = log2(20.0) + f * log2(1000.0);
    float db = 0.0;
    for (int i = 0; i < 10; i++) {
        float o = l - LF[i];
        db += gainAt(i) * exp(-(o * o) / 0.72);
    }
    return clamp(db, -range * 1.2, range * 1.2);
}

float level(float x) {
    float t = clamp((x - padX) / (size.x - 2.0 * padX), 0.0, 1.0) * 11.0;
    int i = int(floor(t));
    int j = min(i + 1, 11);
    return mix(levelAt(i), levelAt(j), smoothstep(0.0, 1.0, fract(t)));
}

float ripple(vec4 r, float x) {
    float age = time - r.z;
    if (age < 0.0 || age > 3.0 || r.w <= 0.0)
        return 0.0;
    float d = abs(x - r.x);
    float front = age * 380.0;
    float env = exp(-age * 1.5) * exp(-d * 0.0035);
    float behind = smoothstep(front + 2.0, front - 50.0, d);
    return r.w * env * behind * sin(d * 0.065 - age * 15.0);
}

float surface(float x) {
    float mid = size.y * 0.5;
    float amp = mid - padY;
    float s = mid - response(x) / range * amp;
    float lv = level(x);
    s += (sin(x * 0.035 - time * 4.2) * 0.6 + sin(x * 0.071 + time * 6.1) * 0.4) * lv * 14.0;
    s += sin(x * 0.021 + time * 1.3) * 1.4;
    s += ripple(ripA, x) + ripple(ripB, x);
    float slosh = sin(3.14159 * fill);
    s += sin(x * 0.028 - time * 5.0) * 9.0 * slosh;
    return mix(size.y + 40.0, s, fill);
}

float caustic(vec2 uv, float t) {
    vec2 p = mod(uv * 6.28318, 6.28318) - 250.0;
    vec2 i = p;
    float c = 1.0;
    float inten = 0.005;
    for (int n = 0; n < 4; n++) {
        float tt = t * (1.0 - (3.5 / float(n + 1)));
        i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
        c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
    }
    c /= 4.0;
    c = 1.17 - pow(c, 1.4);
    return pow(abs(c), 8.0);
}

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void main() {
    vec2 p = qt_TexCoord0 * size;
    float s = surface(p.x);
    float d = p.y - s;

    float edge = smoothstep(padX - 26.0, padX + 4.0, p.x)
               * smoothstep(size.x - padX + 26.0, size.x - padX - 4.0, p.x);

    vec3 rgb = vec3(0.0);
    float a = 0.0;

    if (d > 0.0) {
        float depth = clamp(d / (size.y * 0.75), 0.0, 1.0);
        vec3 body = mix(accent.rgb, deep.rgb, pow(depth, 0.55));
        float ba = mix(0.46, 0.10, depth);
        rgb += body * ba;
        a += ba;

        vec2 uv = p / size.y * 1.15;
        float c = caustic(uv, time * 0.32 + 23.0);
        float ca = c * 0.30 * (1.0 - depth * 0.7);
        rgb += light.rgb * ca;
        a += ca * 0.45;

        float sheen = exp(-d / 9.0) * 0.45;
        rgb += mix(accent.rgb, light.rgb, 0.5) * sheen;
        a += sheen * 0.5;

        if (focusX >= 0.0) {
            float fc = exp(-pow((p.x - focusX) / 24.0, 2.0)) * (1.0 - depth * 0.8);
            rgb += light.rgb * fc * 0.22;
            a += fc * 0.10;
        }

        float cell = 30.0;
        float ci = floor(p.x / cell);
        if (hash(ci + 11.0) < 0.6) {
            float h = hash(ci);
            float speed = 16.0 + h * 26.0 + energy * 30.0;
            float r = 1.1 + hash(ci + 7.0) * 2.3;
            float cx = (ci + 0.25 + 0.5 * hash(ci + 3.0)) * cell + sin(time * 1.6 + h * 20.0) * 3.0;
            float period = size.y + 60.0;
            float by = size.y + 12.0 - mod(time * speed + h * 900.0, period);
            float sb = surface(cx);
            float dist = length(p - vec2(cx, by));
            float shape = smoothstep(r + 0.9, r - 0.2, dist)
                        * (0.3 + 0.7 * smoothstep(r * 0.2, r, dist));
            float life = smoothstep(0.0, 26.0, by - sb) * step(sb + r, by);
            float bub = shape * life * 0.75;
            rgb += light.rgb * bub;
            a += bub * 0.6;
        }
    }

    float line = exp(-(d * d) / 1.7);
    float glow = exp(-abs(d) / 7.0) * (0.32 + energy * 0.35);
    rgb += light.rgb * line * 0.95 + accent.rgb * glow;
    a += line * 0.95 + glow * 0.55;

    if (d < 0.0) {
        float halo = exp(d / 26.0) * (0.10 + energy * 0.16);
        rgb += accent.rgb * halo;
        a += halo * 0.6;
    }

    a = clamp(a, 0.0, 1.0) * edge;
    rgb *= edge;
    fragColor = vec4(rgb, a) * qt_Opacity;
}
