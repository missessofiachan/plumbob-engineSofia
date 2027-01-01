struct SurfaceSample
{
    float3 lot;
    float2 wallNormal;
    float z;
    float soft;
    int cls;
    bool floorMesh;
};

static const int2 _2023[8] = { int2(-1, 1), int2(4, 1), int2(1, -1), int2(1, 4), int2(-1, 2), int2(4, 2), int2(2, -1), int2(2, 4) };
static const int2 _2496[8] = { int2(2, 0), int2(-2, 0), int2(0, 2), int2(0, -2), int2(2, 2), int2(-2, 2), int2(2, -2), int2(-2, -2) };

cbuffer Ambient : register(b0, space3)
{
    float4 ambient_view : packoffset(c0);
    float4 ambient_params : packoffset(c1);
    float4 ambient_light : packoffset(c2);
    float4 ambient_extent : packoffset(c3);
    float4 ambient_lamp : packoffset(c4);
    float4 ambient_contact : packoffset(c5);
    float4 ambient_frame : packoffset(c6);
    float4 ambient_sunLot : packoffset(c7);
    float4 ambient_clouds : packoffset(c8);
    float4 ambient_drift : packoffset(c9);
    float4 ambient_weather : packoffset(c10);
    float4 ambient_tone : packoffset(c11);
    float4 ambient_lamps[64] : packoffset(c12);
    float4 ambient_skyExtra : packoffset(c76);
    float4 ambient_shadowView : packoffset(c77);
    float4 ambient_dynShadowBounds : packoffset(c78);
    float4 ambient_voxShadowBounds : packoffset(c79);
    float4 ambient_roofShadowBounds : packoffset(c80);
    float4 ambient_casterZBounds : packoffset(c81);
    float4 ambient_sceneryShadowView : packoffset(c82);
    float4 ambient_previousView : packoffset(c83);
};

Texture2D<float4> depthMap : register(t1, space2);
SamplerState _depthMap_sampler : register(s1, space2);
Texture2D<float4> groundMap : register(t2, space2);
SamplerState _groundMap_sampler : register(s2, space2);
Texture2D<float4> builtSurfaceMap : register(t6, space2);
SamplerState _builtSurfaceMap_sampler : register(s6, space2);
Texture2D<float4> liftMap : register(t3, space2);
SamplerState _liftMap_sampler : register(s3, space2);
Texture2D<float4> simMaskMap : register(t4, space2);
SamplerState _simMaskMap_sampler : register(s4, space2);
Texture2D<float4> ambientMap : register(t0, space2);
SamplerState _ambientMap_sampler : register(s0, space2);
Texture2D<float4> previousLightMap : register(t5, space2);
SamplerState _previousLightMap_sampler : register(s5, space2);

static float4 gl_FragCoord;
static float4 color;

struct SPIRV_Cross_Input
{
    float4 gl_FragCoord : SV_Position;
};

struct SPIRV_Cross_Output
{
    float4 color : SV_Target0;
};

float mod(float x, float y)
{
    return x - y * floor(x / y);
}

float2 mod(float2 x, float2 y)
{
    return x - y * floor(x / y);
}

float3 mod(float3 x, float3 y)
{
    return x - y * floor(x / y);
}

float4 mod(float4 x, float4 y)
{
    return x - y * floor(x / y);
}

uint2 spvTextureSize(Texture2D<float4> Tex, uint Level, out uint Param)
{
    uint2 ret;
    Tex.GetDimensions(Level, ret.x, ret.y, Param);
    return ret;
}

float2 termShift(float s)
{
    return mod(floor(ambient_view.xy + 0.5f.xx), s.xx);
}

float2 termPixel(float2 texel, float s)
{
    float param = s;
    return (texel * s) + termShift(param);
}

float3 lotPoint(float2 scene, float key, bool terrain, float2 frame)
{
    float2 local = scene - frame;
    float _87;
    if (terrain)
    {
        _87 = ((16.0f * key) - local.y) / 40.0f;
    }
    else
    {
        _87 = ((16.0f * key) - local.y) / 52.799999237060546875f;
    }
    float h = _87;
    float _111;
    if (terrain)
    {
        _111 = key;
    }
    else
    {
        _111 = key - (0.800000011920928955078125f * h);
    }
    float s = _111;
    float u = local.x / 32.0f;
    return float3(0.5f * (s + u), 0.5f * (s - u), h);
}

