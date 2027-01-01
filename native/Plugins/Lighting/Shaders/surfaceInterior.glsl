bool sameSurface(ivec2 at, bool ground, float depth, vec4 surface, float reach) {
    float other = texelFetch(depthMap, at, 0).r;
    if ((other >= 1.0) != ground) return false;
    if (ground) other = texelFetch(groundMap, at, 0).r;
    return abs(other - depth) <= reach && all(lessThan(abs(texelFetch(builtSurfaceMap, at, 0) - surface), vec4(0.12)));
}

// The last view does not line up with this one to the pixel, so its light is read one step in from the edge of a surface.
vec2 surfaceInterior(ivec2 pixel, ivec2 limit) {
    vec4 surface = texelFetch(builtSurfaceMap, pixel, 0);
    float depth = texelFetch(depthMap, pixel, 0).r;
    bool ground = depth >= 1.0;
    if (ground) depth = texelFetch(groundMap, pixel, 0).r;
    float reach = 0.003 * (0.12 + 0.1 / max(ambient.view.z, 0.25));
    vec2 offset = vec2(0.0);
    if (sameSurface(min(pixel + ivec2(1, 0), limit), ground, depth, surface, reach)) offset.x += 1.0;
    if (sameSurface(max(pixel - ivec2(1, 0), ivec2(0)), ground, depth, surface, reach)) offset.x -= 1.0;
    if (sameSurface(min(pixel + ivec2(0, 1), limit), ground, depth, surface, reach)) offset.y += 1.0;
    if (sameSurface(max(pixel - ivec2(0, 1), ivec2(0)), ground, depth, surface, reach)) offset.y -= 1.0;
    return offset;
}
