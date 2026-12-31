#ifndef KEPT_BYTES
#define KEPT_BYTES
// The kept maps use an sRGB target, whose curve would spread the steps unevenly. Undoing it stores plain bytes.
vec4 bytesToTarget(vec4 v) {
    vec3 c = floor(clamp(v.rgb, 0.0, 1.0) * 255.0 + 0.5) / 255.0;
    return vec4(mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)), v.a);
}

vec4 bytesFromTarget(vec4 v) {
    return vec4(mix(v.rgb * 12.92, 1.055 * pow(max(v.rgb, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), v.rgb)), v.a);
}
#endif