SurfaceSample surfaceSampleAt(int2 pixel, bool hasLift, bool hasSimMask)
{
    SurfaceSample s;
    s.lot = 0.0f.xxx;
    s.wallNormal = 0.0f.xx;
    s.z = -100000.0f;
    s.soft = 0.0f;
    s.cls = -1;
    s.floorMesh = false;
    float depth = depthMap.Load(int3(pixel, 0)).x;
    bool terrain = depth >= 1.0f;
    float scale = max(ambient_view.z, 0.25f);
    float4 _372;
    if (hasLift)
    {
        _372 = liftMap.Load(int3(pixel, 0));
    }
    else
    {
        _372 = 0.0f.xxxx;
    }
    float4 lift = _372;
    bool _389;
    if (terrain)
    {
        _389 = lift.z <= 0.5f;
    }
    else
    {
        _389 = terrain;
    }
    if (_389)
    {
        int2 lim = max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0));
        int s1 = max(1, int(round(scale * 0.550000011920928955078125f)));
        int s2 = max(2, int(round(scale * 1.14999997615814208984375f)));
        float dL = min(depthMap.Load(int3(clamp(pixel - int2(s1, 0), int2(0, 0), lim), 0)).x, depthMap.Load(int3(clamp(pixel - int2(s2, 0), int2(0, 0), lim), 0)).x);
        if (dL < 1.0f)
        {
            float dR = min(depthMap.Load(int3(clamp(pixel + int2(s1, 0), int2(0, 0), lim), 0)).x, depthMap.Load(int3(clamp(pixel + int2(s2, 0), int2(0, 0), lim), 0)).x);
            float dU = min(depthMap.Load(int3(clamp(pixel - int2(0, s1), int2(0, 0), lim), 0)).x, depthMap.Load(int3(clamp(pixel - int2(0, s2), int2(0, 0), lim), 0)).x);
            float dD = min(depthMap.Load(int3(clamp(pixel + int2(0, s1), int2(0, 0), lim), 0)).x, depthMap.Load(int3(clamp(pixel + int2(0, s2), int2(0, 0), lim), 0)).x);
            bool _511 = max(dR, max(dU, dD)) < 1.0f;
            bool _520;
            if (_511)
            {
                _520 = abs(dL - dR) < 0.00179999996908009052276611328125f;
            }
            else
            {
                _520 = _511;
            }
            bool _528;
            if (_520)
            {
                _528 = abs(dU - dD) < 0.00179999996908009052276611328125f;
            }
            else
            {
                _528 = _520;
            }
            if (_528)
            {
                depth = 0.25f * (((dL + dR) + dU) + dD);
                terrain = false;
            }
        }
    }
    if (terrain)
    {
        depth = groundMap.Load(int3(pixel, 0)).x;
    }
    if (depth >= 1.0f)
    {
        return s;
    }
    float2 scene = ((float2(pixel) + 0.5f.xx) - ambient_view.xy) / scale.xx;
    float _571;
    if (terrain)
    {
        _571 = ambient_view.w;
    }
    else
    {
        _571 = 0.0f;
    }
    float key = ((0.62000000476837158203125f - depth) / 0.0030000000260770320892333984375f) + _571;
    float2 param = scene;
    float param_1 = key;
    bool param_2 = terrain;
    float2 param_3 = ambient_frame.xy;
    float3 surface = lotPoint(param, param_1, param_2, param_3);
    int cls = int(terrain);
    if (hasLift)
    {
        if (lift.z > 0.5f)
        {
            surface += (float3(1.25f, 1.25f, 1.0f) * lift.y);
            key = (surface.x + surface.y) + (0.800000011920928955078125f * surface.z);
            cls = 2;
        }
        else
        {
            bool _622 = !terrain;
            bool _629;
            if (_622)
            {
                _629 = lift.z < (-0.00200000009499490261077880859375f);
            }
            else
            {
                _629 = _622;
            }
            if (_629)
            {
                s.soft = clamp(-lift.z, 0.0f, 1.0f);
            }
        }
    }
    else
    {
        if (terrain)
        {
            key = (surface.x + surface.y) + (0.800000011920928955078125f * surface.z);
        }
    }
    if (cls == 0)
    {
        float4 built = builtSurfaceMap.Load(int3(pixel, 0));
        int kind = int((built.w * 4.0f) + 0.5f);
        s.floorMesh = kind == 1;
        if (kind == 2)
        {
            s.wallNormal = (built.xy * 2.0f) - 1.0f.xx;
        }
        if (hasSimMask)
        {
            s.soft = max(s.soft, simMaskMap.Load(int3(pixel, 0)).x * 0.64999997615814208984375f);
        }
    }
    s.lot = surface;
    s.z = key * 27.7128124237060546875f;
    s.cls = cls;
    return s;
}

bool reconstructPlane(SurfaceSample c, SurfaceSample l, SurfaceSample r, SurfaceSample u, SurfaceSample d, float scale, float pStep, out float3 outN)
{
    outN = float3(0.0f, 0.0f, 1.0f);
    float maxStep = ((0.300000011920928955078125f * pStep) / max(scale, 0.3499999940395355224609375f)) + 0.119999997317790985107421875f;
    bool _721 = l.cls == c.cls;
    bool _732;
    if (_721)
    {
        _732 = length(c.lot - l.lot) < maxStep;
    }
    else
    {
        _732 = _721;
    }
    bool lOk = _732;
    bool _738 = r.cls == c.cls;
    bool _749;
    if (_738)
    {
        _749 = length(r.lot - c.lot) < maxStep;
    }
    else
    {
        _749 = _738;
    }
    bool rOk = _749;
    bool _755 = u.cls == c.cls;
    bool _766;
    if (_755)
    {
        _766 = length(c.lot - u.lot) < maxStep;
    }
    else
    {
        _766 = _755;
    }
    bool uOk = _766;
    bool _772 = d.cls == c.cls;
    bool _783;
    if (_772)
    {
        _783 = length(d.lot - c.lot) < maxStep;
    }
    else
    {
        _783 = _772;
    }
    bool dOk = _783;
    if (!(((lOk && rOk) && uOk) && dOk))
    {
        return false;
    }
    float curvX = length((r.lot - c.lot) - (c.lot - l.lot));
    float curvY = length((d.lot - c.lot) - (c.lot - u.lot));
    if (max(curvX, curvY) > (0.07500000298023223876953125f * max(1.0f, pStep / max(scale, 1.0f))))
    {
        return false;
    }
    float3 cr = cross(r.lot - l.lot, d.lot - u.lot);
    float crLen = length(cr);
    if (crLen <= 9.9999999747524270787835121154785e-07f)
    {
        return false;
    }
    outN = cr / crLen.xxx;
    return true;
}

