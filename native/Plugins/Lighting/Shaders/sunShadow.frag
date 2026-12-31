#version 450
#extension GL_GOOGLE_include_directive : require
#include "lot.glsl"

layout(set = 2, binding = 0) uniform sampler2D depthMap;
layout(set = 2, binding = 1) uniform sampler2D groundMap;
layout(set = 2, binding = 2) uniform sampler2D indoorMap;
layout(set = 2, binding = 3) uniform sampler2D liftMap;
layout(set = 2, binding = 4) uniform sampler2D overheadMap;
layout(set = 2, binding = 5) uniform sampler2D worldDepthMap;
layout(set = 2, binding = 6) uniform sampler2D voxelMap;
layout(set = 2, binding = 7) uniform sampler2D simMaskMap;
layout(set = 2, binding = 8) uniform sampler2D sceneryDepthMap;
layout(set = 2, binding = 9) uniform sampler2D builtSurfaceMap;
layout(set = 2, binding = 10) uniform sampler2D sceneryCoverageMap;
layout(set = 2, binding = 11) uniform sampler2D contactMap;
layout(set = 2, binding = 12) uniform sampler2D keyMap;
#define SUN_SHADOW_PASS
#include "ambientUniforms.glsl"
layout(location = 0) out vec4 color;
layout(location = 1) out vec4 surface;
#include "lotSurface.glsl"
#include "architecture.glsl"

const int SHADOW_STEPS = 168;
const float MAX_CASTER_HEIGHT = 10.5;
const float WINDOW_SILL = 0.75;
const float WINDOW_TOP = 2.35;

float riseAt(vec2 pixel, float z) {
    float ground = groundAt(pixel);
    float below = groundAt(pixel + vec2(0.0, 4.0));
    if (ground < -1.0e4 || below < -1.0e4) return 0.0;
    float slope = (below - ground) * ambient.view.z / 4.0;
    return slope > 0.1 ? max(0.0, (z - ground) / (slope * 4.0 / 3.0)) : 0.0;
}

// Where a sun ray crossing cell c between tEnter and tExit meets the foundation under it, or -1 if it clears it.
// A ray that begins inside the foundation meets it at tEnter.
float foundationHitT(ivec2 c, int code, vec2 start, vec2 direction, float rise, float startZ, float tEnter, float tExit, int halfCode) {
    if ((halfCode & 8) == 0) return -1.0;
    float top = ambient.contact.w + float(code - 1) / 8.0 - 0.06;
    if (startZ + tEnter * rise >= top) return -1.0;
    int part = halfCode & 7;
    if (part == 0) return tEnter;
    vec2 toward = part == 1 ? vec2(1.0, -1.0) : part == 2 ? vec2(-1.0, 1.0) : part == 3 ? vec2(-1.0) : vec2(1.0);
    vec2 entry = start + direction * tEnter - vec2(c);
    if (dot(entry - 0.5, toward) >= 0.0) return tEnter;
    float denom = part <= 2 ? (direction.x - direction.y) : (direction.x + direction.y);
    if (abs(denom) <= 1e-4) return -1.0;
    float tD = part <= 2
        ? ((start.y - float(c.y)) - (start.x - float(c.x))) / denom
        : (1.0 - (start.x - float(c.x)) - (start.y - float(c.y))) / denom;
    return tD > tEnter && tD <= tExit && startZ + tD * rise < top ? tD : -1.0;
}

