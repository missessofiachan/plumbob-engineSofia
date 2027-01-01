#version 450
#extension GL_GOOGLE_include_directive : require

layout(set = 2, binding = 0) uniform sampler2D previousLightMap;
layout(set = 2, binding = 1) uniform sampler2D previousTermMap;
layout(set = 2, binding = 2) uniform sampler2D depthMap;
layout(set = 2, binding = 3) uniform sampler2D groundMap;
layout(set = 2, binding = 4) uniform sampler2D builtSurfaceMap;
#include "ambientUniforms.glsl"
#include "surfaceInterior.glsl"
layout(location = 0) out vec4 color;

void main() {
    float s = ambient.extent.w > 0.5 ? ambient.extent.w : 1.0;
    vec2 limit = max(ambient.extent.xy - 1.0, vec2(0.0));
    vec2 pixel = clamp(floor(termPixel(floor(gl_FragCoord.xy), s)), vec2(0.0), limit);
    vec2 scene = (pixel + 0.5 + surfaceInterior(ivec2(pixel), ivec2(limit)) - ambient.view.xy) / ambient.view.z;
    vec2 previous = clamp(scene * ambient.previousView.z + ambient.previousView.xy, vec2(0.5), limit + 0.5);
    color = vec4(texelFetch(previousLightMap, ivec2(previous), 0).rgb, textureLod(previousTermMap, previous / ambient.extent.xy, 0.0).a);
}
