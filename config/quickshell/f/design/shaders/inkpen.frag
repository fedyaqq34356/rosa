#version 440
// One letter under the pen. Out: alpha = still unwritten, red = how wet the ink is.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float go;
    float age;
    float dur;
    float plain;
    vec4 cell;
};
layout(binding = 1) uniform sampler2D atlas;

void main() {
    vec2 m = texture(atlas, cell.xy + qt_TexCoord0 * cell.zw).rg;
    float at = mix(m.r, qt_TexCoord0.x, plain);
    float own = mix(m.g, 1.0, plain);
    float soft = 0.035;
    float done = smoothstep(0.0, soft, go * (1.0 + soft) - at);
    float since = age + max(0.0, go - at) * dur;
    float wet = own * done * exp(-since * since * 9.0);
    fragColor = vec4(wet, 0.0, 0.0, own * (1.0 - done));
}
