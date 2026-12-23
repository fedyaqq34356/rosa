#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    float rad;
    float thick;
    float aim;
    float aimK;
    float prog;
    float busy;
    float gulp;
    vec4 tint;
    vec4 sun;
    vec4 sunTint;
};

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void main() {
    vec2 p = qt_TexCoord0 * size - size * 0.5;
    float r = length(p);
    vec2 d = p / max(r, 0.001);
    vec2 a = vec2(cos(aim), sin(aim));
    float toward = clamp(dot(d, a), 0.0, 1.0);
    float lean = pow(toward, 14.0) * aimK;

    // The rim is a round tube that swells towards the hand.
    float w = thick * (1.0 + 0.42 * lean) + 0.7 * sin(d.x * 3.0 + t * 0.7) * sin(d.y * 3.0 - t * 0.5);
    float R = rad + 4.0 * lean;
    float q = (r - R) / w;
    float tube = clamp((1.0 - abs(q)) * w, 0.0, 1.0);
    float h = sqrt(max(1.0 - q * q, 0.0));
    vec3 n = normalize(vec3(d * q, h + 0.02));
    vec3 v = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
    float fres = 0.05 + 0.95 * pow(1.0 - n.z, 3.0);
    float box = smoothstep(0.50, 0.92, dot(v, normalize(sun.xyz + vec3(0.0, -0.05, -0.05))));
    float low = smoothstep(0.35, 0.95, v.y);
    vec3 rim = sunTint.rgb * sun.w * (box * 0.85 + pow(clamp(dot(v, sun.xyz), 0.0, 1.0), 80.0) * 0.6) * (0.25 + fres);
    rim += tint.rgb * low * 0.22 * fres;
    rim += tint.rgb * lean * (0.20 + 0.75 * fres);

    // How much of the work is done runs round inside the glass from the top.
    float turn = fract(atan(d.x, -d.y) / 6.2831853 + 1.0);
    float done = smoothstep(prog + 0.004, prog - 0.012, turn) * step(0.001, prog);
    float vein = exp(-q * q * 7.0);
    float head = exp(-pow((turn - prog) * 40.0, 2.0)) * step(0.001, prog);
    rim += mix(tint.rgb, vec3(1.0), 0.35 + 0.5 * head) * vein * (done * 0.85 + head * 0.6) * busy;

    // Inside it is black. Only thin light is pulled towards the middle.
    float in01 = clamp(r / max(R - w, 1.0), 0.0, 1.0);
    float swirl = t * (0.35 + 0.9 * busy) + 2.6 * log(max(in01, 0.06));
    vec2 s = vec2(cos(swirl), sin(swirl));
    vec2 z = vec2(d.x * s.x - d.y * s.y, d.x * s.y + d.y * s.x);
    float mist = noise(z * 2.3 + vec2(in01 * 3.0, -t * 0.2)) * noise(z * 5.0 - vec2(t * 0.12, in01 * 6.0));
    float well = smoothstep(0.30, 0.98, in01);
    vec3 deep = tint.rgb * mist * well * well * (0.42 + 0.9 * busy + 1.2 * gulp);
    deep += mix(tint.rgb, sunTint.rgb, 0.4) * exp(-pow((in01 - 1.0) * 9.0, 2.0)) * (0.16 + 0.25 * lean + 0.5 * gulp);
    float ring = in01 - (1.0 - gulp);
    deep += tint.rgb * exp(-ring * ring * 90.0) * gulp * (1.0 - gulp) * 2.4;
    float inside = smoothstep(1.0, -1.0, r - R);

    float haze = exp(-max(r - R - w, 0.0) / 9.0) * smoothstep(-1.0, 1.0, r - R - w);
    vec3 col = mix(deep, rim, tube);
    col = 1.0 - exp(-col * 1.25);
    col += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
    float cover = max(inside, tube);
    float shade = haze * 0.30;
    vec3 glow = tint.rgb * haze * (0.05 + 0.20 * lean + 0.10 * busy);
    fragColor = vec4(max(col, 0.0) * cover + glow * (1.0 - cover), cover + shade * (1.0 - cover)) * qt_Opacity;
}
