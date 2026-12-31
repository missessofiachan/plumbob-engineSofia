#include "keptBytes.glsl"

// What the camera sees at a texel, in four bytes: 20 bits of scene depth, and 12 that mix how much of a Sim covers it
// with its snow. Leaving a pixel alone when none of it changed keeps the kept light maps cheap.
vec4 surfaceKeyAt(ivec2 texel, float s) {
    ivec2 at = clamp(ivec2(floor(termPixel(vec2(texel), s))), ivec2(0), max(ivec2(ambient.extent.xy) - 1, ivec2(0)));
    uint depth = uint(min(texelFetch(depthMap, at, 0).r * 1048576.0, 1048575.0));
    float cover = textureSize(simMaskMap, 0).x > 1 ? texelFetch(simMaskMap, at, 0).r : 0.0;
    vec4 snow = textureSize(KEY_LIFT_MAP, 0).x > 1 ? texelFetch(KEY_LIFT_MAP, at, 0) : vec4(0.0);
    uint rest = (uint(cover * 127.0 + 0.5) + 131u * uint(max(0.0, dot(snow, vec4(1.0, 2.0, 4.0, 8.0)) + 16.0) * 50.0)) & 4095u;
    return vec4(uvec4(depth, depth >> 8, (depth >> 16) | (rest << 4), rest >> 4) & 255u) / 255.0;
}

#ifdef KEY_MAP
bool keyChanged(ivec2 texel, float s) {
    vec4 kept = bytesFromTarget(texelFetch(KEY_MAP, clamp(texel, ivec2(0), textureSize(KEY_MAP, 0) - 1), 0));
    return any(greaterThan(abs(kept - surfaceKeyAt(texel, s)), vec4(0.5 / 255.0)));
}

// Checks the texels the surface normal is read from as well, on both sides where they fall between texels.
bool surfaceKept(ivec2 texel) {
    if (textureSize(KEY_MAP, 0).x <= 1) return false;
    float s = ambient.extent.w > 0.5 ? ambient.extent.w : 1.0;
    if (keyChanged(texel, s)) return false;
    float reach = max(5.5, 2.6 * ambient.view.z) / s;
    ivec4 rings = ivec4(1, int(floor(reach)), int(ceil(reach)), int(ceil(2.0 * reach)));
    for (int i = 0; i < 4; i++) {
        int r = rings[i];
        if (r == 0) continue;
        if (keyChanged(texel + ivec2(r, 0), s) || keyChanged(texel - ivec2(r, 0), s)
            || keyChanged(texel + ivec2(0, r), s) || keyChanged(texel - ivec2(0, r), s)) return false;
    }
    return true;
}
#endif
