#version 450
#extension GL_GOOGLE_include_directive : require
#include "lot.glsl"

// Depth-sprite ambient occlusion and sun shadows. The lot camera is an orthographic 30° projection, so the depth buffer
// gives each pixel's exact position: scene pixels across and down, and the distance toward the camera from the depth
// key (depth = 0.9 - 0.003 (x + y + 0.8 altitude), one x + y step being 32 cos 30° scene pixels along the view axis).
// Level-1 floors and terrain draw without depth, so where the lot's depth is clear the terrain's own depth (drawn to a
// second target) is used, and where both are clear lies the backdrop around the lot. From those positions the pass
// takes a horizon-based occlusion over a few screen slices (GTAO with a constant view vector) and contact shadows on the
// ground. Sun shadows are cast in the lot itself: each pixel's point on the lot (lot.glsl) marches toward the sun across
// the lot's height map, which heightScatter.vert fills from the same depth. The product is multiplied into the lot's
// colour. Lit lamps add warm light pools, each with its own soft shadow, so the term runs from 0 to 2 and is written at
// half scale for the blur pass's double-modulate blend.
layout(set = 2, binding = 0) uniform sampler2D depthMap;
layout(set = 2, binding = 1) uniform sampler2D groundMap;
layout(set = 2, binding = 2) uniform sampler2D heightMap;
layout(set = 2, binding = 3) uniform sampler2D indoorMap;
layout(set = 2, binding = 4) uniform sampler2D contactMap;
layout(set = 2, binding = 6) uniform sampler2D overheadMap;
layout(set = 2, binding = 5) uniform sampler2D seasonalSurface;
layout(set = 2, binding = 7) uniform sampler2D worldDepthMap;
layout(set = 2, binding = 8) uniform sampler2D worldBackDepthMap;
layout(set = 2, binding = 9) uniform sampler2D voxelMap;
layout(set = 2, binding = 10) uniform sampler2D simMaskMap;
layout(set = 2, binding = 11) uniform sampler2D layerMap;
layout(set = 2, binding = 12) uniform sampler2D bounceMap;
layout(set = 2, binding = 13) uniform sampler2D sunShadowMap;
layout(set = 2, binding = 14) uniform sampler2D lampLightMap;
layout(set = 2, binding = 15) uniform sampler2D builtSurfaceMap;
#define AMBIENT_PASS
#include "ambientUniforms.glsl"
layout(location = 0) out vec4 color;
#include "lotSurface.glsl"
#include "architecture.glsl"

#include "ambientCommon.glsl"
#include "air.glsl"
#include "windowLight.glsl"

void noSurface() { color = vec4(0.5, 0.5, 0.5, 1.0); }

