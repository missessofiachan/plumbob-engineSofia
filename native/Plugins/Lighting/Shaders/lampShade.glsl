struct LampShade {
    vec4 lamp;
    bool isFire;
    float strength;
    float flicker01;
    float distance;
    float normD;
    float win;
    float falloff;
    float nearBulb;
    float raw;
};

// steady: a fire at the middle of its flicker, for light that is kept between frames.
LampShade shadeLamp(int index, vec3 pLamp, vec3 lampNormal, bool steady) {
    LampShade s;
    s.lamp = ambient.lamps[index];
    s.isFire = s.lamp.w < 0.0;
    s.strength = abs(s.lamp.w);
    s.raw = 0.0;
    vec3 toLamp = vec3(s.lamp.xy, s.lamp.z * DEPTH_UNIT) - pLamp;
    s.distance = length(toLamp);
    s.flicker01 = 0.5;
    if (s.isFire) {
        if (!steady) {
            float tFire = ambient.weather.z;
            float phase = dot(s.lamp.xy, vec2(0.037, 0.053));
            float wave = 0.50 * sin(tFire * 5.7 + phase)
                       + 0.32 * sin(tFire * 11.3 + phase * 1.7 + 1.1)
                       + 0.18 * sin(tFire * 19.1 + phase * 2.3 + 2.4);
            s.flicker01 = clamp(0.5 + 0.5 * wave, 0.0, 1.0);
        }
        s.strength *= 0.84 + 0.30 * s.flicker01;
    }
    float lampReach = ambient.lamp.y * (s.isFire ? 1.42 + 0.08 * s.flicker01 : 1.35);
    if (s.distance >= lampReach) return s;
    vec3 direction = toLamp / max(s.distance, 1e-4);
    s.normD = clamp(s.distance / max(lampReach, 1e-4), 0.0, 1.0);
    s.win = clamp(1.0 - s.normD * s.normD, 0.0, 1.0);
    s.falloff = 1.12 * (s.win * s.win) / (1.0 + 11.0 * s.normD * s.normD);
    s.nearBulb = 1.0 - smoothstep(14.0, 34.0, s.distance);
    float facing = s.isFire
        ? clamp(dot(lampNormal, direction) * 0.65 + 0.35, 0.0, 1.0)
        : clamp(dot(lampNormal, direction) * 0.72 + 0.28, 0.0, 1.0);
    s.raw = s.strength * s.falloff * mix(facing, 1.0, s.nearBulb);
    return s;
}

vec3 lampTint(LampShade s) {
    return s.isFire
        ? mix(vec3(1.0, 0.24, 0.03), vec3(1.0, 0.42, 0.08), s.flicker01)
        : mix(vec3(1.10, 0.96, 0.78), LAMP_COLOR, smoothstep(0.05, 0.48, s.normD));
}

// Whole numbers up to 32767 as half floats, steering clear of the bit patterns a GPU may flush or treat as not a number.
float lampBitsToHalf(uint bits) {
    float v = unpackHalf2x16((bits & 0x3FFFu) + 0x2000u).x;
    return (bits & 0x4000u) != 0u ? -v : v;
}

uint lampBitsFromHalf(float v) {
    return ((packHalf2x16(vec2(abs(v), 0.0)) & 0xFFFFu) - 0x2000u) | (v < 0.0 ? 0x4000u : 0u);
}
