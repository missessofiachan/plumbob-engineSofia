#version 450
#extension GL_GOOGLE_include_directive : require

layout(set = 2, binding = 0) uniform sampler2D previousLightMap;
layout(set = 2, binding = 1) uniform sampler2D previousTermMap;
#include "ambientUniforms.glsl"
layout(location = 0) out vec4 color;

void main() {
    float s = ambient.extent.w > 0.5 ? ambient.extent.w : 1.0;
    vec2 limit = max(ambient.extent.xy - 1.0, vec2(0.0));
    vec2 pixel = clamp(floor(termPixel(floor(gl_FragCoord.xy), s)), vec2(0.0), limit) + 0.5;
    vec2 scene = (pixel - ambient.view.xy) / ambient.view.z;
    vec2 previous = clamp(scene * ambient.previousView.z + ambient.previousView.xy, vec2(0.5), limit + 0.5);
    color = vec4(texelFetch(previousLightMap, ivec2(previous), 0).rgb, textureLod(previousTermMap, previous / ambient.extent.xy, 0.0).a);
}