// Planar roof classifier for rain darkening & sheen: matches continuous pitched or flat roof slopes
// above Story 1 while strictly rejecting indoor-poking roof geometry, walls, windows, and covered fixtures.
bool isRainRoofPixel(vec2 pixel, vec3 p0, vec3 here, vec3 nSurf) {
    float roofBase = terrainBaseAt(here.xy, here.z);
    if (here.z - roofBase <= STORY_HEIGHT + 0.05) return false;
    const vec3 ROOF_UP = vec3(0.0, -0.8660254, 0.5);
    float surfFacing = dot(nSurf, ROOF_UP);
    if (surfFacing <= 0.24) return false;
    if (architecturalExposure(here + vec3(0.0, 0.0, 0.45)) <= 0.5) return false;

    vec2 maxPx = ambient.extent.xy - 0.5;
    float rP = max(2.0, 6.5 * ambient.view.z);
    float wP = max(0.8, 1.5 * ambient.view.z);
    for (int i = 0; i < 12; i++) {
        vec2 dir;
        if (i < 8) {
            float a = float(i) * 0.7853982;
            dir = vec2(cos(a), sin(a));
        } else {
            float sx = (i == 8 || i == 9) ? 0.8944272 : -0.8944272;
            float sy = (i == 8 || i == 10) ? 0.4472136 : -0.4472136;
            dir = vec2(sx, sy);
        }
        vec2 perp = vec2(-dir.y, dir.x);
        vec2 pML = clamp(pixel + dir * (0.5 * rP) + perp * (0.5 * wP), vec2(0.5), maxPx);
        vec2 pMR = clamp(pixel + dir * (0.5 * rP) - perp * (0.5 * wP), vec2(0.5), maxPx);
        vec2 pT  = clamp(pixel + dir * rP,                             vec2(0.5), maxPx);
        vec2 pL  = clamp(pixel + dir * rP + perp * wP,                 vec2(0.5), maxPx);
        vec2 pR  = clamp(pixel + dir * rP - perp * wP,                 vec2(0.5), maxPx);
        if (length(pT - pixel) < 0.70 * rP || length(pL - pR) < 0.75 * wP) continue;
        vec4 qML = positionAt(pML);
        vec4 qMR = positionAt(pMR);
        vec4 qT  = positionAt(pT);
        vec4 qL  = positionAt(pL);
        vec4 qR  = positionAt(pR);
        if (qML.w < 0.25 && abs(qML.z - p0.z) < 14.0 &&
            qMR.w < 0.25 && abs(qMR.z - p0.z) < 14.0 &&
            qT.w  < 0.25 && abs(qT.z  - p0.z) < 22.0 &&
            qL.w  < 0.25 && abs(qL.z  - p0.z) < 22.0 &&
            qR.w  < 0.25 && abs(qR.z  - p0.z) < 22.0 &&
            abs(qL.z - qR.z) < 7.5) {
            vec3 cr = cross(qL.xyz - p0, qR.xyz - p0);
            float crLen = length(cr);
            if (crLen > 1.0) {
                vec3 nW = cr / crLen;
                if (nW.z < 0.0) nW = -nW;
                float wFacing = dot(nW, ROOF_UP);
                if (wFacing > 0.32 && wFacing < 0.90 && nW.z > 0.35 && abs(nW.x) > 0.15) {
                    float errML = abs(dot(qML.xyz - p0, nW)) / nW.z;
                    float errMR = abs(dot(qMR.xyz - p0, nW)) / nW.z;
                    float errT  = abs(dot(qT.xyz  - p0, nW)) / nW.z;
                    if (errML < 0.55 && errMR < 0.55 && errT < 0.55) return true;
                }
            }
        }
    }
    if (surfFacing >= 0.91) {
        float rF = max(6.0, 22.0 * ambient.view.z);
        float wF = max(3.0, 10.0 * ambient.view.z);
        for (int i = 0; i < 8; i++) {
            float a = float(i) * 0.7853982;
            vec2 dir = vec2(cos(a), sin(a));
            vec2 perp = vec2(-dir.y, dir.x);
            vec2 pML = pixel + dir * (0.5 * rF) + perp * (0.5 * wF);
            vec2 pMR = pixel + dir * (0.5 * rF) - perp * (0.5 * wF);
            vec2 pT  = pixel + dir * rF;
            vec2 pL  = pixel + dir * rF + perp * wF;
            vec2 pR  = pixel + dir * rF - perp * wF;
            if (any(lessThan(pML, vec2(0.5))) || any(greaterThan(pML, maxPx)) ||
                any(lessThan(pMR, vec2(0.5))) || any(greaterThan(pMR, maxPx)) ||
                any(lessThan(pT,  vec2(0.5))) || any(greaterThan(pT,  maxPx)) ||
                any(lessThan(pL,  vec2(0.5))) || any(greaterThan(pL,  maxPx)) ||
                any(lessThan(pR,  vec2(0.5))) || any(greaterThan(pR,  maxPx))) continue;
            vec4 qML = positionAt(pML);
            vec4 qMR = positionAt(pMR);
            vec4 qT  = positionAt(pT);
            vec4 qL  = positionAt(pL);
            vec4 qR  = positionAt(pR);
            if (qML.w < 0.25 && abs(qML.z - p0.z) < 28.0 &&
                qMR.w < 0.25 && abs(qMR.z - p0.z) < 28.0 &&
                qT.w  < 0.25 && abs(qT.z  - p0.z) < 48.0 &&
                qL.w  < 0.25 && abs(qL.z  - p0.z) < 48.0 &&
                qR.w  < 0.25 && abs(qR.z  - p0.z) < 48.0 &&
                abs(qL.z - qR.z) < 20.0) {
                vec3 cr = cross(qL.xyz - p0, qR.xyz - p0);
                float crLen = length(cr);
                if (crLen > 1.0) {
                    vec3 nW = cr / crLen;
                    if (nW.z < 0.0) nW = -nW;
                    float wFacing = dot(nW, ROOF_UP);
                    if (wFacing >= 0.92 && nW.z > 0.35) {
                        float errML = abs(dot(qML.xyz - p0, nW)) / nW.z;
                        float errMR = abs(dot(qMR.xyz - p0, nW)) / nW.z;
                        float errT  = abs(dot(qT.xyz  - p0, nW)) / nW.z;
                        if (errML < 0.80 && errMR < 0.80 && errT < 0.80) return true;
                    }
                }
            }
        }
    }
    return false;
}

void dayPalette(float p, out vec3 sunCol, out vec3 shadeCol, out vec3 winCol) {
    float t1 = smoothstep(0.08, 0.26, p);
    float t2 = smoothstep(0.28, 0.48, p);
    float t3 = smoothstep(0.54, 0.76, p);
    float t4 = smoothstep(0.76, 0.93, p);

    sunCol = mix(vec3(1.26, 0.93, 0.74), vec3(0.94, 1.01, 1.08), t1);
    sunCol = mix(sunCol, vec3(1.02, 1.01, 0.96), t2);
    sunCol = mix(sunCol, vec3(1.14, 1.00, 0.81), t3);
    sunCol = mix(sunCol, vec3(1.30, 0.89, 0.56), t4);

    shadeCol = mix(vec3(0.75, 0.85, 1.25), vec3(0.80, 0.94, 1.22), t1);
    shadeCol = mix(shadeCol, vec3(0.84, 0.94, 1.18), t2);
    shadeCol = mix(shadeCol, vec3(0.79, 0.89, 1.21), t3);
    shadeCol = mix(shadeCol, vec3(0.72, 0.80, 1.26), t4);

    winCol = mix(vec3(1.18, 0.82, 0.58), vec3(0.96, 0.99, 1.04), t1);
    winCol = mix(winCol, vec3(1.02, 0.97, 0.88), t2);
    winCol = mix(winCol, vec3(1.10, 0.88, 0.60), t3);
    winCol = mix(winCol, vec3(1.20, 0.70, 0.36), t4);
}

