    float ambScale = ambient.extent.w > 0.5 ? ambient.extent.w : 1.0;
    vec2 rawPx = termPixel(floor(gl_FragCoord.xy), ambScale);
    if (rawPx.x >= ambient.extent.x + ambScale || rawPx.y >= ambient.extent.y + ambScale) { noSurface(); return; }
    ivec2 limitPx = max(ivec2(ambient.extent.xy) - 1, ivec2(0));
    ivec2 fullPx = clamp(ivec2(floor(rawPx)), ivec2(0), limitPx);
    vec2 pixel = vec2(fullPx) + 0.5;
    vec4 centre = positionAt(pixel);
    if (centre.w > 0.75) { noSurface(); return; }
    float scale = ambient.view.z;
    vec4 lift = ambient.drift.y <= 0.0 && textureSize(seasonalSurface, 0).x > 1
        ? texelFetch(seasonalSurface, fullPx, 0) : vec4(0.0);
    bool onSnow = lift.z > 0.5;
    vec4 built = texelFetch(builtSurfaceMap, fullPx, 0);
    int kind = int(built.a * 4.0 + 0.5);
    float closedCentreDepth = receiverDepth(fullPx, limitPx, kind, onSnow, centre);
    int builtKind = centre.w < 0.25 && !onSnow ? kind : 0;
    vec3 p = centre.xyz;

    vec3 normal;
    vec3 nSurf;
    vec3 pSmooth = p;
    float gradJump;
    bool hasVertGrad = true;
    vec4 sim = centre.w < 0.25 && textureSize(simMaskMap, 0).x > 1
        ? texelFetch(simMaskMap, fullPx, 0) : vec4(0.0);
    float onAvatarMask = sim.r;
    if (onAvatarMask > 0.5) {
        vec3 n = sim.gba * 2.0 - 1.0;
        nSurf = normalize(WORLD_UP * n.z + WORLD_TOWARD * ((n.x + n.y) * 0.70710678)
                        + vec3((n.x - n.y) * 0.70710678, 0.0, 0.0));
        normal = nSurf;
        gradJump = 0.0;
    } else if (builtKind == 1) {
        nSurf = WORLD_UP;
        normal = wrappedNormal(nSurf);
        gradJump = 0.0;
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
        float dxSpan = step;
        float dySpan = step;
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
                dxSpan = fineStep;
                dx = (lfOk && rfOk) ? 0.5 * (rfP.xyz - lfP.xyz) : (lfOk ? (p - lfP.xyz) : (rfP.xyz - p));
            }
        }
        hasVertGrad = uOk || dOk;
        if (!uOk && !dOk && step > fineStep + 0.5) {
            float fineMaxCont = max(1.8, 1.35 * fineStep / max(scale, 0.25));
            vec4 ufP = positionAt(pixel - vec2(0.0, fineStep)), dfP = positionAt(pixel + vec2(0.0, fineStep));
            bool ufOk = ufP.w < 0.75 && ((ufP.w < 0.25) == isSprite) && abs(p.z - ufP.z) < fineMaxCont;
            bool dfOk = dfP.w < 0.75 && ((dfP.w < 0.25) == isSprite) && abs(dfP.z - p.z) < fineMaxCont;
            hasVertGrad = ufOk || dfOk;
            if (hasVertGrad) {
                dySpan = fineStep;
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
            float zSum = p.z * 2.0, zW = 2.0;
            const float Q_TOL = 2.2;
            if (lOk && (xSmooth || !rOk) && abs(left.z - p.z) < Q_TOL) { zSum += left.z; zW += 1.0; }
            if (rOk && (xSmooth || !lOk) && abs(right.z - p.z) < Q_TOL) { zSum += right.z; zW += 1.0; }
            if (uOk && (ySmooth || !dOk) && abs(up.z - p.z) < Q_TOL) { zSum += up.z; zW += 1.0; }
            if (dOk && (ySmooth || !uOk) && abs(down.z - p.z) < Q_TOL) { zSum += down.z; zW += 1.0; }
            if (xSmooth && l2Ok && abs(l2.z - p.z) < Q_TOL * 1.4) { zSum += l2.z * 0.5; zW += 0.5; }
            if (xSmooth && r2Ok && abs(r2.z - p.z) < Q_TOL * 1.4) { zSum += r2.z * 0.5; zW += 0.5; }
            if (ySmooth && u2Ok && abs(u2.z - p.z) < Q_TOL * 1.4) { zSum += u2.z * 0.5; zW += 0.5; }
            if (ySmooth && d2Ok && abs(d2.z - p.z) < Q_TOL * 1.4) { zSum += d2.z * 0.5; zW += 0.5; }
            pSmooth.z = zSum / zW;
        }
        vec3 rawCross = cross(dy, dx);
        float rawLen = length(rawCross);
        vec3 n = rawLen > 1e-5 ? rawCross / rawLen : vec3(0.0, 0.0, 1.0);
        if (n.z < 0.0) n = -n;
        nSurf = n;
        gradJump = max(abs(dx.z) / max(dxSpan / scale, 0.5), abs(dy.z) / max(dySpan / scale, 0.5));
        normal = centre.w > 0.25 ? n : wrappedNormal(n);
    }

    ivec2 vSize = textureSize(voxelMap, 0);
    bool hasVoxels = vSize.x > 1;
    int vAoRows = hasVoxels ? voxelAoRows(vSize) : 1;
    int vHalfH = vSize.x / 2 + 128 + 256 * vAoRows;
    float vTopMarginHalf = float(64 + 256 * vAoRows);
    ivec2 vSliceMax = ivec2(vSize.x - 1, vHalfH - 1);
    vec2 lotSz = max(ambient.drift.zw, vec2(1.0));

    float occlusion = 1.0;
    vec3 bentNormal = normal;
    bool hasObjectGTAO = false;
    bool worldSpaceAO = true;


    float key = centre.w < 0.25 ? (0.62 - closedCentreDepth) / 0.003
                                : (0.62 - texelFetch(groundMap, fullPx, 0).r) / 0.003 + ambient.view.w;
    vec3 here = lotPoint(p.xy, key, centre.w > 0.25, ambient.frame.xy);
    if (centre.w < 0.25) here = roomPoint(here, built);
    float riseHere;
    if (centre.w > 0.25) {
        riseHere = 0.0;
    } else if (ambient.sunLot.w > 0.0 && textureSize(overheadMap, 0).x > 1) {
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
    vec3 snowOffset = snowSurfaceOffset(lift);
    if (onSnow) {
        here += snowOffset;
        onGround = 1.0;
        occlusion = 1.0;
        if (centre.w < 0.25) nSurf = normal = bentNormal = WORLD_UP;
    }
    ivec2 hereCell = ivec2(floor(here.xy + ambient.frame.w));
    int storiesCount = indoorStories();
    float hereBase0 = floorAt(hereCell, 0, here.z);
    int candUpperRow = clamp(int(floor((here.z - hereBase0) / STORY_HEIGHT + 0.5)), 1, max(1, storiesCount - 1));
    float floor2Z = candUpperRow < storiesCount ? floorAt(hereCell, candUpperRow, -100.0) : -100.0;
    float onLevel2Floor = floor2Z > -50.0
        ? (1.0 - smoothstep(0.08, 0.22, abs(here.z - floor2Z))) * smoothstep(0.55, 0.82, dot(nSurf, WORLD_UP))
        : 0.0;
    float seamZ = floor2Z > -50.0 ? floor2Z : (candUpperRow < storiesCount ? hereBase0 + float(candUpperRow) * STORY_HEIGHT : -100.0);
    float rimKeyShift = smoothstep(0.45, 0.75, dot(nSurf, WORLD_UP)) * 0.10;
    float onRaisedFloor = builtKind == 1 && maskCatAt(hereCell, 1, 0) != 0 && abs(here.z - hereBase0) < 0.15
        ? smoothstep(0.55, 0.82, dot(nSurf, WORLD_UP))
        : 0.0;
    onGround = max(onGround, onRaisedFloor);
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
    float onFlatFloor = max(onGround, onLevel2Floor);
    float onDynamicSim = onAvatarMask;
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
    if (onDynamicSim < 0.5 && worldSpaceAO && builtKind == 2) {
        onLevel2Floor = 0.0;
        onFlatFloor = 0.0;
        matchedWallN = normalize(built.xy * 2.0 - 1.0);
        matchedWallPos = builtWallPoint(p.xy, key, matchedWallN);
        archWallMatch = 1.0;
    } else if ((builtKind == 0 || (builtKind == 1 && slabRim > 0.5)) && worldSpaceAO && !onSnow && centre.w < 0.25 && onFlatFloor < 0.5 && onDynamicSim < 0.5 && roofSnow < 0.5) {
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
                    float selfHull = frontOfWall * dualViewHullSolid(here, vSize, vHalfH, vTopMarginHalf, vSliceMax, lotSz, 0.08);
                    archWallMatch *= 1.0 - smoothstep(0.18, 0.58, selfHull);
                }
            }
        }
    }
    float highRoof = (!onSnow && hasVertGrad && archWallMatch < 0.5 && centre.w < 0.25 && onLevel2Floor < 0.25 && ambient.sunLot.w > 0.0 && riseHere > 108.0 && indoors(here) < 0.20)
        ? smoothstep(108.0, 116.0, riseHere) * smoothstep(0.32, 0.60, dot(normal, WORLD_UP)) * (1.0 - archWallMatch)
        : 0.0;
    float roofCalm = clamp(max(roofSnow, highRoof), 0.0, 1.0);
    if (roofCalm > 0.01) {
        occlusion = mix(occlusion, 1.0 - (1.0 - occlusion) * 0.14, roofCalm);
    }
    if (worldSpaceAO && onLevel2Floor > 0.01) {
        occlusion = mix(occlusion, 1.0, onLevel2Floor);
    }
    float nUp = dot(nSurf, WORLD_UP);
    float nToward = dot(nSurf, WORLD_TOWARD);
    float nRight = nSurf.x;
    vec3 nLot = vec3((nToward + nRight) * 0.70710678, (nToward - nRight) * 0.70710678, nUp);
    vec2 horizN = length(nLot.xy) > 0.15 ? normalize(nLot.xy) : vec2(0.0);

    float gableWall = 0.0;
    if (worldSpaceAO && !onSnow && hasVertGrad && archWallMatch < 0.99 && centre.w < 0.25 && onFlatFloor < 0.5 && onDynamicSim < 0.5 && roofSnow < 0.5 && ambient.sunLot.w > 0.0 && riseHere > 102.0 && indoors(here) < 0.20) {
        float upAbs = abs(nUp);
        if (upAbs < 0.32 && length(nLot.xy) > 0.5) {
            gableWall = smoothstep(102.0, 112.0, riseHere) * (1.0 - smoothstep(0.18, 0.32, upAbs)) * (1.0 - archWallMatch);
            if (hasVoxels && gableWall > 0.001) {
                float gHull = dualViewHullSolid(here, vSize, vHalfH, vTopMarginHalf, vSliceMax, lotSz, 0.16);
                gableWall *= 1.0 - smoothstep(0.18, 0.58, gHull);
            }
        }
    }

    float isVertical = 0.0;
    vec3 hereSurf = here;
    if (worldSpaceAO) {
        if (archWallMatch > 0.001) {
            isVertical = archWallMatch * (1.0 - onFlatFloor) * (1.0 - roofCalm) * (1.0 - onDynamicSim);
            hereSurf = mix(here, matchedWallPos, archWallMatch);
            horizN = matchedWallN;
            vec3 wallViewN = normalize(WORLD_TOWARD * ((matchedWallN.x + matchedWallN.y) * 0.70710678)
                                     + vec3((matchedWallN.x - matchedWallN.y) * 0.70710678, 0.0, 0.0));
            nSurf = normalize(mix(nSurf, wallViewN, archWallMatch));
            normal = normalize(mix(normal, wrappedNormal(wallViewN), archWallMatch));
            nUp = dot(nSurf, WORLD_UP);
            nLot = vec3(matchedWallN, 0.0);
        }
        if (gableWall > 0.001) {
            isVertical = max(isVertical, gableWall * (1.0 - roofCalm));
            nLot = normalize(mix(nLot, vec3(horizN, 0.0), gableWall));
        }
    } else {
        isVertical = (1.0 - onFlatFloor)
            * (1.0 - smoothstep(0.22, 0.42, abs(nUp)))
            * (1.0 - roofCalm)
            * (1.0 - smoothstep(2.5, 4.5, gradJump))
            * (1.0 - onDynamicSim);
    }
    float inside = 0.0;
    if (ambient.sunLot.w > 0.0) {
        vec2 insideOffset = horizN * (0.25 * isVertical);
        inside = indoors(hereSurf + vec3(insideOffset, 0.0));
    }
    float isObjectSprite = (centre.w < 0.25 ? 1.0 : 0.0)
        * (1.0 - onFlatFloor)
        * (1.0 - isVertical)
        * (1.0 - roofCalm)
        * (1.0 - onDynamicSim);
