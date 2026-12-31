#version 450
#extension GL_GOOGLE_include_directive : require

layout(set = 2, binding = 0) uniform sampler2D depthMap;
layout(set = 2, binding = 1) uniform sampler2D simMaskMap;
layout(set = 2, binding = 2) uniform sampler2D liftMap;
layout(location = 0) out vec4 color;
#include "ambientUniforms.glsl"
#define KEY_LIFT_MAP liftMap
#include "surfaceKey.glsl"

void main() {
    color = bytesToTarget(surfaceKeyAt(ivec2(gl_FragCoord.xy), ambient.extent.w > 0.5 ? ambient.extent.w : 1.0));
}
