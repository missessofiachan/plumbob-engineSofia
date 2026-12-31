const float MARCH_K = 0.036;

void clipAxisSlab(float orig, float dir, float lo, float hi, inout float tEnter, inout float tExit) {
    if (abs(dir) < 1e-6) {
        if (orig < lo || orig > hi) {
            tEnter = 1e6;
            tExit = -1e6;
        }
        return;
    }
    float invD = 1.0 / dir;
    float a = (lo - orig) * invD;
    float b = (hi - orig) * invD;
    tEnter = max(tEnter, min(a, b));
    tExit = min(tExit, max(a, b));
}

float rayRelT(float s, float dtBase, float sCap, float relTCap) {
    return s <= sCap
        ? (dtBase / MARCH_K) * (exp(MARCH_K * s) - 1.0)
        : relTCap + 0.20 * (s - sCap);
}

float rayStepOf(float relT, float dtBase, float sCap, float relTCap) {
    if (relT <= 0.0) return 0.0;
    return relT <= relTCap
        ? log(1.0 + MARCH_K * relT / dtBase) / MARCH_K
        : sCap + (relT - relTCap) / 0.20;
}

// Half floats hold whole numbers exactly up to 2048, enough for a 6-bit guard and a 5-bit start.
vec4 packSunSurface(vec3 origin, vec2 pixel, float start, float guard) {
    vec2 scene = (pixel - ambient.view.xy) / ambient.view.z - ambient.frame.xy;
    float across = scene.x / 32.0;
    float down = (scene.y + 40.0 * origin.z) / 16.0;
    vec2 offset = origin.xy - 0.5 * vec2(down + across, down - across);
    return vec4(origin.z, offset, floor(guard * (63.0 / 0.62) + 0.5) * 32.0 + floor(start * (31.0 / 0.65) + 0.5));
}

vec3 unpackSunSurface(vec4 surface, vec2 pixel, out float start, out float guard) {
    vec2 scene = (pixel - ambient.view.xy) / ambient.view.z - ambient.frame.xy;
    float across = scene.x / 32.0;
    float down = (scene.y + 40.0 * surface.x) / 16.0;
    guard = floor(surface.w / 32.0) * (0.62 / 63.0);
    start = mod(surface.w, 32.0) * (0.65 / 31.0);
    return vec3(0.5 * vec2(down + across, down - across) + surface.yz, surface.x);
}
