#version 450
#extension GL_GOOGLE_include_directive : require
#include "lot.glsl"

layout(set = 2, binding = 0) uniform sampler2D depthMap;
layout(set = 2, binding = 1) uniform sampler2D groundMap;
layout(set = 2, binding = 2) uniform sampler2D heightMap;
layout(set = 2, binding = 3) uniform sampler2D indoorMap;
layout(set = 2, binding = 4) uniform sampler2D restMap;
layout(set = 2, binding = 5) uniform sampler2D seasonalSurface;
layout(set = 2, binding = 6) uniform sampler2D overheadMap;
layout(set = 2, binding = 7) uniform sampler2D worldDepthMap;
layout(set = 2, binding = 8) uniform sampler2D worldBackDepthMap;
layout(set = 2, binding = 9) uniform sampler2D voxelMap;
layout(set = 2, binding = 10) uniform sampler2D simMaskMap;
layout(set = 2, binding = 11) uniform sampler2D slotMap;
layout(set = 2, binding = 12) uniform sampler2D shadeMap;
layout(set = 2, binding = 13) uniform sampler2D sceneColorMap;
layout(set = 2, binding = 14) uniform sampler2D objectAoMap;
layout(set = 2, binding = 15) uniform sampler2D builtSurfaceMap;
#define AMBIENT_PASS
#define LAMP_LIGHT_PASS
#define LAMP_KEPT_PASS
#include "lampLight.glsl"