float effectiveDepthDelta(SurfaceSample here, SurfaceSample tap, bool isPlanar, float3 nLot, float2 deltaPx, float scale, float localTol)
{
    float2 turn = here.wallNormal - tap.wallNormal;
    if (dot(turn, turn) > 1.5f)
    {
        return 100000.0f;
    }
    float rawDz = abs(tap.z - here.z);
    if (here.floorMesh != tap.floorMesh)
    {
        return rawDz + (8.0f * localTol);
    }
    float minSoft = min(here.soft, tap.soft);
    bool _912;
    if (isPlanar)
    {
        _912 = tap.cls == here.cls;
    }
    else
    {
        _912 = isPlanar;
    }
    if (_912)
    {
        float planeDist = abs(dot(nLot, tap.lot - here.lot));
        float maxInPlane = (length(deltaPx) / (13.5f * max(scale, 0.25f))) + 0.119999997317790985107421875f;
        float excess3D = max(0.0f, length(tap.lot - here.lot) - maxInPlane);
        return ((planeDist * 2.150000095367431640625f) + (excess3D * 1.85000002384185791015625f)) * 27.7128124237060546875f;
    }
    bool _955 = here.cls >= 1;
    bool _961;
    if (_955)
    {
        _961 = tap.cls >= 1;
    }
    else
    {
        _961 = _955;
    }
    bool snowVsTerrain = _961;
    float _971;
    if ((tap.cls != here.cls) && (!snowVsTerrain))
    {
        _971 = (1.5499999523162841796875f * localTol) * (1.0f - smoothstep(0.100000001490116119384765625f, 0.550000011920928955078125f, minSoft));
    }
    else
    {
        _971 = 0.0f;
    }
    float clsPenalty = _971;
    bool _988 = min(here.cls, tap.cls) == 0;
    bool _997;
    if (_988)
    {
        _997 = max(here.cls, tap.cls) == 2;
    }
    else
    {
        _997 = _988;
    }
    if (_997)
    {
        clsPenalty = 8.0f * localTol;
    }
    return rawDz + clsPenalty;
}

