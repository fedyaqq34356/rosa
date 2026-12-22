#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float r;
    vec2 size;
    vec4 c0;
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 c4;
    vec4 c5;
    vec4 tint;
    vec4 tint2;
    vec4 lamp;
    vec4 lampTint;
    vec2 sep;
    vec2 slosh;
    vec2 pull;
    float neck;
    float flash;
};

float press(float v, vec2 u, vec2 c) {
    if (c.y < 0.001) return v;
    float w = max(dot(u, vec2(cos(c.x), sin(c.x))), 0.0) * r / c.y;
    float k = 0.30 * smoothstep(0.0, 0.10, r / c.y - 1.0);
    float h = max(k - abs(v - w), 0.0);
    return max(v, w) + (k > 0.0001 ? h * h / (4.0 * k) : 0.0);
}

float lift(vec2 p) {
    float st = length(pull);
    if (st > 0.001) {
        vec2 d = pull / st;
        float along = dot(p, d);
        vec2 side = p - d * along;
        p = d * along / (1.0 + st) + side * sqrt(1.0 + st);
    }
    float rr = r * r;
    vec2 a = p - sep;
    vec2 b = p + sep;
    float A = rr - dot(a, a);
    float B = rr - dot(b, b);
    float k = neck * rr;
    float h = max(k - abs(A - B), 0.0);
    float z = max(A, B) + (k > 0.01 ? h * h / (4.0 * k) : 0.0);
    float l = length(p);
    if (l > 0.5) {
        vec2 u = p / l;
        float v = 1.0;
        v = press(v, u, c0.xy); v = press(v, u, c0.zw);
        v = press(v, u, c1.xy); v = press(v, u, c1.zw);
        v = press(v, u, c2.xy); v = press(v, u, c2.zw);
        v = press(v, u, c3.xy); v = press(v, u, c3.zw);
        v = press(v, u, c4.xy); v = press(v, u, c4.zw);
        v = press(v, u, c5.xy); v = press(v, u, c5.zw);
        z -= (v * v - 1.0) * l * l;
    }
    return z;
}

float box(vec3 d) {
    float top = smoothstep(0.55, 0.86, -d.y) * smoothstep(0.95, 0.45, abs(d.x + 0.16));
    float strip = smoothstep(0.13, 0.02, abs(d.x - 0.74 + d.y * 0.18)) * smoothstep(-0.75, 0.0, d.y) * smoothstep(0.80, 0.2, d.y);
    return top * (0.35 + 0.75 * smoothstep(0.62, 0.98, -d.y)) + strip * 0.55;
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    float z2 = lift(p);
    vec2 e = vec2(0.6, 0.0);
    vec2 g = vec2(lift(p + e.xy) - lift(p - e.xy), lift(p + e.yx) - lift(p - e.yx)) / 1.2;
    float a = clamp(z2 / max(length(g), 1.0) + 0.5, 0.0, 1.0);
    if (a <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    vec3 n = normalize(vec3(-0.5 * g, sqrt(max(z2, 0.0)) + 0.02 * r));
    float nz = n.z;
    vec3 d = vec3(2.0 * nz * n.xy, 2.0 * nz * nz - 1.0);
    float fres = 0.05 + 0.95 * pow(1.0 - nz, 3.4);

    vec3 pn = normalize(vec3(0.26 + slosh.x, 0.70 + slosh.y, 0.52));
    float pool = pow(clamp(dot(n, pn), 0.0, 1.0), 3.0);
    float core = pow(clamp(dot(n, normalize(vec3(0.20 + slosh.x, 0.52 + slosh.y, 0.80))), 0.0, 1.0), 16.0);
    vec3 hue = mix(tint.rgb, tint2.rgb, clamp(0.5 + 0.5 * n.y + 0.2 * n.x, 0.0, 1.0));

    vec3 col = hue * hue * (0.10 + 0.22 * nz);
    col += mix(hue, vec3(1.0), 0.08) * pool * 0.85;
    col += mix(hue, vec3(1.0), 0.45) * core * 0.20;
    col += hue * pow(1.0 - nz, 2.0) * 0.75 * smoothstep(-0.9, 0.9, n.y + 0.3);
    col += vec3(1.0, 0.985, 0.97) * box(d) * (0.13 + 0.87 * fres);
    col += vec3(pow(clamp(dot(d, normalize(vec3(-0.35, -0.80, 0.48))), 0.0, 1.0), 110.0)) * 0.95;

    if (lamp.z > 0.003) {
        float face = clamp(dot(n.xy, lamp.xy), 0.0, 1.0);
        float back = pow(clamp(dot(n.xy, -lamp.xy), 0.0, 1.0), 2.0);
        col += lampTint.rgb * lamp.z * (pow(face, 2.5) * (1.0 - nz) * 1.5 + back * 0.40);
    }
    if (flash > 0.003) {
        float glow = nz * nz;
        col += mix(hue, vec3(1.0), 0.30 * glow) * flash * (0.18 + 0.75 * glow);
    }
    col = 1.0 - exp(-col * 1.25);
    float body = mix(0.86, 1.0, clamp(fres + flash, 0.0, 1.0)) * a;
    fragColor = vec4(min(col, vec3(1.0)) * a, max(body, max(col.r, max(col.g, col.b)) * a)) * qt_Opacity;
}
