#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 spot;
    float radius;
    float power;
    float dark;
    float grain;
    float t;
    float open;
};
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
void main() {
    vec2 px = qt_TexCoord0 * size;
    vec2 d = (px - spot) / radius;
    float a = atan(d.y, d.x);
    float r = length(d) * (1.0 + 0.018 * sin(a * 3.0 + 0.7) + 0.011 * sin(a * 7.0 + 2.1));
    float core = exp(-r * r * 2.6);
    float disc = 1.0 - smoothstep(0.62, 1.04, r);
    float ring = 0.10 * exp(-pow((r - 0.70) / 0.09, 2.0));
    float spill = 0.10 * exp(-r * 1.25);
    float beam = clamp(0.62 * disc + 0.42 * core + ring + spill, 0.0, 1.0);
    float lit = beam * power;
    // веки: линза от центра экрана, раскрывается во весь кадр
    vec2 e = (px - size * 0.5) / size.x;
    float w = 0.10 + 0.95 * smoothstep(0.0, 0.75, open);
    float h = 0.62 * open * open;
    float lid = h * (1.0 - (e.x * e.x) / (w * w)) - abs(e.y);
    float soft = 0.012 + 0.10 * open;
    float eye = open <= 0.0 ? 0.0 : max(smoothstep(-soft * 0.4, soft, lid), smoothstep(0.82, 1.0, open));
    float cover = dark * (1.0 - lit) * (1.0 - eye);
    vec3 warm = vec3(1.0, 0.86, 0.64) * lit * 0.055 * dark * (1.0 - eye);
    float n = hash(floor(px) + floor(t * 24.0) * vec2(17.0, 59.0)) - 0.5;
    vec3 c = warm + max(0.0, 0.007 + n * 0.032) * grain * cover;
    fragColor = vec4(min(c, vec3(cover + lit * 0.055 * dark)), cover) * qt_Opacity;
}