float4 resolveLight(int2 pixel)
{
    int2 limit = int2(ambient_extent.xy) - int2(1, 1);
    if (any(bool2(pixel.x > limit.x, pixel.y > limit.y)))
    {
        return float4(0.5f, 0.5f, 0.5f, -1.0f);
    }
    uint _1027_dummy_parameter;
    bool hasLift = int2(spvTextureSize(liftMap, uint(0), _1027_dummy_parameter)).x > 1;
    uint _1033_dummy_parameter;
    bool hasSimMask = int2(spvTextureSize(simMaskMap, uint(0), _1033_dummy_parameter)).x > 1;
    float scale = max(ambient_view.z, 0.25f);
    float tolerance = lerp(3.2000000476837158203125f, 8.5f, clamp((1.5f - ambient_view.z) / 1.0f, 0.0f, 1.0f));
    float _1053;
    if (ambient_extent.w > 0.5f)
    {
        _1053 = ambient_extent.w;
    }
    else
    {
        _1053 = 1.0f;
    }
    float ambScale = _1053;
    float3 total = 0.0f.xxx;
    float weight = 0.0f;
    if (ambScale > 1.5f)
    {
        uint _1070_dummy_parameter;
        int2 ambLimit = int2(spvTextureSize(ambientMap, uint(0), _1070_dummy_parameter)) - int2(1, 1);
        float2 pCenter = float2(pixel) + 0.5f.xx;
        float param = ambScale;
        float2 ambCoord = ((pCenter - 0.5f.xx) - termShift(param)) / ambScale.xx;
        int2 baseAmb = int2(floor(ambCoord)) - int2(1, 1);
        float rMax = 1.96000003814697265625f * ambScale;
        float3 minC = 2.0f.xxx;
        float3 maxC = (-1.0f).xxx;
        float3 c00 = 0.5f.xxx;
        float3 c10 = 0.5f.xxx;
        float3 c01 = 0.5f.xxx;
        float3 c11 = 0.5f.xxx;
        float3 radTotal = 0.0f.xxx;
        float radWeight = 0.0f;
        float2 inv = 1.0f.xx / float2(ambLimit + int2(1, 1));
        float3 colors[16];
        for (int by = 0; by < 4; by += 2)
        {
            for (int bx = 0; bx < 4; bx += 2)
            {
                float2 uv = float2(baseAmb + int2(bx + 1, by + 1)) * inv;
                float4 r = ambientMap.GatherRed(_ambientMap_sampler, uv);
                float4 g = ambientMap.GatherGreen(_ambientMap_sampler, uv);
                float4 b = ambientMap.GatherBlue(_ambientMap_sampler, uv);
                int start = (by * 4) + bx;
                colors[start] = float3(r.w, g.w, b.w);
                colors[start + 1] = float3(r.z, g.z, b.z);
                colors[start + 4] = float3(r.x, g.x, b.x);
                colors[start + 5] = float3(r.y, g.y, b.y);
            }
        }
        for (int y = 0; y < 4; y++)
        {
            for (int x = 0; x < 4; x++)
            {
                int2 ambTap = clamp(baseAmb + int2(x, y), int2(0, 0), ambLimit);
                float3 v = colors[(y * 4) + x];
                minC = min(minC, v);
                maxC = max(maxC, v);
                if ((y == 1) && (x == 1))
                {
                    c00 = v;
                }
                else
                {
                    if ((y == 1) && (x == 2))
                    {
                        c10 = v;
                    }
                    else
                    {
                        if ((y == 2) && (x == 1))
                        {
                            c01 = v;
                        }
                        else
                        {
                            if ((y == 2) && (x == 2))
                            {
                                c11 = v;
                            }
                        }
                    }
                }
                float2 param_1 = float2(ambTap);
                float param_2 = ambScale;
                int2 fullTap = clamp(int2(termPixel(param_1, param_2)), int2(0, 0), limit);
                float uDist = clamp(1.0f - (length((float2(fullTap) + 0.5f.xx) - pCenter) / rMax), 0.0f, 1.0f);
                float sw = (uDist * uDist) * (3.0f - (2.0f * uDist));
                radTotal = mad(v, sw.xxx, radTotal);
                radWeight += sw;
            }
        }
        float2 biFrac = clamp(ambCoord - float2(baseAmb + int2(1, 1)), 0.0f.xx, 1.0f.xx);
        float3 biCol = lerp(lerp(c00, c10, biFrac.x.xxx), lerp(c01, c11, biFrac.x.xxx), biFrac.y.xxx);
        float3 span = maxC - minC;
        float maxSpan = max(span.x, max(span.y, span.z));
        float dC = depthMap.Load(int3(pixel, 0)).x;
        bool _1379;
        if (hasLift)
        {
            _1379 = liftMap.Load(int3(pixel, 0)).z > 0.5f;
        }
        else
        {
            _1379 = hasLift;
        }
        bool snow = _1379;
        if (maxSpan <= 0.0024999999441206455230712890625f)
        {
            bool _1386 = dC >= 1.0f;
            bool _1395;
            if (_1386)
            {
                _1395 = groundMap.Load(int3(pixel, 0)).x >= 1.0f;
            }
            else
            {
                _1395 = _1386;
            }
            if (_1395)
            {
                return float4(0.5f, 0.5f, 0.5f, -1.0f);
            }
            float _1401;
            if (snow)
            {
                _1401 = 2.0f;
            }
            else
            {
                _1401 = float(dC >= 1.0f);
            }
            return float4(biCol, _1401);
        }
        int2 pTL = clamp(pixel + int2(-3, -3), int2(0, 0), limit);
        int2 pTR = clamp(pixel + int2(3, -3), int2(0, 0), limit);
        int2 pBL = clamp(pixel + int2(-3, 3), int2(0, 0), limit);
        int2 pBR = clamp(pixel + int2(3, 3), int2(0, 0), limit);
        float dTL = depthMap.Load(int3(pTL, 0)).x;
        float dTR = depthMap.Load(int3(pTR, 0)).x;
        float dBL = depthMap.Load(int3(pBL, 0)).x;
        float dBR = depthMap.Load(int3(pBR, 0)).x;
        if (min(dC, min(min(dTL, dTR), min(dBL, dBR))) >= 1.0f)
        {
            float gC = groundMap.Load(int3(pixel, 0)).x;
            if (gC >= 1.0f)
            {
                return float4(0.5f, 0.5f, 0.5f, -1.0f);
            }
            float gTL = groundMap.Load(int3(pTL, 0)).x;
            float gBR = groundMap.Load(int3(pBR, 0)).x;
            if ((max(abs(gTL - gC), abs(gBR - gC)) < 0.00120000005699694156646728515625f) && (radWeight > 9.9999997473787516355514526367188e-05f))
            {
                return float4(radTotal / radWeight.xxx, snow ? 2.0f : 1.0f);
            }
        }
        else
        {
            bool _1529 = maxSpan <= 0.008000000379979610443115234375f;
            bool _1542;
            if (_1529)
            {
                _1542 = max(dC, max(max(dTL, dTR), max(dBL, dBR))) < 1.0f;
            }
            else
            {
                _1542 = _1529;
            }
            bool _1554;
            if (_1542)
            {
                _1554 = abs((0.5f * (dTL + dBR)) - dC) < 0.00011999999696854501962661743164062f;
            }
            else
            {
                _1554 = _1542;
            }
            bool _1565;
            if (_1554)
            {
                _1565 = abs((0.5f * (dTR + dBL)) - dC) < 0.00011999999696854501962661743164062f;
            }
            else
            {
                _1565 = _1554;
            }
            bool _1579;
            if (_1565)
            {
                _1579 = max(abs(dBR - dTL), abs(dBL - dTR)) < 0.00200000009499490261077880859375f;
            }
            else
            {
                _1579 = _1565;
            }
            bool _1595;
            if (_1579)
            {
                bool _1583 = !hasSimMask;
                bool _1594;
                if (!_1583)
                {
                    _1594 = simMaskMap.Load(int3(pixel, 0)).x <= 0.001000000047497451305389404296875f;
                }
                else
                {
                    _1594 = _1583;
                }
                _1595 = _1594;
            }
            else
            {
                _1595 = _1579;
            }
            if (_1595 && (radWeight > 9.9999997473787516355514526367188e-05f))
            {
                if (!hasLift)
                {
                    return float4(radTotal / radWeight.xxx, 0.0f);
                }
                float4 lC = liftMap.Load(int3(pixel, 0));
                float4 lTL = liftMap.Load(int3(pTL, 0));
                float4 lBR = liftMap.Load(int3(pBR, 0));
                bool _1631 = lC.z <= 0.5f;
                bool _1637;
                if (_1631)
                {
                    _1637 = lTL.z <= 0.5f;
                }
                else
                {
                    _1637 = _1631;
                }
                bool _1643;
                if (_1637)
                {
                    _1643 = lBR.z <= 0.5f;
                }
                else
                {
                    _1643 = _1637;
                }
                if (_1643)
                {
                    return float4(radTotal / radWeight.xxx, 0.0f);
                }
                bool _1657 = lC.z > 0.5f;
                bool _1663;
                if (_1657)
                {
                    _1663 = lTL.z > 0.5f;
                }
                else
                {
                    _1663 = _1657;
                }
                bool _1669;
                if (_1663)
                {
                    _1669 = lBR.z > 0.5f;
                }
                else
                {
                    _1669 = _1663;
                }
                bool _1687;
                if (_1669)
                {
                    _1687 = max(abs(lTL.y - lC.y), abs(lBR.y - lC.y)) < 0.0599999986588954925537109375f;
                }
                else
                {
                    _1687 = _1669;
                }
                if (_1687)
                {
                    return float4(radTotal / radWeight.xxx, 2.0f);
                }
            }
        }
        int2 param_3 = pixel;
        bool param_4 = hasLift;
        bool param_5 = hasSimMask;
        SurfaceSample here = surfaceSampleAt(param_3, param_4, param_5);
        if (here.cls < 0)
        {
            return float4(0.5f, 0.5f, 0.5f, -1.0f);
        }
        int _1717;
        if (here.cls == 0)
        {
            _1717 = max(1, int(ceil(scale * 1.14999997615814208984375f)));
        }
        else
        {
            _1717 = 1;
        }
        int pStep = _1717;
        int2 param_6 = clamp(pixel + int2(-pStep, 0), int2(0, 0), limit);
        bool param_7 = hasLift;
        bool param_8 = hasSimMask;
        SurfaceSample sL = surfaceSampleAt(param_6, param_7, param_8);
        int2 param_9 = clamp(pixel + int2(pStep, 0), int2(0, 0), limit);
        bool param_10 = hasLift;
        bool param_11 = hasSimMask;
        SurfaceSample sR = surfaceSampleAt(param_9, param_10, param_11);
        int2 param_12 = clamp(pixel + int2(0, -pStep), int2(0, 0), limit);
        bool param_13 = hasLift;
        bool param_14 = hasSimMask;
        SurfaceSample sU = surfaceSampleAt(param_12, param_13, param_14);
        int2 param_15 = clamp(pixel + int2(0, pStep), int2(0, 0), limit);
        bool param_16 = hasLift;
        bool param_17 = hasSimMask;
        SurfaceSample sD = surfaceSampleAt(param_15, param_16, param_17);
        SurfaceSample param_18 = here;
        SurfaceSample param_19 = sL;
        SurfaceSample param_20 = sR;
        SurfaceSample param_21 = sU;
        SurfaceSample param_22 = sD;
        float param_23 = scale;
        float param_24 = float(pStep);
        float3 param_25;
        bool _1799 = reconstructPlane(param_18, param_19, param_20, param_21, param_22, param_23, param_24, param_25);
        float3 nLot = param_25;
        bool isPlanar = _1799;
        float bestDz = 1000000000.0f;
        float maxTapZ = -1000000000.0f;
        float bestLuma = -1.0f;
        float3 bestColor = 0.5f.xxx;
        float3 brightColor = c00;
        float _1954;
        for (int y_1 = 0; y_1 < 4; y_1++)
        {
            for (int x_1 = 0; x_1 < 4; x_1++)
            {
                int2 ambTap_1 = clamp(baseAmb + int2(x_1, y_1), int2(0, 0), ambLimit);
                float2 param_26 = float2(ambTap_1);
                float param_27 = ambScale;
                int2 fullTap_1 = clamp(int2(termPixel(param_26, param_27)), int2(0, 0), limit);
                float2 fullCenter = float2(fullTap_1) + 0.5f.xx;
                float2 delta = fullCenter - pCenter;
                float uDist_1 = clamp(1.0f - (length(delta) / rMax), 0.0f, 1.0f);
                if (uDist_1 <= 0.0f)
                {
                    continue;
                }
                int2 param_28 = fullTap_1;
                bool param_29 = hasLift;
                bool param_30 = hasSimMask;
                SurfaceSample tap = surfaceSampleAt(param_28, param_29, param_30);
                if (tap.cls < 0)
                {
                    continue;
                }
                float3 tapCol = ambientMap.Load(int3(ambTap_1, 0)).xyz;
                float localTol = tolerance + (22.0f * smoothstep(0.100000001490116119384765625f, 0.64999997615814208984375f, min(here.soft, tap.soft)));
                SurfaceSample param_31 = here;
                SurfaceSample param_32 = tap;
                bool param_33 = isPlanar;
                float3 param_34 = nLot;
                float2 param_35 = delta;
                float param_36 = scale;
                float param_37 = localTol;
                float dz = effectiveDepthDelta(param_31, param_32, param_33, param_34, param_35, param_36, param_37);
                maxTapZ = max(maxTapZ, tap.z);
                float lum = dot(tapCol, float3(0.2125999927520751953125f, 0.715200006961822509765625f, 0.072200000286102294921875f));
                if (lum > bestLuma)
                {
                    bestLuma = lum;
                    brightColor = tapCol;
                }
                if (dz < bestDz)
                {
                    bestDz = dz;
                    bestColor = tapCol;
                }
                float spatialW = (uDist_1 * uDist_1) * (3.0f - (2.0f * uDist_1));
                bool _1947 = here.cls == 0;
                bool _1953;
                if (_1947)
                {
                    _1953 = tap.cls == 0;
                }
                else
                {
                    _1953 = _1947;
                }
                if (_1953)
                {
                    _1954 = (0.2800000011920928955078125f * smoothstep(0.60000002384185791015625f, 0.89999997615814208984375f, uDist_1)) * (1.0f - smoothstep(5.0f, 18.0f, dz));
                }
                else
                {
                    _1954 = 0.0f;
                }
                float creaseAA = _1954;
                float w = max(exp((-dz) / localTol), creaseAA) * spatialW;
                total += (tapCol * w);
                weight += w;
            }
        }
        if (weight < 0.0500000007450580596923828125f)
        {
            float rOuter = 2.849999904632568359375f * ambScale;
            for (int i = 0; i < 8; i++)
            {
                int2 ambTap_2 = clamp(baseAmb + _2023[i], int2(0, 0), ambLimit);
                float2 param_38 = float2(ambTap_2);
                float param_39 = ambScale;
                int2 fullTap_2 = clamp(int2(termPixel(param_38, param_39)), int2(0, 0), limit);
                float2 fullCenter_1 = float2(fullTap_2) + 0.5f.xx;
                float2 delta_1 = fullCenter_1 - pCenter;
                float uDist_2 = clamp(1.0f - (length(delta_1) / rOuter), 0.0f, 1.0f);
                if (uDist_2 <= 0.0f)
                {
                    continue;
                }
                int2 param_40 = fullTap_2;
                bool param_41 = hasLift;
                bool param_42 = hasSimMask;
                SurfaceSample tap_1 = surfaceSampleAt(param_40, param_41, param_42);
                if (tap_1.cls < 0)
                {
                    continue;
                }
                float localTol_1 = tolerance + (22.0f * smoothstep(0.100000001490116119384765625f, 0.64999997615814208984375f, min(here.soft, tap_1.soft)));
                SurfaceSample param_43 = here;
                SurfaceSample param_44 = tap_1;
                bool param_45 = isPlanar;
                float3 param_46 = nLot;
                float2 param_47 = delta_1;
                float param_48 = scale;
                float param_49 = localTol_1;
                float dz_1 = effectiveDepthDelta(param_43, param_44, param_45, param_46, param_47, param_48, param_49);
                float3 tapCol_1 = ambientMap.Load(int3(ambTap_2, 0)).xyz;
                maxTapZ = max(maxTapZ, tap_1.z);
                if (dz_1 < bestDz)
                {
                    bestDz = dz_1;
                    bestColor = tapCol_1;
                }
                float w_1 = exp((-dz_1) / localTol_1) * ((uDist_2 * uDist_2) * (3.0f - (2.0f * uDist_2)));
                total += (tapCol_1 * w_1);
                weight += w_1;
            }
        }
        bool3 _2156 = ((here.z - maxTapZ) > (2.5f * tolerance)).xxx;
        float3 fallbackCol = float3(_2156.x ? brightColor.x : bestColor.x, _2156.y ? brightColor.y : bestColor.y, _2156.z ? brightColor.z : bestColor.z);
        float3 _2161;
        if (weight > 9.9999997473787516355514526367188e-05f)
        {
            _2161 = total / weight.xxx;
        }
        else
        {
            _2161 = fallbackCol;
        }
        float3 resolved = _2161;
        return float4(resolved, float(here.cls));
    }
    int2 param_50 = pixel;
    bool param_51 = hasLift;
    bool param_52 = hasSimMask;
    SurfaceSample here_1 = surfaceSampleAt(param_50, param_51, param_52);
    if (here_1.cls < 0)
    {
        return float4(0.5f, 0.5f, 0.5f, -1.0f);
    }
    int gIdx = 0;
    SurfaceSample grid[9];
    SurfaceSample _2222;
    for (int y_2 = -1; y_2 <= 1; y_2++)
    {
        for (int x_2 = -1; x_2 <= 1; x_2++)
        {
            int _2215 = gIdx;
            gIdx = _2215 + 1;
            if ((x_2 == 0) && (y_2 == 0))
            {
                _2222 = here_1;
            }
            else
            {
                int2 param_53 = clamp(pixel + int2(x_2, y_2), int2(0, 0), limit);
                bool param_54 = hasLift;
                bool param_55 = hasSimMask;
                _2222 = surfaceSampleAt(param_53, param_54, param_55);
            }
            grid[_2215] = _2222;
        }
    }
    int _2250;
    if (here_1.cls == 0)
    {
        _2250 = max(1, int(ceil(scale * 1.14999997615814208984375f)));
    }
    else
    {
        _2250 = 1;
    }
    int pStep1 = _2250;
    bool _2263;
    float3 nLot_1;
    if (pStep1 == 1)
    {
        SurfaceSample param_56 = here_1;
        SurfaceSample param_57 = grid[3];
        SurfaceSample param_58 = grid[5];
        SurfaceSample param_59 = grid[1];
        SurfaceSample param_60 = grid[7];
        float param_61 = scale;
        float param_62 = 1.0f;
        float3 param_63;
        bool _2286 = reconstructPlane(param_56, param_57, param_58, param_59, param_60, param_61, param_62, param_63);
        nLot_1 = param_63;
        _2263 = _2286;
    }
    else
    {
        int2 param_64 = clamp(pixel + int2(-pStep1, 0), int2(0, 0), limit);
        bool param_65 = hasLift;
        bool param_66 = hasSimMask;
        int2 param_67 = clamp(pixel + int2(pStep1, 0), int2(0, 0), limit);
        bool param_68 = hasLift;
        bool param_69 = hasSimMask;
        int2 param_70 = clamp(pixel + int2(0, -pStep1), int2(0, 0), limit);
        bool param_71 = hasLift;
        bool param_72 = hasSimMask;
        int2 param_73 = clamp(pixel + int2(0, pStep1), int2(0, 0), limit);
        bool param_74 = hasLift;
        bool param_75 = hasSimMask;
        SurfaceSample param_76 = here_1;
        SurfaceSample param_77 = surfaceSampleAt(param_64, param_65, param_66);
        SurfaceSample param_78 = surfaceSampleAt(param_67, param_68, param_69);
        SurfaceSample param_79 = surfaceSampleAt(param_70, param_71, param_72);
        SurfaceSample param_80 = surfaceSampleAt(param_73, param_74, param_75);
        float param_81 = scale;
        float param_82 = float(pStep1);
        float3 param_83;
        bool _2351 = reconstructPlane(param_76, param_77, param_78, param_79, param_80, param_81, param_82, param_83);
        nLot_1 = param_83;
        _2263 = _2351;
    }
    bool isPlanar_1 = _2263;
    float _2358;
    if (here_1.cls == 0)
    {
        _2358 = max(tolerance * 2.099999904632568359375f, 9.5f);
    }
    else
    {
        _2358 = tolerance;
    }
    float baseTol1 = _2358;
    gIdx = 0;
    for (int y_3 = -1; y_3 <= 1; y_3++)
    {
        for (int x_3 = -1; x_3 <= 1; x_3++)
        {
            int2 tapPx = clamp(pixel + int2(x_3, y_3), int2(0, 0), limit);
            int _2394 = gIdx;
            gIdx = _2394 + 1;
            SurfaceSample tap_2 = grid[_2394];
            if (tap_2.cls < 0)
            {
                continue;
            }
            float localTol_2 = baseTol1 + (22.0f * smoothstep(0.100000001490116119384765625f, 0.64999997615814208984375f, min(here_1.soft, tap_2.soft)));
            SurfaceSample param_84 = here_1;
            SurfaceSample param_85 = tap_2;
            bool param_86 = isPlanar_1;
            float3 param_87 = nLot_1;
            float2 param_88 = float2(float(x_3), float(y_3));
            float param_89 = scale;
            float param_90 = localTol_2;
            float dz_2 = effectiveDepthDelta(param_84, param_85, param_86, param_87, param_88, param_89, param_90);
            float w_2 = exp((-dz_2) / localTol_2) * exp((-float((x_3 * x_3) + (y_3 * y_3))) / 2.599999904632568359375f);
            total += (ambientMap.Load(int3(tapPx, 0)).xyz * w_2);
            weight += w_2;
        }
    }
    float outerFade = smoothstep(1.14999997615814208984375f, 1.64999997615814208984375f, ambient_view.z);
    if (outerFade > 0.001000000047497451305389404296875f)
    {
        for (int i_1 = 0; i_1 < 8; i_1++)
        {
            float d2 = float((_2496[i_1].x * _2496[i_1].x) + (_2496[i_1].y * _2496[i_1].y));
            float outerSpatial = outerFade * exp((-d2) / 3.400000095367431640625f);
            int2 tapPx_1 = clamp(pixel + _2496[i_1], int2(0, 0), limit);
            int2 param_91 = tapPx_1;
            bool param_92 = hasLift;
            bool param_93 = hasSimMask;
            SurfaceSample tap_3 = surfaceSampleAt(param_91, param_92, param_93);
            if (tap_3.cls < 0)
            {
                continue;
            }
            float localTol_3 = baseTol1 + (22.0f * smoothstep(0.100000001490116119384765625f, 0.64999997615814208984375f, min(here_1.soft, tap_3.soft)));
            SurfaceSample param_94 = here_1;
            SurfaceSample param_95 = tap_3;
            bool param_96 = isPlanar_1;
            float3 param_97 = nLot_1;
            float2 param_98 = float2(_2496[i_1]);
            float param_99 = scale;
            float param_100 = localTol_3;
            float dz_3 = effectiveDepthDelta(param_94, param_95, param_96, param_97, param_98, param_99, param_100);
            float w_3 = exp((-dz_3) / localTol_3) * outerSpatial;
            total += (ambientMap.Load(int3(tapPx_1, 0)).xyz * w_3);
            weight += w_3;
        }
    }
    float3 _2603;
    if (weight > 9.9999997473787516355514526367188e-05f)
    {
        _2603 = total / weight.xxx;
    }
    else
    {
        _2603 = ambientMap.Load(int3(pixel, 0)).xyz;
    }
    float3 outCol = _2603;
    return float4(outCol, float(here_1.cls));
}