vec3 wallRay(vec3 here, float onFlatFloor, vec2 horizN) {
    vec3 sun = ambient.sunLot.xyz;
    float across = length(sun.xy);
    if (across < 1e-3) return vec3(1.0, 0.0, 0.0);
    ivec2 maskTexSize = textureSize(indoorMap, 0);
    int maskBandH = indoorBandH(maskTexSize);
    int stories = indoorStories(maskTexSize, maskBandH);
    vec2 direction = sun.xy / across;
    float rise = sun.z / across;
    float invAcross = length(sun) / across;
    vec2 start = here.xy + ambient.frame.w + horizN * (0.06 * (1.0 - onFlatFloor));
    float startZ = here.z;
    float topGuard = mix(0.0, 0.12, onFlatFloor);
    ivec2 cell = ivec2(floor(start));
    ivec2 stepDir = ivec2(sign(direction));
    vec2 safeDir = direction + vec2(equal(direction, vec2(0.0))) * 1e-5;
    vec2 delta = abs(1.0 / safeDir);
    vec2 next = (vec2(cell) + max(vec2(stepDir), 0.0) - start) / safeDir;
    float maxReachH = ambient.sunLot.w * across + 0.25;
    float maxDist = min(maxReachH, (float(stories) * STORY_HEIGHT + 1.5) / max(rise, 0.12));
    float vis = 1.0;
    float winHit = 0.0;
    float wallOccTSum = 0.0;
    float wallOccW = 0.0;
    float tPrev = 0.0;
    ivec4 cellData = indoorData(cell, 0, maskTexSize.x, maskBandH);
    if (clearSegment(cellData, direction * maxDist)) return vec3(1.0, 0.0, 0.0);
    for (int i = 0; i < 64; i++) {
        if ((cell.x < 0 && stepDir.x <= 0) || (cell.x >= maskTexSize.x && stepDir.x >= 0) ||
            (cell.y < 0 && stepDir.y <= 0) || (cell.y >= maskBandH && stepDir.y >= 0)) break;
        int cellCode0 = cellData.g;
        bool alongX = next.x < next.y;
        float t = alongX ? next.x : next.y;
        float segEnd = min(t, maxDist);
        if (i == 0 && cellCode0 != 0) {
            float tB = foundationHitT(cell, cellCode0, start, direction, rise, startZ, 0.0, segEnd, cellData.b);
            if (tB > 0.0) {
                wallOccTSum += vis * (tB * invAcross);
                wallOccW += vis;
                vis = 0.0;
                break;
            }
        }
        if (segEnd > tPrev && cellCode0 != 0 && (cellData.a & HAS_DIAGONAL_ROOM) != 0) {
            float cellBase0 = ambient.contact.w + float(cellCode0 - 1) / 8.0;
            float zMid = startZ + 0.5 * (tPrev + segEnd) * rise;
            int midRow = clamp(int(floor((zMid - cellBase0 + 0.05) / STORY_HEIGHT)), 0, stories - 1);
            int lowR = max(0, midRow - 1);
            int highR = min(stories - 1, midRow + 1);
            int firstPart = 0;
            int secondPart = 0;
            for (int r = lowR; r <= highR; r++) {
                if (maskCatFast(cell, 0, r, maskTexSize, maskBandH, stories) < 2) continue;
                int p = maskCatFast(cell, 2, r, maskTexSize, maskBandH, stories) & 7;
                if (p == 0) continue;
                if (firstPart == 0) firstPart = p;
                else if (p != firstPart && secondPart == 0) secondPart = p;
            }
            for (int pass = 0; pass < 2; pass++) {
                int part = pass == 0 ? firstPart : secondPart;
                if (part == 0) continue;
                float denom = part <= 2 ? (direction.x - direction.y) : (direction.x + direction.y);
                if (abs(denom) <= 1e-4) continue;
                float tDiag = part <= 2
                    ? ((start.y - float(cell.y)) - (start.x - float(cell.x))) / denom
                    : (1.0 - (start.x - float(cell.x)) - (start.y - float(cell.y))) / denom;
                if (tDiag <= tPrev + 1e-4 || tDiag > t + 1e-4 || tDiag > maxDist) continue;
                vec2 uDiag = start + direction * tDiag - vec2(cell);
                if (any(lessThan(uDiag, vec2(-0.01))) || any(greaterThan(uDiag, vec2(1.01)))) continue;
                float zDiag = startZ + tDiag * rise;
                int dRow = clamp(int(floor((zDiag - cellBase0 + 0.05) / STORY_HEIGHT)), 0, stories - 1);
                int hitRow = -1;
                if (maskCatFast(cell, 0, dRow, maskTexSize, maskBandH, stories) >= 2 && (maskCatFast(cell, 2, dRow, maskTexSize, maskBandH, stories) & 7) == part) hitRow = dRow;
                else if (dRow > 0 && maskCatFast(cell, 0, dRow - 1, maskTexSize, maskBandH, stories) >= 2 && (maskCatFast(cell, 2, dRow - 1, maskTexSize, maskBandH, stories) & 7) == part) hitRow = dRow - 1;
                else if (dRow + 1 < stories && maskCatFast(cell, 0, dRow + 1, maskTexSize, maskBandH, stories) >= 2 && (maskCatFast(cell, 2, dRow + 1, maskTexSize, maskBandH, stories) & 7) == part) hitRow = dRow + 1;
                if (hitRow < 0) continue;
                int botRow = hitRow;
                while (botRow > 0 && maskCatFast(cell, 0, botRow - 1, maskTexSize, maskBandH, stories) >= 2 && (maskCatFast(cell, 2, botRow - 1, maskTexSize, maskBandH, stories) & 7) == part) botRow--;
                int topRow = hitRow;
                while (topRow + 1 < stories && maskCatFast(cell, 0, topRow + 1, maskTexSize, maskBandH, stories) >= 2 && (maskCatFast(cell, 2, topRow + 1, maskTexSize, maskBandH, stories) & 7) == part) topRow++;
                float wallBot = floorAt(cell, botRow, cellBase0 + float(botRow) * STORY_HEIGHT);
                float wallTop = floorAt(cell, topRow, cellBase0 + float(topRow) * STORY_HEIGHT) + STORY_HEIGHT;
                float topClearD = 1.0 - smoothstep(wallTop - max(topGuard, 0.16), wallTop - 0.03, here.z);
                if (topClearD > 0.001) {
                    float pen = min(0.045 * tDiag + 0.035, 0.50);
                    float wallV = topClearD * smoothstep(wallBot - 0.04, wallBot + 0.04, zDiag)
                                * (1.0 - smoothstep(wallTop - 0.25 * pen, wallTop + 0.75 * pen, zDiag));
                    float winOpen = 0.0;
                    int winRow = clamp(int(floor((zDiag - cellBase0 + 0.01) / STORY_HEIGHT)), botRow, topRow);
                    int winMask = maskCatFast(cell, 0, winRow, maskTexSize, maskBandH, stories);
                    if (winMask >= 2 && (maskCatFast(cell, 2, winRow, maskTexSize, maskBandH, stories) & 7) == part && (winMask & 1) != 0) {
                        float winFloor = floorAt(cell, winRow, cellBase0 + float(winRow) * STORY_HEIGHT);
                        float relH = zDiag - winFloor;
                        float along = uDiag.x;
                        float wPen = 0.04 * tDiag + 0.04;
                        winOpen = smoothstep(WINDOW_SILL - wPen, WINDOW_SILL + wPen, relH)
                                * (1.0 - smoothstep(WINDOW_TOP - wPen, WINDOW_TOP + wPen, relH))
                                * smoothstep(0.14 - wPen, 0.14 + wPen, along)
                                * smoothstep(0.14 - wPen, 0.14 + wPen, 1.0 - along);
                    }
                    float distFade = 1.0 - smoothstep(maxReachH * 0.86, maxReachH, tDiag);
                    float occ = wallV * (1.0 - winOpen) * distFade;
                    float prevVis = vis;
                    vis = min(vis, 1.0 - occ);
                    float dVis = max(0.0, prevVis - vis);
                    wallOccTSum += dVis * (tDiag * invAcross);
                    wallOccW += dVis;
                    winHit = max(winHit, winOpen * wallV * distFade);
                    if (vis <= 0.01) break;
                }
            }
            if (vis <= 0.01) break;
        }
        if (t > maxDist) break;
        float zCross = startZ + t * rise;
        ivec2 to = cell + (alongX ? ivec2(stepDir.x, 0) : ivec2(0, stepDir.y));
        ivec4 toData = indoorData(to, 0, maskTexSize.x, maskBandH);
        int toCode0 = toData.g;
        if (toCode0 != 0) {
            float tExit = min(alongX ? next.x + delta.x : next.x, alongX ? next.y : next.y + delta.y);
            float tB = foundationHitT(to, toCode0, start, direction, rise, startZ, t, min(tExit, maxDist), toData.b);
            if (tB >= 0.0) {
                wallOccTSum += vis * (tB * invAcross);
                wallOccW += vis;
                vis = 0.0;
                break;
            }
        }
        if ((cellCode0 | toCode0) != 0) {
            float base0 = wallBase(cellCode0, toCode0);
            if (zCross > base0 + float(stories) * STORY_HEIGHT + 0.25) break;
            int wRow = clamp(int(floor((zCross - base0 + 0.05) / STORY_HEIGHT)), 0, stories - 1);
            vec2 crossing = start + direction * t;
            vec2 edgeStep = alongX ? vec2(float(stepDir.x), 0.0) : vec2(0.0, float(stepDir.y));
            vec2 localA = crossing - vec2(cell) - edgeStep * 0.01;
            vec2 localB = crossing - vec2(to) + edgeStep * 0.01;
            int hitRow = -1;
            bool hasRoom = ((cellData.a | toData.a) & HAS_ROOM) != 0;
            for (int off = 0; hasRoom && off <= 2; off++) {
                int r = off == 0 ? wRow : (off == 1 ? wRow - 1 : wRow + 1);
                if (r < 0 || r >= stories) continue;
                int rA = cellCode0 != 0 ? effectiveRoomAt(cell, r, localA) : 0;
                int rB = toCode0 != 0 ? effectiveRoomAt(to, r, localB) : 0;
                if (rA != rB && (rA > 0 || rB > 0)) { hitRow = r; break; }
            }
            if (hitRow >= 0) {
                int botRow = hitRow;
                while (botRow > 0) {
                    int rA = cellCode0 != 0 ? effectiveRoomAt(cell, botRow - 1, localA) : 0;
                    int rB = toCode0 != 0 ? effectiveRoomAt(to, botRow - 1, localB) : 0;
                    if (rA == rB || (rA == 0 && rB == 0)) break;
                    botRow--;
                }
                int topRow = hitRow;
                while (topRow + 1 < stories) {
                    int rA = cellCode0 != 0 ? effectiveRoomAt(cell, topRow + 1, localA) : 0;
                    int rB = toCode0 != 0 ? effectiveRoomAt(to, topRow + 1, localB) : 0;
                    if (rA == rB || (rA == 0 && rB == 0)) break;
                    topRow++;
                }
                float wallBot = wallFloorAt(cell, to, botRow, base0);
                float wallTop = wallFloorAt(cell, to, topRow, base0) + STORY_HEIGHT;
                float topClearO = 1.0 - smoothstep(wallTop - max(topGuard, 0.16), wallTop - 0.03, here.z);
                if (topClearO > 0.001) {
                    float pen = min(0.045 * t + 0.035, 0.50);
                    float wallV = topClearO * smoothstep(wallBot - 0.04, wallBot + 0.04, zCross)
                                * (1.0 - smoothstep(wallTop - 0.25 * pen, wallTop + 0.75 * pen, zCross));
                    float winOpen = 0.0;
                    int winRow = clamp(int(floor((zCross - base0 + 0.01) / STORY_HEIGHT)), botRow, topRow);
                    // Every row in [botRow, topRow] already passed the room-boundary test.
                    if (windowEdge(cell, to, winRow, maskTexSize, maskBandH, stories)) {
                        float winFloor = wallFloorAt(cell, to, winRow, base0);
                        float relH = zCross - winFloor;
                        float along = fract(alongX ? crossing.y : crossing.x);
                        float wPen = 0.04 * t + 0.04;
                        winOpen = smoothstep(WINDOW_SILL - wPen, WINDOW_SILL + wPen, relH)
                                * (1.0 - smoothstep(WINDOW_TOP - wPen, WINDOW_TOP + wPen, relH))
                                * smoothstep(0.10 - wPen, 0.10 + wPen, along)
                                * smoothstep(0.10 - wPen, 0.10 + wPen, 1.0 - along);
                    }
                    float distFade = 1.0 - smoothstep(maxReachH * 0.86, maxReachH, t);
                    float occ = wallV * (1.0 - winOpen) * distFade;
                    float prevVis = vis;
                    vis = min(vis, 1.0 - occ);
                    float dVis = max(0.0, prevVis - vis);
                    wallOccTSum += dVis * (t * invAcross);
                    wallOccW += dVis;
                    winHit = max(winHit, winOpen * wallV * distFade);
                    if (vis <= 0.01) break;
                }
            }
        }
        cell = to;
        cellData = toData;
        tPrev = t;
        if (alongX) next.x += delta.x; else next.y += delta.y;
    }
    return vec3(vis, winHit * vis, wallOccW > 1e-4 ? wallOccTSum / wallOccW : 0.0);
}

