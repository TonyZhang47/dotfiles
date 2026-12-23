#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    vec2 center;
    vec2 screenPos;
    vec2 screenSize;
    vec2 itemSize;
};

layout(binding = 1) uniform sampler2D wall;

void main()
{
    vec2 local = qt_TexCoord0 * itemSize;
    float dist = length(local - center);
    float cover = smoothstep(radius - 1.15, radius + 0.35, dist);
    vec2 uv = (screenPos + local) / max(screenSize, vec2(1.0));
    vec4 pixel = texture(wall, uv);
    fragColor = vec4(pixel.rgb, pixel.a) * cover * qt_Opacity;
}