bool sameSurface(int2 at, bool ground, float depth, float4 surface, float reach)
{
    float other = depthMap.Load(int3(at, 0)).x;
    if ((other >= 1.0f) != ground)
    {
        return false;
    }
    if (ground)
    {
        other = groundMap.Load(int3(at, 0)).x;
    }
    bool _201 = abs(other - depth) <= reach;
    bool _217;
    if (_201)
    {
        float4 _211 = abs(builtSurfaceMap.Load(int3(at, 0)) - surface);
        _217 = all(bool4(_211.x < 0.119999997317790985107421875f.xxxx.x, _211.y < 0.119999997317790985107421875f.xxxx.y, _211.z < 0.119999997317790985107421875f.xxxx.z, _211.w < 0.119999997317790985107421875f.xxxx.w));
    }
    else
    {
        _217 = _201;
    }
    return _217;
}

float2 surfaceInterior(int2 pixel, int2 limit)
{
    float4 surface = builtSurfaceMap.Load(int3(pixel, 0));
    float depth = depthMap.Load(int3(pixel, 0)).x;
    bool ground = depth >= 1.0f;
    if (ground)
    {
        depth = groundMap.Load(int3(pixel, 0)).x;
    }
    float reach = 0.0030000000260770320892333984375f * (0.119999997317790985107421875f + (0.100000001490116119384765625f / max(ambient_view.z, 0.25f)));
    float2 offset = 0.0f.xx;
    int2 param = min((pixel + int2(1, 0)), limit);
    bool param_1 = ground;
    float param_2 = depth;
    float4 param_3 = surface;
    float param_4 = reach;
    if (sameSurface(param, param_1, param_2, param_3, param_4))
    {
        offset.x += 1.0f;
    }
    int2 param_5 = max((pixel - int2(1, 0)), int2(0, 0));
    bool param_6 = ground;
    float param_7 = depth;
    float4 param_8 = surface;
    float param_9 = reach;
    if (sameSurface(param_5, param_6, param_7, param_8, param_9))
    {
        offset.x -= 1.0f;
    }
    int2 param_10 = min((pixel + int2(0, 1)), limit);
    bool param_11 = ground;
    float param_12 = depth;
    float4 param_13 = surface;
    float param_14 = reach;
    if (sameSurface(param_10, param_11, param_12, param_13, param_14))
    {
        offset.y += 1.0f;
    }
    int2 param_15 = max((pixel - int2(0, 1)), int2(0, 0));
    bool param_16 = ground;
    float param_17 = depth;
    float4 param_18 = surface;
    float param_19 = reach;
    if (sameSurface(param_15, param_16, param_17, param_18, param_19))
    {
        offset.y -= 1.0f;
    }
    return offset;
}