#include "objectHull.glsl"
float sampleHullDilated(vec2 op, float key, int yOffset, ivec2 sliceMax, float pad) {
    ivec2 center = ivec2(floor(op));
    float best = 0.0;
    for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
            ivec2 c = clamp(center + ivec2(dx, dy), ivec2(0), sliceMax);
            ivec4 r = ivec4(texelFetch(voxelMap, ivec2(c.x, c.y + yOffset), 0) * 255.0 + 0.5);
            int f = r.r * 256 + r.g;
            if (f == 0) continue;
            float frontKey = float(f) / 256.0 - 16.0;
            float backKey = float(r.b * 256 + r.a) / 256.0 - 16.0;
            float v = smoothstep(-pad, 0.06, frontKey - key) * smoothstep(-pad, 0.06, key - backKey);
            best = max(best, v);
        }
    }
    return best;
}

float dualViewHullSolid(vec3 q, ivec2 oSize, int halfH, float topMarginHalf, ivec2 sliceMax, vec2 lotSz, float pad) {
    vec2 op0 = vec2((q.x - q.y + lotSz.x) * 16.0, (q.x + q.y) * 8.0 - q.z * 20.0 + topMarginHalf);
    if (any(lessThan(op0, vec2(0.0))) || op0.x >= float(oSize.x) || op0.y >= float(halfH)) return 0.0;
    float in0 = sampleHullDilated(op0, q.x + q.y + 0.8 * q.z, 0, sliceMax, pad);
    if (in0 <= 0.01) return 0.0;
    vec3 qB = vec3(lotSz.y - q.y, q.x, q.z);
    vec2 op1 = vec2((qB.x - qB.y + lotSz.x) * 16.0, (qB.x + qB.y) * 8.0 - qB.z * 20.0 + topMarginHalf);
    if (any(lessThan(op1, vec2(0.0))) || op1.x >= float(oSize.x) || op1.y >= float(halfH)) return 0.0;
    float in1 = sampleHullDilated(op1, qB.x + qB.y + 0.8 * qB.z, halfH, sliceMax, pad);
    return min(in0, in1);
}

float sceneryShellOcc(vec2 sp, vec2 scSize, float key, float shellDepth, float frontSoft) {
    if (any(lessThan(sp, vec2(1.0))) || any(greaterThanEqual(sp, scSize - 1.0))) return 0.0;
    vec4 wFront = textureGather(sceneryDepthMap, sp / scSize);
    if (min(min(wFront.x, wFront.y), min(wFront.z, wFront.w)) >= 0.9999) return 0.0;
    vec2 f = fract(sp - 0.5);
    float backSoft = max(0.18, 0.45 * shellDepth);
    vec4 vFront = step(wFront, vec4(0.9999));
    vec4 bFront = (0.62 - wFront) / 0.003 - key;
    vec4 shl = vFront * clamp((bFront + 0.55 * frontSoft) / frontSoft, 0.0, 1.0)
                      * clamp((shellDepth - bFront) / backSoft, 0.0, 1.0);
    return mix(mix(shl.w, shl.z, f.x), mix(shl.x, shl.y, f.x), f.y);
}

void stepSceneryCone4(
    vec3 qMid,
    vec3 dQ,
    vec3 rotU,
    vec3 rotV,
    float rTiles,
    float shellDepth,
    float frontSoft,
    float distFade,
    vec2 scSize,
    inout ivec2 emptyBlock,
    inout vec4 laneLit
) {
    float scScale = ambient.sceneryShadowView.z;
    vec2 spMid = ambient.sceneryShadowView.xy + sceneOf(qMid) * scScale;
    float marginPx = (rTiles * 42.0 + 3.0) * scScale + 2.0;
    if (any(lessThan(spMid, vec2(-marginPx))) || any(greaterThanEqual(spMid, scSize + marginPx))) return;
    ivec2 block = ivec2(clamp(spMid, vec2(0.0), scSize - 1.0)) / 16;
    if (block == emptyBlock) return;
    if (texelFetch(sceneryCoverageMap, block, 0).r == 0.0) {
        emptyBlock = block;
        return;
    }

    float kMid = qMid.x + qMid.y + 0.8 * qMid.z;
    float dkHalf = 0.5 * abs(dQ.x + dQ.y + 0.8 * dQ.z);
    float effFront = frontSoft + dkHalf;
    float effShell = shellDepth + dkHalf;

    if (rTiles <= 0.022) {
        if (max(max(laneLit.x, laneLit.y), max(laneLit.z, laneLit.w)) > 0.006) {
            float occC = sceneryShellOcc(spMid, scSize, kMid, effShell, effFront) * distFade;
            laneLit = min(laneLit, vec4(1.0 - occC));
        }
        return;
    }

    vec3 uScaled = rotU * rTiles;
    vec3 vScaled = rotV * rTiles;
    vec3 off0 =  uScaled * 0.16 + vScaled * 0.36;
    vec3 off1 = -uScaled * 0.58 + vScaled * 0.30;
    vec3 off2 = -uScaled * 0.44 - vScaled * 0.68;
    vec3 off3 =  uScaled * 0.86 + vScaled * 0.02;

    if (laneLit.x > 0.006) {
        vec2 sp0 = spMid + vec2(32.0 * (off0.x - off0.y), 16.0 * (off0.x + off0.y) - 40.0 * off0.z) * scScale;
        float occ0 = sceneryShellOcc(sp0, scSize, kMid + off0.x + off0.y + 0.8 * off0.z, effShell, effFront) * distFade;
        laneLit.x = min(laneLit.x, 1.0 - occ0);
    }
    if (laneLit.y > 0.006) {
        vec2 sp1 = spMid + vec2(32.0 * (off1.x - off1.y), 16.0 * (off1.x + off1.y) - 40.0 * off1.z) * scScale;
        float occ1 = sceneryShellOcc(sp1, scSize, kMid + off1.x + off1.y + 0.8 * off1.z, effShell, effFront) * distFade;
        laneLit.y = min(laneLit.y, 1.0 - occ1);
    }
    if (laneLit.z > 0.006) {
        vec2 sp2 = spMid + vec2(32.0 * (off2.x - off2.y), 16.0 * (off2.x + off2.y) - 40.0 * off2.z) * scScale;
        float occ2 = sceneryShellOcc(sp2, scSize, kMid + off2.x + off2.y + 0.8 * off2.z, effShell, effFront) * distFade;
        laneLit.z = min(laneLit.z, 1.0 - occ2);
    }
    if (laneLit.w > 0.006) {
        vec2 sp3 = spMid + vec2(32.0 * (off3.x - off3.y), 16.0 * (off3.x + off3.y) - 40.0 * off3.z) * scScale;
        float occ3 = sceneryShellOcc(sp3, scSize, kMid + off3.x + off3.y + 0.8 * off3.z, effShell, effFront) * distFade;
        laneLit.w = min(laneLit.w, 1.0 - occ3);
    }
}

void stepHullCone4(
    vec3 qMid,
    vec3 dQ,
    vec3 coneU,
    vec3 coneV,
    float rTiles,
    float pad,
    float kTop,
    float distFade,
    ivec2 oSize,
    int halfH,
    float topMarginHalf,
    ivec2 sliceMax,
    vec2 lotSz,
    vec2 invVSize,
    inout vec4 laneLit
) {
    float marginPx = rTiles * 24.0 + 3.0;
    vec2 op0Mid = vec2((qMid.x - qMid.y + lotSz.x) * 16.0, (qMid.x + qMid.y) * 8.0 - qMid.z * 20.0 + topMarginHalf);
    if (any(lessThan(op0Mid, vec2(-marginPx))) || op0Mid.x >= float(oSize.x) + marginPx || op0Mid.y >= float(halfH) + marginPx) return;
    vec3 qBMid = vec3(lotSz.y - qMid.y, qMid.x, qMid.z);
    vec2 op1Mid = vec2((qBMid.x - qBMid.y + lotSz.x) * 16.0, (qBMid.x + qBMid.y) * 8.0 - qBMid.z * 20.0 + topMarginHalf);
    if (any(lessThan(op1Mid, vec2(-marginPx))) || op1Mid.x >= float(oSize.x) + marginPx || op1Mid.y >= float(halfH) + marginPx) return;

    vec3 halfStepQ = 0.5 * dQ;
    if (rTiles <= 0.022) {
        if (max(max(laneLit.x, laneLit.y), max(laneLit.z, laneLit.w)) > 0.006) {
            float occC = evalHullInterval3D(qMid, halfStepQ, pad, kTop, oSize, halfH, topMarginHalf, sliceMax, lotSz, invVSize) * distFade;
            laneLit = min(laneLit, vec4(1.0 - occC));
        }
        return;
    }
    vec3 uScaled = coneU * rTiles;
    vec3 vScaled = coneV * rTiles;
    vec3 off0 =  uScaled * 0.16 + vScaled * 0.36;
    vec3 off1 = -uScaled * 0.58 + vScaled * 0.30;
    vec3 off2 = -uScaled * 0.44 - vScaled * 0.68;
    vec3 off3 =  uScaled * 0.86 + vScaled * 0.02;
    vec3 offsets[4] = vec3[4](off0, off1, off2, off3);
    for (int i = 0; i < 4; i++) {
        if (laneLit[i] <= 0.006) continue;
        float occ = evalHullInterval3D(qMid + offsets[i], halfStepQ, pad, kTop, oSize, halfH, topMarginHalf, sliceMax, lotSz, invVSize) * distFade;
        laneLit = mix(laneLit, min(laneLit, vec4(1.0 - occ)), equal(ivec4(0, 1, 2, 3), ivec4(i)));
    }
}

