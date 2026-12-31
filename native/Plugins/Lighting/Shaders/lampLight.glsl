// light: lamp light, and how near the pixel is to a bulb. layers: the scene's colour (negative where there is
// none), then half the object AO plus the fire brightness in whole sixteenths. They travel here because ambient.frag
// already uses all 16 samplers.
layout(location = 0) out vec4 light;
layout(location = 1) out vec4 layers;
#include "ambientUniforms.glsl"
#include "lotSurface.glsl"
#include "architecture.glsl"
#include "ambientCommon.glsl"
#include "lampShadow.glsl"
#include "lampShade.glsl"
#include "keptBytes.glsl"

vec3 lampLight = vec3(0.0);
vec3 fireLight = vec3(0.0);
vec3 roomGlow = vec3(0.0);
float maxNearBulb = 0.0;

void noSurface() {}

#ifdef LAMP_KEPT_PASS
// side: how much gets past walls and floors. kept: what furniture leaves of that.
void addLamp(int index, float side, float kept, vec2 pixel, vec3 hereSurf, vec3 snowOffset, vec3 pLamp, vec3 lampNormal, vec2 horizN, float onFlatFloor, float isVertical, float nUp, float onDynamicSim, float roofCalm, float inside) {
#else
void addLamp(int index, vec2 pixel, vec3 hereSurf, vec3 snowOffset, vec3 pLamp, vec3 lampNormal, vec2 horizN, float onFlatFloor, float isVertical, float nUp, float onDynamicSim, float roofCalm, float inside) {
#endif
    LampShade s = shadeLamp(index, pLamp, lampNormal, false);
    if (s.raw < 0.0012) return;
    if (ambient.extent.z < 0.5) {
        float fireGainEst = ambient.lamp.z * mix(2.35, 1.15, smoothstep(0.35, 1.35, ambient.lamp.z));
        if (s.raw * (s.isFire ? fireGainEst : ambient.lamp.z) < 0.0005) return;
    }
    vec3 lampLot = vec3(0.0);
    if (ambient.sunLot.w > 0.0) lampLot = lotPoint(s.lamp.xy, s.lamp.z, false, ambient.frame.xy);
#ifndef LAMP_KEPT_PASS
    float side = 1.0;
    if (ambient.sunLot.w > 0.0) {
        if ((roofCalm > 0.20 || (inside < 0.25 && hereSurf.z > lampLot.z + 1.0)) && indoors(lampLot) > 0.25) return;
        side = lampFloorVis(hereSurf, lampLot, onFlatFloor);
        if (side <= 0.01) return;
        side *= lampWallVis(hereSurf, lampLot, onFlatFloor, horizN);
        if (side <= 0.01) return;
    }
#endif
    float contrib = s.raw * side;
    roomGlow += (s.isFire ? FIRE_COLOR : LAMP_COLOR) * (abs(s.lamp.w) * s.win * s.win * side * smoothstep(0.0012, 0.0080, contrib));
    if (contrib < 0.0012) return;
    float fade = smoothstep(0.0012, 0.0035, contrib);
    maxNearBulb = max(maxNearBulb, s.nearBulb * clamp(abs(s.lamp.w) * s.falloff * fade * side, 0.0, 1.0));
    vec2 clearN = mix(horizN, vec2(0.0), onDynamicSim);
#ifdef LAMP_KEPT_PASS
    float open = kept;
    if (kept > 0.004) {
        float sims = lampSimVis(hereSurf, snowOffset, lampLot, onFlatFloor, isVertical, nUp, clearN, s.isFire, onDynamicSim);
        if (sims < 1.0) open = min(kept, sims * side);
    }
#else
    float open = side * lampMarch(hereSurf, snowOffset, lampLot, onFlatFloor, isVertical, nUp, clearN, s.isFire, onDynamicSim);
#endif
    vec3 colour = lampTint(s) * (s.raw * fade * open);
    if (s.isFire) fireLight += colour;
    else lampLight += colour;
}

#ifdef LAMP_KEPT_PASS
// The lamps after the fourth come as one kept total each for lamps and fires. Their colour, flicker and Sim shadows are
// averaged over the ones that reach this pixel, weighted by brightness.
void addRest(vec4 rest, int first, vec2 pixel, vec3 hereSurf, vec3 snowOffset, vec3 pLamp, vec3 lampNormal, vec2 horizN, float onFlatFloor, float isVertical, float nUp, float onDynamicSim, float roofCalm, float inside) {
    uvec2 seen = uvec2(lampBitsFromHalf(rest.z), lampBitsFromHalf(rest.w));
    vec2 clearN = mix(horizN, vec2(0.0), onDynamicSim);
    vec4 lampSum = vec4(0.0);
    vec4 fireSum = vec4(0.0);
    uvec2 candidates = lampsAt(pixel);
    while ((candidates.x | candidates.y) != 0u) {
        int index = nextLamp(candidates);
        int bit = index - first;
        if (bit < 0) continue;
        if (bit < 30 && (seen[bit / 15] & (1u << (bit % 15))) == 0u) continue;
        LampShade s = shadeLamp(index, pLamp, lampNormal, false);
        if (s.raw < 0.0012) continue;
        roomGlow += (s.isFire ? FIRE_COLOR : LAMP_COLOR) * (abs(s.lamp.w) * s.win * s.win * smoothstep(0.0012, 0.0080, s.raw));
        float fade = smoothstep(0.0012, 0.0035, s.raw);
        maxNearBulb = max(maxNearBulb, s.nearBulb * clamp(abs(s.lamp.w) * s.falloff * fade, 0.0, 1.0));
        float weight = s.raw * fade;
        vec3 lampLot = ambient.sunLot.w > 0.0 ? lotPoint(s.lamp.xy, s.lamp.z, false, ambient.frame.xy) : vec3(0.0);
        float sims = lampSimVis(hereSurf, snowOffset, lampLot, onFlatFloor, isVertical, nUp, clearN, s.isFire, onDynamicSim);
        vec4 part = vec4(lampTint(s) * (weight * sims), weight);
        if (s.isFire) fireSum += part;
        else lampSum += part;
    }
    lampLight += rest.x * (lampSum.w > 0.0 ? lampSum.rgb / lampSum.w : LAMP_COLOR);
    fireLight += rest.y * (fireSum.w > 0.0 ? fireSum.rgb / fireSum.w : FIRE_COLOR);
}
#endif

void main() {
    ivec2 texel = ivec2(gl_FragCoord.xy);
    light = vec4(0.0);
    layers = vec4(-1.0, 0.0, 0.0, 0.0);
    vec2 at = termPixel(vec2(texel), ambient.extent.w > 0.5 ? ambient.extent.w : 1.0);
    vec4 scene = texelFetch(sceneColorMap, clamp(ivec2(floor(at)), ivec2(0), max(ivec2(ambient.extent.xy) - 1, ivec2(0))), 0);
    if (scene.a > 0.02) layers.rgb = scene.rgb;
    layers.a = textureSize(objectAoMap, 0).x > 1 ? 0.5 * texelFetch(objectAoMap, texel, 0).r : 0.5;
    if (ambient.lamp.x < 0.5 || ambient.lamp.z <= 0.001) return;
#ifdef LAMP_KEPT_PASS
    vec4 slots = texelFetch(slotMap, texel, 0);
    if (slots.x < 0.0) return;
#endif
#include "ambientSurface.glsl"

#include "lampNormal.glsl"

#ifdef LAMP_KEPT_PASS
    vec4 shades = bytesFromTarget(texelFetch(shadeMap, texel, 0));
    int last = -1;
    for (int i = 0; i < 4 && slots[i] >= 0.0; i++) {
        last = int(slots[i] * 0.0625);
        addLamp(last, (slots[i] - 16.0 * float(last)) * (2.0 / 31.0), shades[i], pixel, hereSurf, snowOffset, pLamp, lampNormal, horizN, onFlatFloor, isVertical, nUp, onDynamicSim, roofCalm, inside);
    }
    if (slots.w >= 0.0 && textureSize(restMap, 0).x > 1) {
        addRest(texelFetch(restMap, texel, 0), last + 1, pixel, hereSurf, snowOffset, pLamp, lampNormal, horizN, onFlatFloor, isVertical, nUp, onDynamicSim, roofCalm, inside);
    }
#else
    uvec2 candidates = lampsAt(pixel);
    while ((candidates.x | candidates.y) != 0u) addLamp(nextLamp(candidates), pixel, hereSurf, snowOffset, pLamp, lampNormal, horizN, onFlatFloor, isVertical, nUp, onDynamicSim, roofCalm, inside);
#endif

    float nightFactor = clamp(ambient.weather.w, 0.0, 1.0);
    float fireBoost = mix(2.35, 1.15, smoothstep(0.35, 1.35, ambient.lamp.z));
    vec3 lamps = snowLampLight(ambient.lamp.z * lampLight, -lift.z);
    vec3 fires = ambient.lamp.z * fireBoost * fireLight;
    float firePeak = max(fires.r, max(fires.g, fires.b));
    if (firePeak > 1.35) {
        float compressed = 1.35 + (firePeak - 1.35) / (1.0 + (firePeak - 1.35) * 1.6);
        fires *= compressed / firePeak;
    }
    roomGlow *= ambient.lamp.z * LAMP_ROOM_GLOW * inside / (1.0 + 0.6 * max(0.0, roomGlow.r - 1.0));
    vec3 lamplight = lamps + roomGlow;
    lamplight *= mix(vec3(1.0), vec3(1.19, 1.04, 0.86), inside * nightFactor);
    light = vec4(lamplight + fires, maxNearBulb);
    layers.a += floor(dot(fires, LUMA) * 16.0 + 0.5);
}