#include "ambientOcclusion.glsl"

void main() {
#include "ambientSurface.glsl"

    vec4 layers = texelFetch(layerMap, ivec2(gl_FragCoord.xy), 0);

    float wallFloor = 0.0;
    if (onFlatFloor > 0.5 && worldSpaceAO && (ambient.params.y > 0.001 || (onSnow && ambient.contact.y > 0.0))) {
        wallFloor = floorWallAO(here);
        if (!onSnow && ambient.params.y > 0.001) {
            occlusion *= 1.0 - 0.42 * clamp(ambient.params.y, 0.0, 1.0) * clamp(wallFloor, 0.0, 1.35);
        }
    }
    float simContact = 0.0;
    float contact = 1.0;
    if (worldSpaceAO) {
        if ((centre.w > 0.25 || onSnow || onLevel2Floor > 0.5 || onRaisedFloor > 0.5) && (ambient.contact.y > 0.0 || (!onSnow && hasVoxels && ambient.params.y > 0.001))) {
            simContact = simFootAO(here - snowOffset);
            if (hasVoxels) {
                int levelRow = onLevel2Floor > 0.5 ? candUpperRow : 0;
                float voxelContact = 0.0;
                float voxelHemi = voxelGroundAO(here, simContact, levelRow, vSize, voxelContact);
                float borderDist = min(min(here.x, lotSz.x - here.x), min(here.y, lotSz.y - here.y));
                if (onLevel2Floor <= 0.5 && borderDist < 0.35) {
                    float wOff = 1.0 - smoothstep(-0.05, 0.35, borderDist);
                    float offContact = 0.0;
                    float offHemi = offLotGroundAO(here, scale, offContact);
                    voxelContact = max(voxelContact, offContact * wOff);
                    voxelHemi = max(voxelHemi, offHemi * wOff);
                }
                if (!onSnow && ambient.params.y > 0.001) {
                    float voxelVis = 1.0 - 0.90 * clamp(ambient.params.y, 0.0, 1.0) * voxelHemi;
                    occlusion = max(occlusion * voxelVis, 0.30);
                }
                if (ambient.contact.y > 0.0) {
                    float combinedContact = voxelContact;
                    if (onSnow) {
                        combinedContact = max(combinedContact, 0.55 * clamp(wallFloor, 0.0, 1.0));
                    }
                    contact = 1.0 - ambient.contact.y * clamp(combinedContact, 0.0, 1.0);
                }
            } else if (ambient.contact.y > 0.0) {
                const float FOOT_REACH = 0.22;
                float detail = ambient.frame.z;
                ivec2 footSize = textureSize(contactMap, 0);
                vec2 invFootSize = 1.0 / vec2(footSize);
                vec2 at = (here.xy + ambient.frame.w) * detail;
                float best = 0.0, sum = 0.0;
                ivec2 base = ivec2(floor(at - 1.5));
                for (int qy = 0; qy < 4; qy += 2) {
                    for (int qx = 0; qx < 4; qx += 2) {
                        ivec2 qb = base + ivec2(qx, qy);
                        if (qb.x + 1 < 0 || qb.y + 1 < 0 || qb.x >= footSize.x || qb.y >= footSize.y) continue;
                        vec4 g = textureGather(contactMap, (vec2(qb) + 1.0) * invFootSize);
                        if (min(min(g.x, g.y), min(g.z, g.w)) >= 1.0) continue;
                        for (int k = 0; k < 4; k++) {
                            float stored = k == 0 ? g.x : (k == 1 ? g.y : (k == 2 ? g.z : g.w));
                            if (stored >= 1.0) continue;
                            ivec2 qo = k == 0 ? ivec2(0, 1) : (k == 1 ? ivec2(1, 1) : (k == 2 ? ivec2(1, 0) : ivec2(0, 0)));
                            ivec2 texel = qb + qo;
                            if (any(lessThan(texel, ivec2(0))) || any(greaterThanEqual(texel, footSize))) continue;
                            float footZ = (0.5 - stored) * HEIGHT_RANGE;
                            if (abs(footZ - here.z) > 0.25) continue;
                            float near = max(0.0, 1.0 - length((vec2(texel) + 0.5 - at) / detail) / FOOT_REACH);
                            float w = pow(near, 1.35);
                            best = max(best, w);
                            sum += w;
                        }
                    }
                }
                float feet = max(clamp(0.82 * best + 0.035 * sum, 0.0, 1.0), simContact);
                vec2 gridSize = vec2(textureSize(heightMap, 0));
                vec2 hCenter = (here.xy + ambient.frame.w) * ambient.frame.z;
                float over = (0.5 - textureLod(heightMap, hCenter / gridSize, 0.0).r) * HEIGHT_RANGE - here.z;
                float under = smoothstep(0.2, 0.4, over) * (1.0 - smoothstep(2.0, 2.6, over));
                contact = 1.0 - ambient.contact.y * clamp(feet + 0.35 * under, 0.0, 1.0);
            }
        }
    } else if (onGround > 0.0 && ambient.contact.y > 0.0) {
        float contactRadius = ambient.contact.x;
        vec2 footHere = p.xy + vec2(0.0, riseHere);
        float covered = 0.0;
        for (int d = 0; d < CONTACT_DIRECTIONS; d++) {
            float phi = (float(d) + 0.5) * 2.0 * PI / float(CONTACT_DIRECTIONS);
            vec2 direction = vec2(cos(phi), sin(phi));
            float dirShift = 0.20 + 0.25 * float(d & 1);
            float best = 0.0;
            for (int i = 1; i <= CONTACT_STEPS; i++) {
                float t = (float(i) - dirShift) / float(CONTACT_STEPS);
                vec2 samplePixel = pixel + direction * contactRadius * t * scale;
                if (any(lessThan(samplePixel, vec2(0))) || samplePixel.x >= ambient.extent.x || samplePixel.y >= ambient.extent.y) break;
                vec4 q = positionAt(samplePixel);
                if (q.w > 0.75) continue;
                float rise = riseAt(samplePixel, q.z);
                float height = (rise - riseHere) / 0.8660254;
                float along = length((q.xy + vec2(0.0, rise) - footHere) * vec2(1.0, 2.0));
                if (height < 1.0 || along > contactRadius) continue;
                float near = 1.0 - along / contactRadius;
                best = max(best, height / (height + 0.5 * along + 2.0) * near);
            }
            covered += best;
        }
        contact = 1.0 - ambient.contact.y * onGround * clamp(covered / float(CONTACT_DIRECTIONS) * 4.0, 0.0, 1.0);
    }

    if (onDynamicSim > 0.01) {
        occlusion = mix(occlusion, 1.0 - (1.0 - occlusion) * 0.20, onDynamicSim);
    }

    float hereRelZ = hereSurf.z - terrainBaseAt(hereSurf.xy, hereSurf.z);
    float vertSkyLift = 1.0;
    if (isVertical > 0.01 && !onSnow && onDynamicSim < 0.5 && ambient.params.y > 0.001) {
        vec3 hereWall = (centre.w < 0.25 && !worldSpaceAO) ? lotPoint(p.xy, pSmooth.z / DEPTH_UNIT, false, ambient.frame.xy) : hereSurf;
        float wallRelZ = hereWall.z - terrainBaseAt(hereWall.xy, hereWall.z);
        float aoStr = clamp(ambient.params.y, 0.0, 1.0) * isVertical;
        float zWall = max(0.0, wallRelZ);
        float storyIdx = floor(max(0.0, wallRelZ + 0.05) / STORY_HEIGHT);
        float storyRelZ = max(0.0, wallRelZ - storyIdx * STORY_HEIGHT);
        float zNorm = zWall / STORY_HEIGHT;
        float ramp = zNorm / (0.70 + zNorm);
        float rawVertGrad = mix(0.54, 1.20, ramp);
        vertSkyLift = mix(1.0, rawVertGrad, aoStr);
        float groundCrease = exp(-zWall / 0.11) * (1.0 - smoothstep(0.26, 0.52, zWall));
        float upperFloorCrease = step(0.5, storyIdx) * inside * exp(-storyRelZ / 0.09) * (1.0 - smoothstep(0.20, 0.42, storyRelZ));
        float baseAO = 1.0 - aoStr * clamp(0.22 * groundCrease + 0.14 * upperFloorCrease, 0.0, 0.32);
        float cornerOcc = worldSpaceAO ? wallCornerAO(hereWall, horizN) : 0.0;
        if (worldSpaceAO && builtKind == 2)
            cornerOcc = max(cornerOcc, foundationFenceAO(here, horizN, hereWall.z - wallRelZ));
        float cornerAO = 1.0 - 0.34 * aoStr * cornerOcc;
        float wallFloorZ = (hereWall.z - wallRelZ) + storyIdx * STORY_HEIGHT;
        float staticWallOcc = (hasVoxels && worldSpaceAO)
            ? voxelWallAO(hereWall, horizN, wallFloorZ, vSize, vHalfH, vTopMarginHalf, vSliceMax, lotSz) * (1.0 - 0.72 * cornerOcc)
            : 0.0;
        float simWallOcc = worldSpaceAO ? simWallProximityAO(hereWall, horizN) * (1.0 - 0.65 * cornerOcc) : 0.0;
        float combinedWallOcc = max(staticWallOcc, simWallOcc);
        float vWallOcc = staticWallOcc + (combinedWallOcc - staticWallOcc) * 0.50;
        float vWallAO = 1.0 - 0.44 * aoStr * vWallOcc;
        occlusion = mix(occlusion, 1.0, 0.72 * isVertical * cornerOcc);
        occlusion = max(occlusion * baseAO * cornerAO * vWallAO, 0.22);
    }
    if (!onSnow && isObjectSprite > 0.01 && worldSpaceAO && ambient.params.y > 0.001) {
        float aoParam = clamp(ambient.params.y, 0.0, 1.0);
        float creviceOcc = (1.0 - 2.0 * fract(layers.a)) * isObjectSprite;
        vec2 fineScene = (pixel - ambient.view.xy) / max(scale, 0.25);
        vec3 hereObj = lotPoint(fineScene, pSmooth.z / DEPTH_UNIT, false, ambient.frame.xy);
        float hereObjRelZ = hereObj.z - terrainBaseAt(hereObj.xy, hereObj.z);

        float zProp = max(0.0, hereObjRelZ);
        float propNorm = zProp / STORY_HEIGHT;
        float propGrad = mix(0.94, 1.02, propNorm / (0.55 + propNorm));
        vertSkyLift *= mix(1.0, propGrad, aoParam * isObjectSprite);
        float storySpriteZ = max(0.0, hereObjRelZ - floor(max(0.0, hereObjRelZ + 0.05) / STORY_HEIGHT) * STORY_HEIGHT);
        int spriteRow = clamp(int(floor((hereObjRelZ + 0.15) / STORY_HEIGHT)), 0, storiesCount - 1);
        float worldSpriteOcc = 0.0;
        if (storySpriteZ < 0.28) {
            float selfBase = 0.60;
            if (hasVoxels && all(greaterThanEqual(hereObj.xy, vec2(0.0))) && all(lessThan(hereObj.xy, lotSz))) {
                vec3 selfGround = sampleBakedGroundAO(hereObj.xy, spriteRow, vSize);
                selfBase = clamp(0.24 + selfGround.r * 0.58 + selfGround.g * 0.36, 0.0, 1.0);
            }
            float rootFade = 1.0 - smoothstep(0.02, 0.26, storySpriteZ);
            worldSpriteOcc += 0.25 * selfBase * rootFade;
        }
        float wallCrevice = spriteWallProximityAO(hereObj, spriteRow, storySpriteZ) * (1.0 - smoothstep(STORY_HEIGHT - 0.35, STORY_HEIGHT, storySpriteZ));
        worldSpriteOcc += 0.25 * wallCrevice;
        worldSpriteOcc = clamp(worldSpriteOcc, 0.0, 0.44) * isObjectSprite;
        float combinedObjOcc = 1.0 - (1.0 - creviceOcc) * (1.0 - worldSpriteOcc * (1.0 - 0.45 * creviceOcc));
        occlusion = max(occlusion * (1.0 - aoParam * combinedObjOcc), 0.22);
    }

    const float shadowCutoff = 0.001;
    float lit = 1.0;
    float window = 0.0;
    if (ambient.sunLot.w > 0.0 && ambient.params.z > shadowCutoff && textureSize(sunShadowMap, 0).x > 1) {
        vec4 sunTap = texelFetch(sunShadowMap, ivec2(gl_FragCoord.xy), 0);
        lit = sunTap.x;
        window = sunTap.y;
    }
    float boltLit = lit;
    if (ambient.tone.z > 0.5) lit = 1.0;
    float shadowStr = clamp(ambient.params.z * mix(1.0, 0.68, inside) * (1.0 + 0.28 * isVertical * (1.0 - 0.55 * inside)) * mix(1.0, 0.72, roofCalm), 0.0, 0.85);
    float shadow = mix(1.0, lit, shadowStr);

    int lampCount = int(ambient.lamp.x);
    vec4 lamps = texelFetch(lampLightMap, ivec2(gl_FragCoord.xy), 0);
    vec3 totalLamps = lamps.rgb;
    float maxNearBulb = lamps.a;
    float fireLuma = floor(layers.a) * 0.0625;
    float nightFactor = clamp(ambient.weather.w, 0.0, 1.0);
    float lowSun = 1.0 - smoothstep(0.12, 0.52, ambient.sunLot.z);
    float dayProgress = ambient.tone.w >= 0.0 ? clamp(ambient.tone.w, 0.0, 1.0) : (0.5 + 0.45 * lowSun);
    vec3 warmSun, coolShade, dayWindowColor;
    dayPalette(dayProgress, warmSun, coolShade, dayWindowColor);
    vec3 moonWindowColor = vec3(0.68, 0.82, 1.18);
    vec3 windowColor = mix(dayWindowColor, moonWindowColor, smoothstep(0.55, 0.90, nightFactor));
    float outdoor = 1.0 - inside;
    float sunWeight = mix(1.0, 0.70, inside);
    vec3 sunViewDir = normalize(ambient.light.xyz + vec3(0.0, 0.0, 1e-4));
    float keyWrap = dot(normal, sunViewDir);
    float bentSunOcc = hasObjectGTAO
        ? mix(1.0, smoothstep(-0.42, 0.52, dot(bentNormal, sunViewDir)), 0.42 * isObjectSprite)
        : 1.0;
    float shadowActive = clamp(ambient.params.z * 1.8, 0.0, 1.0) * (1.0 - 0.80 * nightFactor);
    float dirShade = 1.0 + (keyWrap * 0.20 - 0.04) * mix(1.0, 0.55, inside) * lit * shadowActive * (1.0 - 0.45 * onFlatFloor) * (1.0 - onDynamicSim) * (1.0 - 0.88 * isObjectSprite);
    dirShade *= mix(1.0, bentSunOcc, shadowActive * lit);
    float deBakeWeight = smoothstep(0.02, 0.10, ambient.params.z) * (1.0 - 0.85 * nightFactor);
    float wallDeBake = exp(-0.42 * clamp(nSurf.x, -0.70, 0.70) * isVertical * deBakeWeight);
    dirShade *= wallDeBake;
    float sunBloom = 1.0 + 0.12 * (1.0 - nightFactor) * lit * sunWeight * shadowActive;

    float bentUp = clamp(dot(mix(bentNormal, WORLD_UP, 0.5 * isObjectSprite), WORLD_UP) * 0.5 + 0.5, 0.0, 1.0);
    vec3 skyFill = vec3(0.84, 0.93, 1.14);
    vec3 groundBounce = vec3(1.12, 1.03, 0.86);
    vec3 hemiGI = mix(groundBounce, skyFill, bentUp);
    hemiGI /= dot(hemiGI, LUMA);
    // The sun pass drops its map at the cutoff. Fade indirect color to the same fallback before the handoff.
    float skyVisibility = mix(1.0, lit, smoothstep(shadowCutoff, 0.075, ambient.params.z));
    float giStrength = (1.0 - nightFactor) * (1.0 - skyVisibility * 0.55) * mix(0.32, 0.16, inside) * (1.0 - 0.65 * onFlatFloor) * (1.0 - 0.75 * isVertical) * (1.0 - 0.70 * isObjectSprite);

    vec3 bounceAlbedo = vec3(0.28);
    vec3 surfaceColor = vec3(0.35);
    bool hasSceneAlbedo = false;
    if (!onSnow && layers.r >= 0.0) {
        surfaceColor = layers.rgb;
        vec3 rawAlb = clamp(surfaceColor, vec3(0.03), vec3(0.88));
        float rawLum = max(dot(rawAlb, LUMA), 1e-4);
        bounceAlbedo = clamp(rawAlb * (mix(0.34, rawLum, 0.46) / rawLum), vec3(0.05), vec3(0.76));
        hasSceneAlbedo = true;
    }
    vec3 mbOcc = (!onSnow && hasSceneAlbedo && occlusion < 0.999)
        ? mix(vec3(occlusion), multiBounceAO(occlusion, bounceAlbedo), mix(0.64, 0.26, isObjectSprite))
        : vec3(occlusion);

    vec3 roomBounceGI = (builtKind != 3 && !onSnow && worldSpaceAO && ambient.params.y > 0.001)
        ? gatherRoomBounceGI(hereSurf, horizN, nLot.xy, isVertical, onFlatFloor, onDynamicSim, storiesCount)
        : vec3(0.0);
    float bounceShadeMask = (1.0 - 0.68 * lit * clamp(shadowStr * 1.6, 0.0, 1.0)) * mix(0.22, 1.0, inside);
    vec3 giTerm = roomBounceGI * (0.30 * clamp(ambient.params.y, 0.0, 1.2) * bounceShadeMask) * mix(vec3(1.0), mbOcc, 0.45);

    float effVertGrad = mix(mix(vertSkyLift, mix(vertSkyLift, 1.03, 0.22), lit * shadowActive), 1.0, 0.65 * maxNearBulb);
    vec3 envBase = (dirShade * effVertGrad) * sunBloom * ambient.lamp.w * mix(vec3(1.0), hemiGI, giStrength);
    vec3 skyTerm = (1.0 - shadowStr) * envBase;
    vec3 sunTerm = (shadowStr * lit) * envBase;
    vec3 sunPatch = mix(vec3(1.42, 1.23, 0.95), vec3(1.0), nightFactor);
    vec3 windowTerm = 0.22 * ambient.contact.z * window * windowColor * sunPatch;
    vec3 ambOcc = mix(mbOcc * contact, vec3(1.0), maxNearBulb);
    float roomFill = 0.85 * inside;
    float sunOccCouple = max(max(mix(0.08, 0.38, isVertical), 0.68 * isObjectSprite), roomFill);
    vec3 sunMicroOcc = mix(mix(vec3(1.0), mbOcc, sunOccCouple) * mix(1.0, contact, max(0.26, roomFill)), vec3(1.0), maxNearBulb);
    vec3 lampOcc = mix(mix(vec3(1.0), mbOcc, 0.52) * mix(1.0, contact, 0.58), vec3(1.0), maxNearBulb);
    vec3 light = ambOcc * skyTerm + sunMicroOcc * sunTerm + windowTerm + lampOcc * totalLamps + giTerm;
    light *= 1.0 - min(1.45 * ambient.contact.y, 0.50) * simContact;

    float daylight = 1.0 - nightFactor;
    vec3 sunTint = mix(coolShade, warmSun, skyVisibility);
    sunTint /= dot(sunTint, LUMA);
    float fireShare = fireLuma / (ambient.lamp.w + fireLuma + 1e-4);
    vec3 tint = mix(vec3(1.0), sunTint, clamp(ambient.tone.x, 0.0, 1.35) * daylight * mix(1.0, 0.65, inside) * (1.0 - 0.85 * fireShare));

    float twilight = dayProgress < 0.5
        ? smoothstep(0.55, 0.80, nightFactor) * (1.0 - smoothstep(0.85, 0.98, nightFactor))
        : smoothstep(0.28, 0.58, nightFactor) * (1.0 - smoothstep(0.72, 0.96, nightFactor));
    vec3 blueHour = vec3(0.76, 0.88, 1.24) / dot(vec3(0.76, 0.88, 1.24), LUMA);
    float lampShare = dot(totalLamps, LUMA) / (ambient.lamp.w + dot(totalLamps, LUMA) + 1e-4);
    tint = mix(tint, blueHour, twilight * mix(1.0, 0.35, inside) * ambient.tone.x * 0.70 * (1.0 - lampShare));

    vec3 moonLit = vec3(0.63, 0.91, 1.72);
    vec3 moonShade = vec3(0.51, 0.81, 1.78);
    vec3 moon = mix(moonShade, moonLit, skyVisibility);
    tint = mix(tint, moon, nightFactor * mix(1.0, 0.42, inside) * 0.88 * (1.0 - lampShare));
    light *= tint;

    float rawWet = ambient.skyExtra.x > 0.5 ? 0.0 : ambient.weather.y * outdoor;
    bool wetPaving = rawWet > 0.0 && ambient.clouds.y > 0.5 && centre.w > 0.25 && onGround > 0.5 && pavedGround(here.xy);
    float reflectedWindow = 0.0;
    vec2 spill = vec2(0.0);
    if (builtKind < 2 && onDynamicSim < 0.5 && roofCalm < 0.5
        && nightFactor > 0.05 && ambient.sunLot.w > 0.0 && lampCount > 0) {
        if (onGround > 0.5) {
            spill = windowGroundLight(hereSurf, wetPaving, reflectedWindow);
            vec3 spillColor = mix(vec3(1.0, 0.65, 0.30), FIRE_COLOR, spill.y);
            light += mix(0.45, 1.0, occlusion) * 0.86 * nightFactor * spill.x * spillColor;
        } else if (ambient.clouds.y > 0.5 && builtKind == 0 && onFlatFloor < 0.5 && riseHere > 8.0) {
            float rim = windowRim(hereSurf, fullPx, limitPx);
            light += vec3(0.135, 0.064, 0.020) * (nightFactor * rim);
        }
    }

    float flashLight = 0.75 * mix(0.55, 1.0, outdoor);
    if (ambient.tone.z > 0.5) {
        float boltFacing = 0.45 + 0.75 * clamp(dot(mix(nLot, vec3(0.0, 0.0, 1.0), onFlatFloor), ambient.sunLot.xyz), 0.0, 1.0);
        flashLight = 0.26 * mix(0.45, 1.0, outdoor) + 1.20 * boltLit * mix(boltFacing, 0.85, max(0.6 * isObjectSprite, onDynamicSim));
    }
    light += occlusion * vec3(0.85, 0.95, 1.25) * (ambient.tone.y * flashLight);

    float wet = rawWet * architecturalExposure(here);
    float standing = 0.0;
    if (rawWet > 0.0) {
        bool onRoof = centre.w < 0.25 && ambient.sunLot.w > 0.0 && isRainRoofPixel(pixel, p, here, nSurf);
        if (onRoof) {
            float roofWet = rawWet * architecturalExposure(here + vec3(0.0, 0.0, 0.45));
            vec2 source = lotSource(here.xy);
            vec2 a = mat2(0.8, 0.6, -0.6, 0.8) * source;
            vec2 b = mat2(0.28, -0.96, 0.96, 0.28) * source;
            float roofField = 0.55 * smoothNoise(a / 1.9 + 5.3)
                            + 0.30 * smoothNoise(b / 0.85 + 19.7)
                            + 0.15 * smoothNoise(vec2(source.x * 2.6 + here.z * 0.4, source.y * 2.6 - here.z * 0.4));
            float spread = smoothstep(0.08, 0.82, roofWet);
            float roofPatch = smoothstep(mix(0.62, 0.08, spread), mix(0.80, 0.34, spread), roofField)
                            * smoothstep(0.05, 0.26, roofWet);
            float roofFull = smoothstep(0.45, 0.88, roofWet);
            float roofSoak = max(roofPatch, roofFull * (0.80 + 0.20 * smoothstep(0.20, 0.80, roofField)));
            vec3 roofTint = mix(vec3(0.62, 0.65, 0.70), vec3(0.50, 0.54, 0.60),
                                roofFull * 0.65 + smoothstep(0.45, 0.85, roofField) * 0.35);
            light *= mix(vec3(1.0), roofTint, roofSoak);
            standing = clamp(roofSoak * mix(0.35, 0.72, smoothstep(0.35, 0.80, roofField)), 0.0, 0.78);
            if (ambient.weather.x <= 0.0 || roofSoak <= 0.20) {
                light *= 1.0 + 0.06 * roofSoak * (1.0 - smoothstep(0.2, 0.6, ambient.weather.w))
                       * (1.0 - clamp(ambient.clouds.x, 0.0, 1.0));
            }
        } else if (wet > 0.0) {
            // Vertical walls & props dampen modestly; ground darkens further via the spreading wet sheet below.
            light *= mix(vec3(1.0), vec3(0.82, 0.84, 0.87), wet * mix(0.45, 0.65, onGround));
            if (centre.w > 0.25 && onGround > 0.5) {
                vec2 source = lotSource(here.xy);
                // Multi-scale organic drainage field turned off the tile grid so wet areas follow broad natural basins
                // rather than small repetitive blobs.
                vec2 a = mat2(0.8, 0.6, -0.6, 0.8) * source;
                vec2 b = mat2(0.28, -0.96, 0.96, 0.28) * source;
                vec2 c = mat2(-0.6, 0.8, -0.8, -0.6) * source;
                float field = 0.52 * smoothNoise(a / 2.4)
                            + 0.33 * smoothNoise(b / 1.15 + 13.0)
                            + 0.15 * smoothNoise(c / 0.55 + 29.0);

                // Progressive ground coverage: starts as discrete soft-edged dark damp patches/puddles (wet 0.2..0.55),
                // spreads and merges across the yard (0.55..0.82), and covers the soaked ground cleanly at high saturation (0.82..1.0).
                float spread = smoothstep(0.12, 0.92, wet);
                float level = mix(0.68, 0.10, spread);
                float edge = mix(0.16, 0.24, spread);
                float patchWet = smoothstep(level, level + edge, field) * smoothstep(0.08, 0.30, wet);
                float fullSheet = smoothstep(0.68, 0.95, wet);
                float soaked = max(patchWet, fullSheet * (0.72 + 0.28 * smoothstep(0.25, 0.78, field)));

                // Deeper drainage depressions where a thin film of standing rainwater collects and ripples.
                float poolLevel = mix(0.72, 0.42, spread);
                float pool = smoothstep(poolLevel, poolLevel + 0.16, field) * smoothstep(0.22, 0.55, wet);

                // Wet ground looks genuinely darker and richer (water lowers diffuse albedo) — never lighter than dry ground.
                // Deep pools darken slightly more with a subtle cool damp tint.
                vec3 soakTint = mix(vec3(0.72, 0.74, 0.78), vec3(0.62, 0.66, 0.73), pool * 0.75);
                light *= mix(vec3(1.0), soakTint, soaked);

                standing = clamp(pool * 0.72 + soaked * 0.48, 0.0, 0.92);
                if (ambient.clouds.y > 0.5 && !wetPaving)
                    standing *= 0.10 + 0.31 * pool;
                if (reflectedWindow > 0.0)
                    light += wetWindowLight(here.xy, surfaceColor, reflectedWindow * nightFactor * standing);

                if (ambient.weather.x <= 0.0) {
                    light *= 1.0 + 0.04 * soaked * (1.0 - smoothstep(0.2, 0.6, ambient.weather.w)) * (1.0 - clamp(ambient.clouds.x, 0.0, 1.0));
                }
            }
        }
    }

    if (ambient.clouds.y > 0.5) {
        if (outdoor > 0.01)
            light = outdoorAir(light, surfaceColor, here, max(0.0, riseHere / 40.0), skyVisibility, outdoor * (1.0 - lampShare));
        float strength = shaftStrength();
        if (strength > 0.01 && inside > 0.8 && roofCalm < 0.1 && onDynamicSim < 0.1 && isVertical < 0.5) {
            int row = storyRowAt(hereCell, here.z, ambient.contact.w, 0.10);
            float base = floorAt(hereCell, row, hereBase0 + float(row) * STORY_HEIGHT);
            float beam = windowShaft(here, base, row) * strength;
            light += vec3(0.090, 0.068, 0.042) * beam / max(surfaceColor, vec3(0.055));
        }
    }
    vec3 outHalf = clamp(light * 0.5, 0.0, 1.0);
    color = vec4(outHalf, 1.0 - standing);
}