void frag_main()
{
    int2 param = int2(gl_FragCoord.xy);
    color = resolveLight(param);
    bool _2639 = ambient_previousView.z <= 0.0f;
    bool _2647;
    if (!_2639)
    {
        _2647 = color.w < 0.0f;
    }
    else
    {
        _2647 = _2639;
    }
    bool _2654;
    if (!_2647)
    {
        _2654 = color.w > 1.0f;
    }
    else
    {
        _2654 = _2647;
    }
    if (_2654)
    {
        return;
    }
    int2 param_1 = int2(gl_FragCoord.xy);
    int2 param_2 = int2(ambient_extent.xy) - int2(1, 1);
    float2 inside = surfaceInterior(param_1, param_2);
    float2 scene = ((gl_FragCoord.xy + inside) - ambient_view.xy) / ambient_view.z.xx;
    float2 previousPx = (scene * ambient_previousView.z) + ambient_previousView.xy;
    bool _2696 = any(bool2(previousPx.x < 0.5f.xx.x, previousPx.y < 0.5f.xx.y));
    bool _2708;
    if (!_2696)
    {
        float2 _2705 = ambient_extent.xy - 0.5f.xx;
        _2708 = any(bool2(previousPx.x > _2705.x, previousPx.y > _2705.y));
    }
    else
    {
        _2708 = _2696;
    }
    if (_2708)
    {
        return;
    }
    uint _2714_dummy_parameter;
    bool _2716 = int2(spvTextureSize(simMaskMap, uint(0), _2714_dummy_parameter)).x > 1;
    bool _2727;
    if (_2716)
    {
        _2727 = simMaskMap.Load(int3(int2(gl_FragCoord.xy), 0)).x > 0.0f;
    }
    else
    {
        _2727 = _2716;
    }
    if (_2727)
    {
        return;
    }
    float4 history = previousLightMap.SampleLevel(_previousLightMap_sampler, previousPx / ambient_extent.xy, 0.0f);
    if (abs(history.w - color.w) > 0.100000001490116119384765625f)
    {
        return;
    }
    float3 delta = history.xyz - color.xyz;
    float difference = max(max(abs(delta.x), abs(delta.y)), abs(delta.z));
    float4 _2775 = color;
    float3 _2777 = _2775.xyz + (delta * (0.920000016689300537109375f * (1.0f - smoothstep(0.0599999986588954925537109375f, 0.25f, difference))));
    color.x = _2777.x;
    color.y = _2777.y;
    color.z = _2777.z;
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.color = color;
    return stage_output;
}
