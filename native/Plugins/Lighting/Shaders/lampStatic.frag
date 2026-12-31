#version 450
#extension GL_GOOGLE_include_directive : require
#include "lot.glsl"

// Keeps up to four lamps per pixel, in lamp order. slots: lamp index * 16 + how much gets past walls and floors
// (1..31 half steps), or -1. shades: the same light after furniture. lampLight.frag adds the Sims, and lampRest.frag
// keeps the lamps after the fourth.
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
layout(location = 0) out vec4 slots;
layout(location = 1) out vec4 shades;
#define AMBIENT_PASS
#define LAMP_STATIC_PASS
#include "ambientUniforms.glsl"
#include "lotSurface.glsl"
#include "architecture.glsl"
#include "ambientCommon.glsl"
#include "lampShadow.glsl"

#define KEY_LIFT_MAP seasonalSurface
#define KEY_MAP keyMap
#include "surfaceKey.glsl"

void noSurface() {
    slots = vec4(-1.0);
    shades = vec4(0.0);
}

void main() {
    if (surfaceKept(ivec2(gl_FragCoord.xy))) discard;
    noSurface();
#include "ambientSurface.glsl"

    vec3 pLamp = vec3(p.xy, (here.x + here.y + 0.8 * here.z) * DEPTH_UNIT);
    int count = 0;
    uvec2 candidates = lampsAt(pixel);
    while ((candidates.x | candidates.y) != 0u && count < 4) {
        int index = nextLamp(candidates);
        vec4 lamp = ambient.lamps[index];
        bool isFire = lamp.w < 0.0;
        if (distance(vec3(lamp.xy, lamp.z * DEPTH_UNIT), pLamp) >= ambient.lamp.y * (isFire ? 1.50 : 1.35)) continue;
        vec3 lampLot = lotPoint(lamp.xy, lamp.z, false, ambient.frame.xy);
        if ((roofCalm > 0.20 || (inside < 0.25 && hereSurf.z > lampLot.z + 1.0)) && indoors(lampLot) > 0.25) continue;
        float sameSide = lampFloorVis(hereSurf, lampLot, onFlatFloor);
        if (sameSide <= 0.01) continue;
        sameSide *= lampWallVis(hereSurf, lampLot, onFlatFloor, horizN);
        if (sameSide <= 0.01) continue;
        // Direct3D 11 rejects writing a vector component by index inside this loop.
        bvec4 lane = equal(ivec4(0, 1, 2, 3), ivec4(count));
        slots = mix(slots, vec4(float(index) * 16.0 + 0.5 * max(1.0, floor(sameSide * 31.0 + 0.5))), lane);
        float shade = sameSide * lampMarch(hereSurf, vec3(0.0), lampLot, onFlatFloor, isVertical, nUp, mix(horizN, vec2(0.0), onDynamicSim), isFire, onDynamicSim);
        shades = mix(shades, vec4(shade), lane);
        count++;
    }
    shades = bytesToTarget(shades);
}