#include "sunRay.glsl"

vec3 sunMarchFast(vec3 here, float start, float canopyClearZ, float scenerySelfGuard, float ignPhase, float ignAngle, ivec2 vSize, int stories) {
    bool hasVoxels = vSize.x > 1;
    vec2 invVSize = 1.0 / vec2(max(vSize, ivec2(1)));
    vec2 wSize = vec2(textureSize(worldDepthMap, 0));
    vec2 scSize = vec2(textureSize(sceneryDepthMap, 0));
    bool hasScenery = ambient.sceneryShadowView.w > 0.5 && scSize.x > 1.5;
    bool hasOverhead = textureSize(overheadMap, 0).x > 1;
    int vAoRows = hasVoxels ? voxelAoRows(vSize) : 1;
    int vHalfH = vSize.x / 2 + 128 + 256 * vAoRows;
    int columnSize = textureSize(contactMap, 0).x;
    bool hasColBounds = hasVoxels && columnSize > 1;
    float vTopMarginHalf = float(64 + 256 * vAoRows);
    ivec2 vSliceMax = ivec2(vSize.x - 1, vHalfH - 1);
    vec2 sLotSz = max(ambient.drift.zw, vec2(1.0));
    int orient = int(ambient.clouds.z + 0.5);
    vec2 camLotSz = max((orient & 1) == 0 ? ambient.drift.zw : ambient.drift.wz, vec2(1.0));
    ivec2 mSize = textureSize(indoorMap, 0);
    int mBandH = indoorBandH(mSize);

    vec3 sunDir = ambient.sunLot.xyz;
    vec2 sunProj = vec2(32.0 * (sunDir.x - sunDir.y),
                        16.0 * (sunDir.x + sunDir.y) - 40.0 * sunDir.z);
    float projLen = length(sunProj);
    vec2 sunDirPx = projLen > 1e-3 ? sunProj / projLen : vec2(1.0, 0.0);
    vec2 sunPerp = vec2(-sunDirPx.y, sunDirPx.x);
    float maxCasterH = max(MAX_CASTER_HEIGHT, float(stories) * STORY_HEIGHT + 4.6);
    float maxVoxelH = float(stories) * STORY_HEIGHT + 3.8;
    float minCanopyZ = ambient.contact.w + STORY_HEIGHT - 0.45;
    float maxReach = ambient.sunLot.w + 0.2;
    float maxT = min(maxReach, maxCasterH / max(sunDir.z, 0.14));
    if (maxT <= start + 0.01) return vec3(1.0, 1.0, 0.0);

    float marginLo = -ambient.frame.w + 1.0 / max(ambient.frame.z, 1.0);
    vec2 marginHi = camLotSz + ambient.frame.w - 1.0 / max(ambient.frame.z, 1.0);
    float lotEnter = start;
    float lotExit = maxT;
    clipAxisSlab(here.x, sunDir.x, marginLo, marginHi.x, lotEnter, lotExit);
    clipAxisSlab(here.y, sunDir.y, marginLo, marginHi.y, lotEnter, lotExit);
    bool hitsLotRegion = lotEnter < lotExit - 0.01;

    vec2 tVox = vec2(1e6, -1e6);
    if (hitsLotRegion && hasVoxels && ambient.voxShadowBounds.x <= ambient.voxShadowBounds.z && ambient.casterZBounds.x <= ambient.casterZBounds.y) {
        float ve = lotEnter;
        float vx = min(lotExit, (maxVoxelH + 0.25) / max(sunDir.z, 1e-4));
        clipAxisSlab(here.x, sunDir.x, ambient.voxShadowBounds.x, ambient.voxShadowBounds.z, ve, vx);
        clipAxisSlab(here.y, sunDir.y, ambient.voxShadowBounds.y, ambient.voxShadowBounds.w, ve, vx);
        clipAxisSlab(here.z, sunDir.z, ambient.casterZBounds.x, ambient.casterZBounds.y, ve, vx);
        if (ve <= vx) tVox = vec2(ve, vx);
    }

    vec2 tRoof = vec2(1e6, -1e6);
    if (hitsLotRegion && hasOverhead && ambient.roofShadowBounds.x <= ambient.roofShadowBounds.z && ambient.casterZBounds.z <= ambient.casterZBounds.w) {
        float re = lotEnter;
        float rx = lotExit;
        clipAxisSlab(here.x, sunDir.x, ambient.roofShadowBounds.x, ambient.roofShadowBounds.z, re, rx);
        clipAxisSlab(here.y, sunDir.y, ambient.roofShadowBounds.y, ambient.roofShadowBounds.w, re, rx);
        clipAxisSlab(here.z, sunDir.z, max(minCanopyZ, ambient.casterZBounds.z), ambient.casterZBounds.w, re, rx);
        if (re <= rx) tRoof = vec2(re, rx);
    }

    vec2 tScn = vec2(1e6, -1e6);
    vec2 tCore = vec2(1e6, -1e6);
    if (hasScenery) {
        float sce = max(start, scenerySelfGuard);
        float scx = min(maxT, 7.2 / max(sunDir.z, 1e-4));
        vec2 scOrig = ambient.sceneryShadowView.xy + sceneOf(here) * ambient.sceneryShadowView.z;
        vec2 scDir = sunProj * ambient.sceneryShadowView.z;
        float scPad = 14.0;
        clipAxisSlab(scOrig.x, scDir.x, -scPad, scSize.x + scPad, sce, scx);
        clipAxisSlab(scOrig.y, scDir.y, -scPad, scSize.y + scPad, sce, scx);
        if (sce <= scx) tScn = vec2(sce, scx);
        if (camLotSz.x > 4.5 && camLotSz.y > 4.5) {
            float ce = start;
            float cx = maxT;
            clipAxisSlab(here.x, sunDir.x, 2.2, camLotSz.x - 2.2, ce, cx);
            clipAxisSlab(here.y, sunDir.y, 2.2, camLotSz.y - 2.2, ce, cx);
            if (ce <= cx) tCore = vec2(ce, cx);
        }
    }

    float tEnter = min(min(tVox.x <= tVox.y ? tVox.x : 1e6, tRoof.x <= tRoof.y ? tRoof.x : 1e6),
                       tScn.x <= tScn.y ? tScn.x : 1e6);
    float tExit = max(max(tVox.x <= tVox.y ? tVox.y : -1e6, tRoof.x <= tRoof.y ? tRoof.y : -1e6),
                      tScn.x <= tScn.y ? tScn.y : -1e6);
    if (tEnter > tExit) return vec3(1.0, 1.0, 0.0);

    float dtBase = clamp(1.32 / max(projLen, 20.0), 0.048, 0.058);
    float sCap = log(0.20 / dtBase) / MARCH_K;
    float relTCap = (0.20 - dtBase) / MARCH_K;
    int iStart = max(0, int(floor(rayStepOf(tEnter - start, dtBase, sCap, relTCap))));
    int iEnd = min(SHADOW_STEPS, int(ceil(rayStepOf(tExit - start, dtBase, sCap, relTCap))) + 1);
    if (iStart >= iEnd) return vec3(1.0, 1.0, 0.0);
    float sunChebRate = max(max(abs(sunDir.x), abs(sunDir.y)), 1e-4);

    vec3 sunDir3 = normalize(sunDir);
    vec3 refAxis = abs(sunDir3.z) < 0.92 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
    vec3 baseU = normalize(cross(sunDir3, refAxis));
    vec3 baseV = cross(sunDir3, baseU);
    float phi = ignAngle * 6.2831853;
    float cPhi = cos(phi);
    float sPhi = sin(phi);
    vec3 rotU = baseU * cPhi + baseV * sPhi;
    vec3 rotV = -baseU * sPhi + baseV * cPhi;

    vec4 laneLit = vec4(1.0);
    float roofLit = 1.0;
    float blockerTSum = 0.0;
    float blockerW = 0.0;
    ivec2 prevWinCell = ivec2(-99999);
    ivec2 emptySceneryBlock = ivec2(-1);
    ivec2 cachedColumn = ivec2(-1);
    ivec4 cachedBounds = ivec4(0);
    ivec4 cachedCell = ivec4(0);

    for (int i = iStart; i < iEnd; i++) {
        float t = start + rayRelT(float(i), dtBase, sCap, relTCap);
        if (t >= tExit) break;
        float tNext = min(start + rayRelT(float(i + 1), dtBase, sCap, relTCap), tExit);
        float stepLen = tNext - t;
        if (stepLen <= 1e-4) break;
        float tMid = min(start + rayRelT(float(i) + ignPhase, dtBase, sCap, relTCap), tExit);

        bool inRoof = tRoof.x <= tRoof.y && tNext >= tRoof.x && t <= tRoof.y;
        bool inVox = tVox.x <= tVox.y && tNext >= tVox.x && t <= tVox.y;
        bool insideCore = tCore.x <= tCore.y && t >= tCore.x && tNext <= tCore.y;
        bool inScn = tScn.x <= tScn.y && tNext >= tScn.x && t <= tScn.y && !insideCore;
        if (!inRoof && !inVox && !inScn) {
            float nextEnter = 1e6;
            if (tVox.x <= tVox.y && tVox.x > tNext) nextEnter = min(nextEnter, tVox.x);
            if (tRoof.x <= tRoof.y && tRoof.x > tNext) nextEnter = min(nextEnter, tRoof.x);
            if (tScn.x <= tScn.y) {
                if (tScn.x > tNext) nextEnter = min(nextEnter, tScn.x);
                else if (insideCore && tCore.y <= tScn.y && tCore.y > tNext) nextEnter = min(nextEnter, tCore.y);
            }
            if (nextEnter >= 1e5) break;
            int jumpIdx = int(floor(rayStepOf(nextEnter - start, dtBase, sCap, relTCap))) - 1;
            if (jumpIdx > i) i = jumpIdx;
            continue;
        }

        vec3 qPrev = here + sunDir * t;
        vec3 q = here + sunDir * tNext;
        bool activeRoof = inRoof && max(qPrev.z, q.z) >= minCanopyZ;
        if (!activeRoof && !inScn && hasColBounds &&
            qPrev.x >= 0.0 && qPrev.y >= 0.0 && qPrev.x < sLotSz.x && qPrev.y < sLotSz.y) {
            ivec4 column = voxelColumn(voxelCell(qPrev.xy, columnSize), cachedColumn, cachedBounds);
            if (column.r == 0) {
                int dCheb = column.g;
                if (dCheb >= 2) {
                    float tTarget = min(t + float(dCheb - 1) * 0.125 / sunChebRate, tExit);
                    if (tRoof.x <= tRoof.y && tRoof.y > t) {
                        float tRoofActive = max(tRoof.x, (minCanopyZ - here.z) / max(sunDir.z, 1e-4));
                        if (tRoofActive > t) tTarget = min(tTarget, tRoofActive);
                    }
                    if (tScn.x <= tScn.y) {
                        if (tScn.x > t) tTarget = min(tTarget, tScn.x);
                        if (insideCore && tCore.y > t) tTarget = min(tTarget, tCore.y);
                    }
                    int jumpIdx = int(floor(rayStepOf(tTarget - start, dtBase, sCap, relTCap))) - 1;
                    if (jumpIdx > i) {
                        i = jumpIdx;
                        continue;
                    }
                }
                continue;
            }
        }

        vec3 qMid = here + sunDir * tMid;
        float relZPrev = qPrev.z - here.z;
        if (qMid.z - here.z > maxCasterH) break;
        float startFade = smoothstep(0.0, dtBase * 1.15, tMid - start);
        float reachFade = 1.0 - smoothstep(maxReach * 0.86, maxReach, tMid);
        float distFade = reachFade * startFade;

        float prevVis = min(roofLit, dot(laneLit, vec4(0.25)));

        if (inRoof && max(qPrev.z, q.z) >= minCanopyZ) {
            float roofPen = 0.082 * tMid + 0.055;
            float cOcc = canopyOcclusionAt(qMid.xy, canopyClearZ, qPrev.z, q.z, roofPen) * distFade;
            roofLit = min(roofLit, 1.0 - cOcc);
        }

        if (roofLit > 0.005 && (inVox || inScn) && relZPrev <= maxVoxelH) {
            vec3 dQ = sunDir * stepLen;
            float rTiles = clamp(0.018 + 0.026 * tMid, 0.018, 0.25);
            if (inVox) {
                bool checkHull = !hasColBounds || voxelColumnOverlap(qMid.xy, min(qPrev.z, q.z), max(qPrev.z, q.z), columnSize, sLotSz, cachedColumn, cachedBounds);
                if (checkHull) {
                    bool skipWindow = false;
                    ivec2 qCell = ivec2(floor(qMid.xy + ambient.frame.w));
                    if (qCell != prevWinCell) {
                        prevWinCell = qCell;
                        cachedCell = indoorData(qCell, 0, mSize.x, mBandH);
                    }
                    int qBaseCode0 = cachedCell.g;
                    if (qBaseCode0 != 0 && (cachedCell.a & HAS_WINDOW_EDGE) != 0) {
                        float qBase0 = ambient.contact.w + float(qBaseCode0 - 1) / 8.0;
                        int qRow = clamp(int(floor((qMid.z - qBase0 + 0.05) / STORY_HEIGHT)), 0, stories - 1);
                        vec2 qFrac = fract(qMid.xy + ambient.frame.w);
                        if (nearWindow(qCell, qFrac, qRow, mSize, mBandH, stories)) {
                            int rCode = qRow == 0 ? qBaseCode0 : maskCatFast(qCell, 1, qRow, mSize, mBandH, stories);
                            float qFloorH = rCode != 0 ? ambient.contact.w + float(qRow) * STORY_HEIGHT + float(rCode - 1) / 8.0 : qBase0 + float(qRow) * STORY_HEIGHT;
                            float qRelH = qMid.z - qFloorH;
                            skipWindow = qRelH > WINDOW_SILL - 0.08 && qRelH < WINDOW_TOP + 0.08;
                        }
                    }
                    if (!skipWindow) {
                        float pad = 0.22 + 1.05 * rTiles;
                        float kTop = 0.10 + 0.55 * rTiles;
                        stepHullCone4(qMid, dQ, rotU, rotV, rTiles, pad, kTop, distFade, vSize, vHalfH, vTopMarginHalf, vSliceMax, sLotSz, invVSize, laneLit);
                    }
                }
            }
            if (inScn && tMid >= scenerySelfGuard && relZPrev <= 7.0) {
                float scnGate = smoothstep(scenerySelfGuard, scenerySelfGuard + 0.18, tMid) * distFade;
                float canopyLift = smoothstep(0.85, 2.35, qMid.z - here.z);
                float shellDepth = mix(0.58, 1.45, canopyLift);
                float frontSoft = 0.22 + 0.045 * tMid;
                stepSceneryCone4(qMid, dQ, rotU, rotV, rTiles, shellDepth, frontSoft, scnGate, scSize, emptySceneryBlock, laneLit);
            }
        }

        float curVis = min(roofLit, dot(laneLit, vec4(0.25)));
        float dOcc = max(0.0, prevVis - curVis);
        if (dOcc > 1e-4) {
            blockerTSum += dOcc * tMid;
            blockerW += dOcc;
        }
        if (roofLit <= 0.005) break;
        float maxLane = max(max(laneLit.x, laneLit.y), max(laneLit.z, laneLit.w));
        if (maxLane <= 0.005) {
            roofLit = 0.0;
            break;
        }
    }
    float hullVis = dot(laneLit, vec4(0.25));
    float combined = min(roofLit, hullVis);
    float avgBlockerT = blockerW > 1e-4 ? blockerTSum / blockerW : 0.0;
    return vec3(combined, combined, avgBlockerT);
}

