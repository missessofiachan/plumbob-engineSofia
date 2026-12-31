    vec3 pLamp = vec3(p.xy, (here.x + here.y + 0.8 * here.z) * DEPTH_UNIT);
    float lampWrap = mix(max(0.36, 0.78 * isObjectSprite), 0.38, onAvatarMask);
    vec3 spriteLampNormal = normalize(mix(nSurf, vec3(0.0, 0.0, 1.0), lampWrap));
    vec3 lampNormal = centre.w > 0.25 ? nSurf : normalize(mix(spriteLampNormal, nSurf, onLevel2Floor));
    if (centre.w > 0.25 && kind != 2 && onGround > 0.5)
        lampNormal = groundLampNormal(pixel, lampNormal);
