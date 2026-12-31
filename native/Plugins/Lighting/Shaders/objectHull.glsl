int voxelAoRows(ivec2 oSize) {
    int aoSize = max(1, oSize.x / 4);
    return max(1, (oSize.y - oSize.x - 256) / (512 + aoSize));
}

#if (defined(SUN_SHADOW_PASS) || defined(AMBIENT_PASS)) && !defined(LAMP_KEPT_PASS)
ivec2 voxelCell(vec2 xy, int size) {
    return clamp(ivec2(floor(xy * 8.0)), ivec2(0), ivec2(size - 1));
}

ivec4 voxelColumn(ivec2 cell, inout ivec2 cachedCell, inout ivec4 cachedBounds) {
    if (cell != cachedCell) {
        cachedBounds = ivec4(texelFetch(contactMap, cell, 0) * 255.0 + 0.5);
        cachedCell = cell;
    }
    return cachedBounds;
}

bool voxelColumnOverlap(vec2 xy, float qMinZ, float qMaxZ, int size, vec2 lotSz, inout ivec2 cachedCell, inout ivec4 cachedBounds) {
    if (xy.x < -0.45 || xy.y < -0.45 || xy.x > lotSz.x + 0.45 || xy.y > lotSz.y + 0.45) return false;
    ivec2 cell = voxelCell(xy, size);
    // Empty columns store the Chebyshev distance to the nearest occupied cell. Only overlap tests can reuse it.
    ivec2 delta = abs(cell - cachedCell);
    if (cachedBounds.r == 0 && max(delta.x, delta.y) < cachedBounds.g) return false;
    ivec4 bounds = voxelColumn(cell, cachedCell, cachedBounds);
    if (bounds.r == 0 || qMinZ > float(bounds.r - 1) * 0.125 - 3.62) return false;
    if (bounds.g > 0 && qMaxZ < float(bounds.g - 1) * 0.125 - 4.38) return false;
    if (bounds.b == 0 || qMinZ > float(bounds.b - 1) * 0.125 - 3.62) {
        if (bounds.a == 0 || qMaxZ < float(bounds.a - 1) * 0.125 - 4.38) return false;
    }
    return true;
}

#endif

bool hullNeedsFraction(vec4 whole, float lower, float upper) {
    // The low byte adds up to 255/256. Keep a one-code margin around the smoothstep ramp.
    vec4 gap = max(lower - (whole + 1.0), whole - upper);
    return any(lessThanEqual(gap, vec4(1.0 / 256.0)));
}

float sampleHullIntervalSlice(vec2 op, float kMin, float kMax, float pad, float kTop, int yOffset, ivec2 sliceMax, vec2 invVSize) {
    vec2 p = op - 0.5;
    ivec2 i0 = ivec2(floor(p));
    ivec2 gi = clamp(i0, ivec2(0), max(sliceMax - 1, ivec2(0)));
    vec2 gUv = (vec2(gi) + vec2(1.0, float(yOffset) + 1.0)) * invVSize;
    vec4 gR = textureGather(voxelMap, gUv, 0) * 255.0;
    float maxR = max(max(gR.x, gR.y), max(gR.z, gR.w));
    if (maxR < 0.5 || (maxR - 14.9) < kMin - pad) return 0.0;
    // Below -15 the low byte can distinguish an empty texel from a valid depth with a zero high byte.
    vec4 gG = vec4(0.0);
    if (kMin - pad < -15.0 || hullNeedsFraction(floor(gR + 0.5) - 16.0, kMin - pad, kMin + kTop)) {
        gG = textureGather(voxelMap, gUv, 1) * 255.0;
    }
    vec4 fCode = floor(gR + 0.5) * 256.0 + floor(gG + 0.5);
    // Keep this comparison in encoded units to preserve rounding in the Metal shader.
    float maxFrontCode = max(max(fCode.x, fCode.y), max(fCode.z, fCode.w));
    if (maxFrontCode < (kMin - pad + 16.0) * 256.0 - 1.0) return 0.0;

    vec4 gB = textureGather(voxelMap, gUv, 2) * 255.0;
    vec4 gap = max(max(vec4(0.5) - gR, vec4(kMin - pad) - (gR - 14.9)), (gB - 16.1) - (kMax + pad));
    if (min(min(gap.x, gap.y), min(gap.z, gap.w)) > 0.0) return 0.0;

    vec2 f = clamp(p - vec2(gi), 0.0, 1.0);
    vec4 gA = vec4(0.0);
    if (hullNeedsFraction(floor(gB + 0.5) - 16.0, kMax - kTop, kMax + pad)) {
        gA = textureGather(voxelMap, gUv, 3) * 255.0;
    }
    vec4 bCode = floor(gB + 0.5) * 256.0 + floor(gA + 0.5);
    vec4 fk = fCode * (1.0 / 256.0) - 16.0;
    vec4 bk = bCode * (1.0 / 256.0) - 16.0;
    vec4 nz = step(vec4(0.5), fCode);
    vec4 vv = nz * smoothstep(vec4(-pad), vec4(kTop), fk - kMin) * smoothstep(vec4(-pad), vec4(kTop), kMax - bk);
    return mix(mix(vv.w, vv.z, f.x), mix(vv.x, vv.y, f.x), f.y);
}

float evalHullInterval3D(vec3 qSub, vec3 halfStepQ, float pad, float kTop, ivec2 oSize, int halfH, float topMarginHalf, ivec2 sliceMax, vec2 lotSz, vec2 invVSize) {
    vec2 op0 = vec2((qSub.x - qSub.y + lotSz.x) * 16.0, (qSub.x + qSub.y) * 8.0 - qSub.z * 20.0 + topMarginHalf);
    if (any(lessThan(op0, vec2(0.0))) || op0.x >= float(oSize.x) || op0.y >= float(halfH)) return 0.0;
    float k0Mid = qSub.x + qSub.y + 0.8 * qSub.z;
    float dk0 = abs(halfStepQ.x + halfStepQ.y + 0.8 * halfStepQ.z);
    float in0 = sampleHullIntervalSlice(op0, k0Mid - dk0, k0Mid + dk0, pad, kTop, 0, sliceMax, invVSize);
    if (in0 <= 0.005) return 0.0;

    vec3 qB = vec3(lotSz.y - qSub.y, qSub.x, qSub.z);
    vec2 op1 = vec2((qB.x - qB.y + lotSz.x) * 16.0, (qB.x + qB.y) * 8.0 - qB.z * 20.0 + topMarginHalf);
    if (any(lessThan(op1, vec2(0.0))) || op1.x >= float(oSize.x) || op1.y >= float(halfH)) return 0.0;
    float k1Mid = qB.x + qB.y + 0.8 * qB.z;
    float dk1 = abs(-halfStepQ.y + halfStepQ.x + 0.8 * halfStepQ.z);
    float in1 = sampleHullIntervalSlice(op1, k1Mid - dk1, k1Mid + dk1, pad, kTop, halfH, sliceMax, invVSize);
    return min(in0, in1);
}