#define KEY_LIFT_MAP liftMap
#define KEY_MAP keyMap
#include "surfaceKey.glsl"

void main() {
    if (surfaceKept(ivec2(gl_FragCoord.xy))) discard;
    surface = vec4(0.0, 0.0, 0.0, -1.0);
    float ambScale = ambient.extent.w > 0.5 ? ambient.extent.w : 1.0;
    vec2 rawPx = termPixel(floor(gl_FragCoord.xy), ambScale);
    if (rawPx.x >= ambient.extent.x + ambScale || rawPx.y >= ambient.extent.y + ambScale || ambient.sunLot.w <= 0.0 || ambient.params.z <= 0.001) {
        color = vec4(1.0, 0.0, 1.0, 0.0);
        return;
    }
    ivec2 limitPx = max(ivec2(ambient.extent.xy) - 1, ivec2(0));
    ivec2 fullPx = clamp(ivec2(floor(rawPx)), ivec2(0), limitPx);
    vec2 pixel = vec2(fullPx) + 0.5;
    vec4 centre = positionAt(pixel);
    if (centre.w > 0.75) {
        color = vec4(1.0, 0.0, 1.0, 0.0);
        return;
    }

    float scale = ambient.view.z;
    vec4 lift = textureSize(liftMap, 0).x > 1 ? texelFetch(liftMap, fullPx, 0) : vec4(0.0);
    bool onSnow = lift.z > 0.5;
    vec3 snowOffset = snowSurfaceOffset(lift);
    vec4 built = texelFetch(builtSurfaceMap, fullPx, 0);
    int kind = int(built.a * 4.0 + 0.5);
    float closedCentreDepth = receiverDepth(fullPx, limitPx, kind, onSnow, centre);
    int builtKind = centre.w < 0.25 && !onSnow ? kind : 0;
    vec3 p = centre.xyz;
    ivec2 vSize = textureSize(voxelMap, 0);
    bool hasVoxels = vSize.x > 1;
    int storiesCount = indoorStories();

    vec3 hereSurf;
    vec2 horizN = vec2(0.0);
    vec3 nLot = vec3(0.0, 0.0, 1.0);
    float onFlatFloor = 1.0;
    float isVertical = 0.0;
    float roofCalm = 0.0;
    float onDynamicSim = 0.0;
    float surfFaceLit = 1.0;
    float selfShadow = 1.0;

    if (centre.w > 0.25 && lift.w <= 0.001) {
        float gKey = (0.62 - texelFetch(groundMap, fullPx, 0).r) / 0.003 + ambient.view.w;
        hereSurf = lotPoint(p.xy, gKey, true, ambient.frame.xy);
        if (onSnow) hereSurf += snowOffset;
    } else {
        vec3 normal;
        vec3 nSurf;
        bool hasVertGrad = true;
        if (builtKind == 1) {
            nSurf = WORLD_UP;
            normal = wrappedNormal(nSurf);
        } else {
            bool isSprite = centre.w < 0.25;
            float step = isSprite
                ? clamp(2.6 * scale, max(2.6, ambScale * 1.35), max(5.5, 2.6 * scale))
                : clamp(1.75 * scale, max(1.75, ambScale), max(4.0, 1.75 * scale));
            float maxCont = max(3.5, 1.35 * step / max(scale, 0.25));
            vec4 leftP = positionAt(pixel - vec2(step, 0)), rightP = positionAt(pixel + vec2(step, 0));
            vec4 upP = positionAt(pixel - vec2(0, step)), downP = positionAt(pixel + vec2(0, step));
            vec3 left = leftP.xyz, right = rightP.xyz, up = upP.xyz, down = downP.xyz;
            bool lOk = leftP.w < 0.75 && ((leftP.w < 0.25) == isSprite) && abs(p.z - left.z) < maxCont;
            bool rOk = rightP.w < 0.75 && ((rightP.w < 0.25) == isSprite) && abs(right.z - p.z) < maxCont;
            bool uOk = upP.w < 0.75 && ((upP.w < 0.25) == isSprite) && abs(p.z - up.z) < maxCont;
            bool dOk = downP.w < 0.75 && ((downP.w < 0.25) == isSprite) && abs(down.z - p.z) < maxCont;
            float creaseTol = max(2.2, 0.55 * step / max(scale, 0.25));
            float dLx = p.z - left.z, dRx = right.z - p.z;
            float dUy = p.z - up.z, dDy = down.z - p.z;
            bool xSmooth = lOk && rOk && abs(dRx - dLx) < creaseTol && (dRx * dLx >= -0.05);
            bool ySmooth = uOk && dOk && abs(dDy - dUy) < creaseTol && (dDy * dUy >= -0.05);
            vec3 dx = xSmooth ? 0.5 * (right - left)
                    : (lOk ? (p - left)
                    : (rOk ? (right - p) : vec3(step / max(scale, 0.25), 0.0, 0.0)));
            vec3 dy = ySmooth ? 0.5 * (down - up)
                    : (uOk ? (p - up)
                    : (dOk ? (down - p) : vec3(0.0, step / max(scale, 0.25), 0.0)));
            float fineStep = max(1.0, ambScale);
            if (!lOk && !rOk && step > fineStep + 0.5) {
                float fineMaxCont = max(1.8, 1.35 * fineStep / max(scale, 0.25));
                vec4 lfP = positionAt(pixel - vec2(fineStep, 0.0)), rfP = positionAt(pixel + vec2(fineStep, 0.0));
                bool lfOk = lfP.w < 0.75 && ((lfP.w < 0.25) == isSprite) && abs(p.z - lfP.z) < fineMaxCont;
                bool rfOk = rfP.w < 0.75 && ((rfP.w < 0.25) == isSprite) && abs(rfP.z - p.z) < fineMaxCont;
                if (lfOk || rfOk) {
                    dx = (lfOk && rfOk) ? 0.5 * (rfP.xyz - lfP.xyz) : (lfOk ? (p - lfP.xyz) : (rfP.xyz - p));
                }
            }
            hasVertGrad = uOk || dOk;
            if (!uOk && !dOk && step > fineStep + 0.5) {
                float fineMaxCont = max(1.8, 1.35 * fineStep / max(scale, 0.25));
                vec4 ufP = positionAt(pixel - vec2(0.0, fineStep)), dfP = positionAt(pixel + vec2(0.0, fineStep));
                bool ufOk = ufP.w < 0.75 && ((ufP.w < 0.75 && ufP.w < 0.25) == isSprite) && abs(p.z - ufP.z) < fineMaxCont;
                bool dfOk = dfP.w < 0.75 && ((dfP.w < 0.75 && dfP.w < 0.25) == isSprite) && abs(dfP.z - p.z) < fineMaxCont;
                hasVertGrad = ufOk || dfOk;
                if (hasVertGrad) {
                    dy = (ufOk && dfOk) ? 0.5 * (dfP.xyz - ufP.xyz) : (ufOk ? (p - ufP.xyz) : (dfP.xyz - p));
                }
            }
            if (isSprite) {
                float step2 = step * 2.0;
                float maxCont2 = max(6.0, 1.55 * step2 / max(scale, 0.25));
                vec4 l2P = positionAt(pixel - vec2(step2, 0)), r2P = positionAt(pixel + vec2(step2, 0));
                vec4 u2P = positionAt(pixel - vec2(0, step2)), d2P = positionAt(pixel + vec2(0, step2));
                vec3 l2 = l2P.xyz, r2 = r2P.xyz, u2 = u2P.xyz, d2 = d2P.xyz;
                bool l2Ok = lOk && l2P.w < 0.25 && abs(left.z - l2.z) < maxCont && abs(p.z - l2.z) < maxCont2 && abs((p.z - left.z) - (left.z - l2.z)) < creaseTol;
                bool r2Ok = rOk && r2P.w < 0.25 && abs(r2.z - right.z) < maxCont && abs(r2.z - p.z) < maxCont2 && abs((r2.z - right.z) - (right.z - p.z)) < creaseTol;
                bool u2Ok = uOk && u2P.w < 0.25 && abs(up.z - u2.z) < maxCont && abs(p.z - u2.z) < maxCont2 && abs((p.z - up.z) - (up.z - u2.z)) < creaseTol;
                bool d2Ok = dOk && d2P.w < 0.25 && abs(d2.z - down.z) < maxCont && abs(d2.z - p.z) < maxCont2 && abs((d2.z - down.z) - (down.z - p.z)) < creaseTol;
                if (xSmooth && l2Ok && r2Ok) dx = 0.25 * (r2 - l2);
                else if (!xSmooth && lOk && rOk) {
                    float errL = l2Ok ? abs((p.z - left.z) - (left.z - l2.z)) : 1e4;
                    float errR = r2Ok ? abs((r2.z - right.z) - (right.z - p.z)) : 1e4;
                    dx = errR < errL ? (r2Ok ? 0.5 * (r2 - p) : (right - p)) : (l2Ok ? 0.5 * (p - l2) : (p - left));
                }
                if (ySmooth && u2Ok && d2Ok) dy = 0.25 * (d2 - u2);
                else if (!ySmooth && uOk && dOk) {
                    float errU = u2Ok ? abs((p.z - up.z) - (up.z - u2.z)) : 1e4;
                    float errD = d2Ok ? abs((d2.z - down.z) - (down.z - p.z)) : 1e4;
                    dy = errD < errU ? (d2Ok ? 0.5 * (d2 - p) : (down - p)) : (u2Ok ? 0.5 * (p - u2) : (p - up));
                }
            }
            vec3 rawCross = cross(dy, dx);
            float rawLen = length(rawCross);
            vec3 n = rawLen > 1e-5 ? rawCross / rawLen : vec3(0.0, 0.0, 1.0);
            if (n.z < 0.0) n = -n;
            nSurf = n;
            normal = centre.w > 0.25 ? n : wrappedNormal(n);
        }

        float key = centre.w < 0.25 ? (0.62 - closedCentreDepth) / 0.003
                                    : (0.62 - texelFetch(groundMap, fullPx, 0).r) / 0.003 + ambient.view.w;
        vec3 here = lotPoint(p.xy, key, centre.w > 0.25, ambient.frame.xy);
        if (centre.w < 0.25) here = roomPoint(here, built);
        float riseHere;
        if (centre.w > 0.25) {
            riseHere = 0.0;
        } else if (textureSize(overheadMap, 0).x > 1) {
            float gAtHere = groundAt(pixel);
            float fallbackBaseZ = gAtHere > -1.0e4
                ? lotPoint(p.xy, gAtHere / DEPTH_UNIT, true, ambient.frame.xy).z
                : terrainBaseClamped(here.xy, ambient.contact.w);
            float groundBaseZ = terrainBaseAt(here.xy, fallbackBaseZ);
            riseHere = max(0.0, here.z - groundBaseZ) * 40.0;
        } else {
            riseHere = (groundAt(pixel) < -1.0e4 || groundAt(pixel + vec2(0.0, 4.0)) < -1.0e4)
                ? max(20.0, (here.z - ambient.contact.w) * 40.0)
                : riseAt(pixel, p.z);
        }
        float onGround = (1.0 - smoothstep(2.0, 6.0, riseHere))
            * (centre.w > 0.25 || riseHere >= 6.0 ? 1.0 : spriteFlatness(pixel, here.z, scale));
        if (onSnow) {
            here += snowOffset;
            onGround = 1.0;
        }

        ivec2 hereCell = ivec2(floor(here.xy + ambient.frame.w));
        float hereBase0 = floorAt(hereCell, 0, here.z);
        int candUpperRow = clamp(int(floor((here.z - hereBase0) / STORY_HEIGHT + 0.5)), 1, max(1, storiesCount - 1));
        float floor2Z = candUpperRow < storiesCount ? floorAt(hereCell, candUpperRow, -100.0) : -100.0;
        float onLevel2Floor = floor2Z > -50.0
            ? (1.0 - smoothstep(0.08, 0.22, abs(here.z - floor2Z))) * smoothstep(0.55, 0.82, dot(nSurf, WORLD_UP))
            : 0.0;
        float seamZ = floor2Z > -50.0 ? floor2Z : (candUpperRow < storiesCount ? hereBase0 + float(candUpperRow) * STORY_HEIGHT : -100.0);
        float rimKeyShift = smoothstep(0.45, 0.75, dot(nSurf, WORLD_UP)) * 0.10;
        float slabRim = 0.0;
        float slabDz = 0.0;
        if ((builtKind == 0 || builtKind == 1) && !onSnow && centre.w < 0.25 && seamZ > -50.0 && here.z >= seamZ - 0.06 && here.z <= seamZ + 0.24) {
            float rimStep = max(max(4.0, ambScale * 1.75), (max(0.0, here.z - seamZ) * 40.0 + 6.5) * scale);
            vec4 belowP = positionAt(pixel + vec2(0.0, rimStep));
            bool dropsBelow = belowP.w >= 0.25;
            if (!dropsBelow) {
                vec3 belowLot = lotPoint(belowP.xy, belowP.z / DEPTH_UNIT, false, ambient.frame.xy);
                dropsBelow = belowLot.z < seamZ - 0.07;
            }
            if (dropsBelow) {
                float testDz = max(0.0, seamZ + 0.18 - here.z);
                vec3 tmpPos;
                vec2 tmpN;
                float rimWall = matchArchWall(here + vec3(0.0, 0.0, testDz), p.xy - vec2(0.0, 40.0 * testDz), key - rimKeyShift + 0.8 * testDz, 0.0, tmpPos, tmpN);
                if (rimWall > 0.5) {
                    slabRim = 1.0;
                    slabDz = testDz;
                }
            }
        }
        onLevel2Floor *= 1.0 - slabRim;
        onFlatFloor = max(onGround, onLevel2Floor);

        float simMaskVal = (centre.w < 0.25 && textureSize(simMaskMap, 0).x > 1)
            ? textureLod(simMaskMap, pixel / ambient.extent.xy, 0.0).r
            : 0.0;
        onDynamicSim = smoothstep(0.10, 0.45, simMaskVal);
        if (textureSize(simMaskMap, 0).x <= 1 && onDynamicSim < 0.99 && hasVoxels && ambient.shadowView.w > 0.5 && centre.w < 0.25) {
            vec2 wpSelf = ambient.shadowView.xy + p.xy * ambient.shadowView.z;
            if (wpSelf.x >= ambient.dynShadowBounds.x && wpSelf.y >= ambient.dynShadowBounds.y &&
                wpSelf.x <= ambient.dynShadowBounds.z && wpSelf.y <= ambient.dynShadowBounds.w) {
                vec2 wSize = vec2(textureSize(worldDepthMap, 0));
                if (all(greaterThanEqual(wpSelf, vec2(0.0))) && all(lessThan(wpSelf, wSize))) {
                    float wSelf = texelFetch(worldDepthMap, clamp(ivec2(floor(wpSelf)), ivec2(0), ivec2(wSize) - 1), 0).r;
                    if (wSelf < 0.9999 && abs((0.62 - wSelf) / 0.003 - key) < 0.08) {
                        onDynamicSim = 1.0;
                    }
                }
            }
        }

        float roofSnow = lift.w;
        vec3 matchedWallPos = here;
        vec2 matchedWallN = vec2(0.0);
        float archWallMatch = 0.0;
        if (onDynamicSim < 0.5 && builtKind == 2) {
            onLevel2Floor = 0.0;
            onFlatFloor = 0.0;
            matchedWallN = normalize(built.xy * 2.0 - 1.0);
            matchedWallPos = builtWallPoint(p.xy, key, matchedWallN);
            archWallMatch = 1.0;
        } else if ((builtKind == 0 || (builtKind == 1 && slabRim > 0.5)) && !onSnow && centre.w < 0.25 && onFlatFloor < 0.5 && onDynamicSim < 0.5 && roofSnow < 0.5) {
            float upCheck = (hasVertGrad && slabRim < 0.5) ? dot(nSurf, WORLD_UP) : 0.0;
            float wallStoryRel = max(0.0, (here.z - hereBase0) - floor(max(0.0, here.z - hereBase0 + 0.05) / STORY_HEIGHT) * STORY_HEIGHT);
            float midWallBand = smoothstep(0.46, 0.60, wallStoryRel) * (1.0 - smoothstep(STORY_HEIGHT - 0.28, STORY_HEIGHT - 0.14, wallStoryRel));
            float upLo = mix(0.28, 0.56, midWallBand);
            float upHi = mix(0.44, 0.72, midWallBand);
            if (upCheck < upHi) {
                float wallKey = key - slabRim * rimKeyShift;
                archWallMatch = matchArchWall(here + vec3(0.0, 0.0, slabDz), p.xy - vec2(0.0, 40.0 * slabDz), wallKey + 0.8 * slabDz, slabRim > 0.5 ? 0.0 : nSurf.x, matchedWallPos, matchedWallN);
                if (archWallMatch > 0.001) {
                    if (slabRim > 0.5) matchedWallPos.z = here.z;
                    archWallMatch *= 1.0 - smoothstep(upLo, upHi, upCheck);
                    float frontOfWall = slabRim > 0.5 ? 0.0 : smoothstep(0.03, 0.10, dot(here.xy - matchedWallPos.xy, matchedWallN));
                    if (hasVoxels && frontOfWall > 0.001) {
                        int vAoRows = voxelAoRows(vSize);
                        int vHalfH = vSize.x / 2 + 128 + 256 * vAoRows;
                        float vTopMarginHalf = float(64 + 256 * vAoRows);
                        ivec2 vSliceMax = ivec2(vSize.x - 1, vHalfH - 1);
                        vec2 lotSz = max(ambient.drift.zw, vec2(1.0));
                        float selfHull = frontOfWall * dualViewHullSolid(here, vSize, vHalfH, vTopMarginHalf, vSliceMax, lotSz, 0.08);
                        archWallMatch *= 1.0 - smoothstep(0.18, 0.58, selfHull);
                    }
                }
            }
        }

        float highRoof = (!onSnow && hasVertGrad && archWallMatch < 0.5 && centre.w < 0.25 && onLevel2Floor < 0.25 && riseHere > 108.0 && indoors(here) < 0.20)
            ? smoothstep(108.0, 116.0, riseHere) * smoothstep(0.32, 0.60, dot(normal, WORLD_UP)) * (1.0 - archWallMatch)
            : 0.0;
        roofCalm = clamp(max(roofSnow, highRoof), 0.0, 1.0);

        float nUp = dot(nSurf, WORLD_UP);
        float nToward = dot(nSurf, WORLD_TOWARD);
        float nRight = nSurf.x;
        nLot = vec3((nToward + nRight) * 0.70710678, (nToward - nRight) * 0.70710678, nUp);
        horizN = length(nLot.xy) > 0.15 ? normalize(nLot.xy) : vec2(0.0);

        float gableWall = 0.0;
        if (!onSnow && hasVertGrad && archWallMatch < 0.99 && centre.w < 0.25 && onFlatFloor < 0.5 && onDynamicSim < 0.5 && roofSnow < 0.5 && riseHere > 102.0 && indoors(here) < 0.20) {
            float upAbs = abs(nUp);
            if (upAbs < 0.32 && length(nLot.xy) > 0.5) {
                gableWall = smoothstep(102.0, 112.0, riseHere) * (1.0 - smoothstep(0.18, 0.32, upAbs)) * (1.0 - archWallMatch);
                if (hasVoxels && gableWall > 0.001) {
                    int vAoRows = voxelAoRows(vSize);
                    int vHalfH = vSize.x / 2 + 128 + 256 * vAoRows;
                    float vTopMarginHalf = float(64 + 256 * vAoRows);
                    ivec2 vSliceMax = ivec2(vSize.x - 1, vHalfH - 1);
                    vec2 lotSz = max(ambient.drift.zw, vec2(1.0));
                    float gHull = dualViewHullSolid(here, vSize, vHalfH, vTopMarginHalf, vSliceMax, lotSz, 0.16);
                    gableWall *= 1.0 - smoothstep(0.18, 0.58, gHull);
                }
            }
        }

        hereSurf = here;
        if (archWallMatch > 0.001) {
            isVertical = archWallMatch * (1.0 - onFlatFloor) * (1.0 - roofCalm) * (1.0 - onDynamicSim);
            hereSurf = mix(here, matchedWallPos, archWallMatch);
            horizN = matchedWallN;
            vec3 wallViewN = normalize(WORLD_TOWARD * ((matchedWallN.x + matchedWallN.y) * 0.70710678)
                                     + vec3((matchedWallN.x - matchedWallN.y) * 0.70710678, 0.0, 0.0));
            nSurf = normalize(mix(nSurf, wallViewN, archWallMatch));
            nLot = vec3(matchedWallN, 0.0);
        }
        if (gableWall > 0.001) {
            isVertical = max(isVertical, gableWall * (1.0 - roofCalm));
            nLot = normalize(mix(nLot, vec3(horizN, 0.0), gableWall));
        }

        vec3 sunView = normalize(ambient.light.xyz + vec3(0.0, 0.0, 1e-4));
        float faceLit = smoothstep(-0.08, 0.22, dot(nSurf, sunView));
        float sunHorizLen = length(ambient.sunLot.xy);
        vec2 sunDirXY = sunHorizLen > 1e-4 ? ambient.sunLot.xy / sunHorizLen : vec2(1.0, 0.0);
        float vertFaceLit = length(horizN) > 0.5 ? smoothstep(0.0, 0.20, dot(horizN, sunDirXY)) : faceLit;
        surfFaceLit = mix(faceLit, vertFaceLit, isVertical);
        selfShadow = mix(1.0, surfFaceLit, max(isVertical, roofCalm));
        if (selfShadow <= 0.01) {
            color = vec4(0.0, 0.0, 0.0, 0.04);
            return;
        }
    }

    vec3 wall = wallRay(hereSurf, onFlatFloor, mix(horizN, vec2(0.0), onDynamicSim));
    if (wall.x <= 0.01) {
        color = vec4(0.0, 0.0, 0.0, clamp(wall.z / 7.5, 0.04, 1.0));
        return;
    }

    int orient = int(ambient.clouds.z + 0.5);
    vec2 camLotSz = max((orient & 1) == 0 ? ambient.drift.zw : ambient.drift.wz, vec2(1.0));
    bool onOffLotSprite = centre.w < 0.25 && onFlatFloor < 0.5 &&
        (hereSurf.x < 0.25 || hereSurf.y < 0.25 || hereSurf.x > camLotSz.x - 0.25 || hereSurf.y > camLotSz.y - 0.25);
    float scenerySelfGuard = onOffLotSprite ? 1.05 : 0.05;
    vec2 ignCoord = floor(gl_FragCoord.xy) - floor(floor(ambient.view.xy + 0.5) / ambScale);
    float ignPhase = fract(52.9829189 * fract(dot(ignCoord, vec2(0.06711056, 0.00583715))));
    float ignAngle = fract(52.9829189 * fract(dot(ignCoord + vec2(17.0, 31.0), vec2(0.06711056, 0.00583715))));

    float hereRelZ = hereSurf.z - terrainBaseAt(hereSurf.xy, hereSurf.z);
    vec3 marchOrigin = hereSurf + vec3(horizN * (0.20 * isVertical), 0.0) + nLot * (0.18 * roofCalm);
    float marchStart = mix(mix(0.65, 0.18, roofCalm), 0.16, isVertical);
    marchStart = mix(marchStart, 0.06, onFlatFloor);
    float selfSimGuard = mix(0.10 * (1.0 - onFlatFloor), 0.62, onDynamicSim);
    float canopyClearZ = hereRelZ + mix(0.20, -0.05, isVertical);
    vec3 march = sunMarchFast(marchOrigin, marchStart, canopyClearZ, scenerySelfGuard, ignPhase, ignAngle, vSize, storiesCount);
    float lit = min(min(wall.x, march.x), selfShadow);
    float window = 0.0;
    if (wall.y > 0.001 && march.x > 0.001) {
        vec2 insideOffset = horizN * (0.25 * isVertical);
        float inside = indoors(hereSurf + vec3(insideOffset, 0.0));
        window = inside * max(onFlatFloor, isVertical * surfFaceLit) * wall.y * march.x;
    }
    float wallOcc = 1.0 - wall.x;
    float marchOcc = 1.0 - march.x;
    float selfOcc = 1.0 - selfShadow;
    float bSum = wallOcc * wall.z + marchOcc * march.z;
    float bW = wallOcc + marchOcc + selfOcc;
    float penumbra = bW > 1e-4 ? clamp((bSum / bW) / 7.5, 0.04, 1.0) : 0.0;
    color = bytesToTarget(vec4(lit, window, march.x, penumbra));
    if (lit > 0.0)
        surface = packSunSurface(marchOrigin - snowOffset, pixel, marchStart, selfSimGuard);
}
