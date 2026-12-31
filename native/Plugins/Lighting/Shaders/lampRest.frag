#version 450
#extension GL_GOOGLE_include_directive : require
#include "lot.glsl"

// Keeps the total light of the lamps after the four in slotMap, without Sims: x lamps, y fires at steady flicker, and in
// z and w which of the next 30 lamps get past walls and floors to this pixel.
layout(set = 2, binding = 0) uniform sampler2D depthMap;
layout(set = 2, binding = 1) uniform sampler2D groundMap;
layout(set = 2, binding = 2) uniform sampler2D heightMap;
layout(set = 2, binding = 3) uniform sampler2D indoorMap;
layout(set = 2, binding = 4) uniform sampler2D contactMap;
layout(set = 2, binding = 5) uniform sampler2D seasonalSurface;
layout(set = 2, binding = 6) uniform sampler2D overheadMap;
layout(set = 2, binding = 7) uniform sampler2D worldDepthMap;
layout(set = 2, binding = 8) uniform sampler2D voxelMap;
layout(set = 2, binding = 9) uniform sampler2D simMaskMap;
layout(set = 2, binding = 10) uniform sampler2D builtSurfaceMap;
layout(set = 2, binding = 11) uniform sampler2D keyMap;
layout(set = 2, binding = 12) uniform sampler2D slotMap;
layout(location = 0) out vec4 rest;
#define AMBIENT_PASS
#define LAMP_STATIC_PASS
#include "ambientUniforms.glsl"
#include "lotSurface.glsl"
#include "architecture.glsl"
#include "ambientCommon.glsl"
#include "lampShadow.glsl"
#include "lampShade.glsl"

#define KEY_LIFT_MAP seasonalSurface
#define KEY_MAP keyMap
#include "surfaceKey.glsl"

void noSurface() {
    rest = vec4(0.0, 0.0, lampBitsToHalf(0u), lampBitsToHalf(0u));
}

void main() {
    if (surfaceKept(ivec2(gl_FragCoord.xy))) discard;
    noSurface();
    float fourth = texelFetch(slotMap, ivec2(gl_FragCoord.xy), 0).w;
    if (fourth < 0.0) return;
#include "ambientSurface.glsl"

#include "lampNormal.glsl"

    int first = int(fourth * 0.0625) + 1;
    uvec2 seen = uvec2(0u);
    vec2 total = vec2(0.0);
    uvec2 candidates = lampsAt(pixel);
    while ((candidates.x | candidates.y) != 0u) {
        int index = nextLamp(candidates);
        if (index < first) continue;
        LampShade s = shadeLamp(index, pLamp, lampNormal, true);
        if (s.raw < 0.0012) continue;
        vec3 lampLot = lotPoint(s.lamp.xy, s.lamp.z, false, ambient.frame.xy);
        if ((roofCalm > 0.20 || (inside < 0.25 && hereSurf.z > lampLot.z + 1.0)) && indoors(lampLot) > 0.25) continue;
        float sameSide = lampFloorVis(hereSurf, lampLot, onFlatFloor);
        if (sameSide <= 0.01) continue;
        sameSide *= lampWallVis(hereSurf, lampLot, onFlatFloor, horizN);
        if (sameSide <= 0.01) continue;
        float contrib = s.raw * sameSide;
        if (contrib < 0.0012) continue;
        int bit = index - first;
        if (bit < 30 && sameSide > 0.5) {
            uint flag = 1u << (bit % 15);
            if (bit < 15) seen.x |= flag;
            else seen.y |= flag;
        }
        float part = contrib * smoothstep(0.0012, 0.0035, contrib)
            * lampMarch(hereSurf, vec3(0.0), lampLot, onFlatFloor, isVertical, nUp, mix(horizN, vec2(0.0), onDynamicSim), s.isFire, onDynamicSim);
        total += s.isFire ? vec2(0.0, part) : vec2(part, 0.0);
    }
    rest = vec4(total, lampBitsToHalf(seen.x), lampBitsToHalf(seen.y));
}
