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
    uint4 ambient_casterRows[64] : packoffset(c12);
    float4 ambient_skyExtra : packoffset(c76);
    float4 ambient_shadowView : packoffset(c77);
    float4 ambient_dynShadowBounds : packoffset(c78);
    float4 ambient_voxShadowBounds : packoffset(c79);
    float4 ambient_roofShadowBounds : packoffset(c80);
    float4 ambient_casterZBounds : packoffset(c81);
    float4 ambient_sceneryShadowView : packoffset(c82);
    float4 ambient_previousView : packoffset(c83);
    uint4 ambient_rayRows[64] : packoffset(c84);
};

Texture2D<float4> depthMap : register(t0, space2);
SamplerState _depthMap_sampler : register(s0, space2);
Texture2D<float4> groundMap : register(t1, space2);
SamplerState _groundMap_sampler : register(s1, space2);
Texture2D<float4> indoorMap : register(t2, space2);
SamplerState _indoorMap_sampler : register(s2, space2);
Texture2D<float4> overheadMap : register(t4, space2);
SamplerState _overheadMap_sampler : register(s4, space2);
Texture2D<float4> contactMap : register(t11, space2);
SamplerState _contactMap_sampler : register(s11, space2);
Texture2D<float4> voxelMap : register(t6, space2);
SamplerState _voxelMap_sampler : register(s6, space2);
Texture2D<float4> sceneryDepthMap : register(t8, space2);
SamplerState _sceneryDepthMap_sampler : register(s8, space2);
Texture2D<float4> sceneryCoverageMap : register(t10, space2);
SamplerState _sceneryCoverageMap_sampler : register(s10, space2);
Texture2D<float4> worldDepthMap : register(t5, space2);
SamplerState _worldDepthMap_sampler : register(s5, space2);
Texture2D<float4> simMaskMap : register(t7, space2);
SamplerState _simMaskMap_sampler : register(s7, space2);
Texture2D<float4> liftMap : register(t3, space2);
SamplerState _liftMap_sampler : register(s3, space2);
Texture2D<float4> keyMap : register(t12, space2);
SamplerState _keyMap_sampler : register(s12, space2);
Texture2D<float4> builtSurfaceMap : register(t9, space2);
SamplerState _builtSurfaceMap_sampler : register(s9, space2);

static float4 gl_FragCoord;
static float4 surface;
static float4 color;

struct SPIRV_Cross_Input
{
    float4 gl_FragCoord : SV_Position;
};

struct SPIRV_Cross_Output
{
    float4 color : SV_Target0;
    float4 surface : SV_Target1;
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

float4 bytesFromTarget(float4 v)
{
    return float4(lerp(v.xyz * 12.9200000762939453125f, (pow(max(v.xyz, 9.9999999747524270787835121154785e-07f.xxx), 0.4166666567325592041015625f.xxx) * 1.05499994754791259765625f) - 0.054999999701976776123046875f.xxx, step(0.003130800090730190277099609375f.xxx, v.xyz)), v.w);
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

float4 surfaceKeyAt(int2 texel, float s)
{
    float2 param = float2(texel);
    float param_1 = s;
    int2 at = clamp(int2(floor(termPixel(param, param_1))), int2(0, 0), max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0)));
    uint depth = uint(min(depthMap.Load(int3(at, 0)).x * 1048576.0f, 1048575.0f));
    uint _10439_dummy_parameter;
    float _10442;
    if (int2(spvTextureSize(simMaskMap, uint(0), _10439_dummy_parameter)).x > 1)
    {
        _10442 = simMaskMap.Load(int3(at, 0)).x;
    }
    else
    {
        _10442 = 0.0f;
    }
    float cover = _10442;
    uint _10456_dummy_parameter;
    float4 _10459;
    if (int2(spvTextureSize(liftMap, uint(0), _10456_dummy_parameter)).x > 1)
    {
        _10459 = liftMap.Load(int3(at, 0));
    }
    else
    {
        _10459 = 0.0f.xxxx;
    }
    float4 snow = _10459;
    uint rest = (uint((cover * 127.0f) + 0.5f) + (131u * uint(max(0.0f, dot(snow, float4(1.0f, 2.0f, 4.0f, 8.0f)) + 16.0f) * 50.0f))) & 4095u;
    return float4(uint4(depth, depth >> uint(8), (depth >> uint(16)) | (rest << uint(4)), rest >> uint(4)) & uint4(255u, 255u, 255u, 255u)) / 255.0f.xxxx;
}

bool keyChanged(int2 texel, float s)
{
    uint _10512_dummy_parameter;
    float4 param = keyMap.Load(int3(clamp(texel, int2(0, 0), int2(spvTextureSize(keyMap, uint(0), _10512_dummy_parameter)) - int2(1, 1)), 0));
    float4 kept = bytesFromTarget(param);
    int2 param_1 = texel;
    float param_2 = s;
    float4 _10527 = abs(kept - surfaceKeyAt(param_1, param_2));
    return any(bool4(_10527.x > 0.00196078442968428134918212890625f.xxxx.x, _10527.y > 0.00196078442968428134918212890625f.xxxx.y, _10527.z > 0.00196078442968428134918212890625f.xxxx.z, _10527.w > 0.00196078442968428134918212890625f.xxxx.w));
}

bool surfaceKept(int2 texel)
{
    uint _10536_dummy_parameter;
    if (int2(spvTextureSize(keyMap, uint(0), _10536_dummy_parameter)).x <= 1)
    {
        return false;
    }
    float _10546;
    if (ambient_extent.w > 0.5f)
    {
        _10546 = ambient_extent.w;
    }
    else
    {
        _10546 = 1.0f;
    }
    float s = _10546;
    int2 param = texel;
    float param_1 = s;
    if (keyChanged(param, param_1))
    {
        return false;
    }
    float reach = max(5.5f, 2.599999904632568359375f * ambient_view.z) / s;
    int4 rings = int4(1, int(floor(reach)), int(ceil(reach)), int(ceil(2.0f * reach)));
    for (int i = 0; i < 4; i++)
    {
        int r = rings[i];
        if (r == 0)
        {
            continue;
        }
        int2 param_2 = texel + int2(r, 0);
        float param_3 = s;
        bool _10606 = keyChanged(param_2, param_3);
        bool _10618;
        if (!_10606)
        {
            int2 param_4 = texel - int2(r, 0);
            float param_5 = s;
            _10618 = keyChanged(param_4, param_5);
        }
        else
        {
            _10618 = _10606;
        }
        bool _10630;
        if (!_10618)
        {
            int2 param_6 = texel + int2(0, r);
            float param_7 = s;
            _10630 = keyChanged(param_6, param_7);
        }
        else
        {
            _10630 = _10618;
        }
        bool _10642;
        if (!_10630)
        {
            int2 param_8 = texel - int2(0, r);
            float param_9 = s;
            _10642 = keyChanged(param_8, param_9);
        }
        else
        {
            _10642 = _10630;
        }
        if (_10642)
        {
            return false;
        }
    }
    return true;
}

float4 positionAt(float2 pixel)
{
    int2 ip = clamp(int2(floor(pixel)), int2(0, 0), max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0)));
    float2 scene = ((float2(ip) + 0.5f.xx) - ambient_view.xy) / ambient_view.z.xx;
    float depth = depthMap.Load(int3(ip, 0)).x;
    if (depth < 1.0f)
    {
        return float4(scene, ((0.62000000476837158203125f - depth) / 0.0030000000260770320892333984375f) * 27.7128124237060546875f, 0.0f);
    }
    float ground = groundMap.Load(int3(ip, 0)).x;
    if (ground < 1.0f)
    {
        return float4(scene, (((0.62000000476837158203125f - ground) / 0.0030000000260770320892333984375f) + ambient_view.w) * 27.7128124237060546875f, 0.5f);
    }
    return float4(scene, -100000.0f, 1.0f);
}

float3 snowSurfaceOffset(float4 lift)
{
    float3 _1121;
    if (lift.z > 0.5f)
    {
        _1121 = float3(1.25f, 1.25f, 1.0f) * lift.y;
    }
    else
    {
        _1121 = 0.0f.xxx;
    }
    return _1121;
}

float closeSpritePinholesDepth(int2 fullPx, float rawDepth, float scale, int2 limitPx)
{
    int s1 = max(1, int(round(scale * 0.550000011920928955078125f)));
    int s2 = max(2, int(round(scale * 1.14999997615814208984375f)));
    float dL2 = min(depthMap.Load(int3(clamp(fullPx - int2(s1, 0), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx - int2(s2, 0), int2(0, 0), limitPx), 0)).x);
    if ((rawDepth >= 1.0f) && (dL2 >= 1.0f))
    {
        return rawDepth;
    }
    float dR2 = min(depthMap.Load(int3(clamp(fullPx + int2(s1, 0), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx + int2(s2, 0), int2(0, 0), limitPx), 0)).x);
    bool _698 = rawDepth >= 1.0f;
    bool _713;
    if (_698)
    {
        bool _702 = dR2 >= 1.0f;
        bool _712;
        if (!_702)
        {
            _712 = abs(dL2 - dR2) >= 0.00179999996908009052276611328125f;
        }
        else
        {
            _712 = _702;
        }
        _713 = _712;
    }
    else
    {
        _713 = _698;
    }
    if (_713)
    {
        return rawDepth;
    }
    float dU2 = min(depthMap.Load(int3(clamp(fullPx - int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx - int2(0, s2), int2(0, 0), limitPx), 0)).x);
    float dD2 = min(depthMap.Load(int3(clamp(fullPx + int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx + int2(0, s2), int2(0, 0), limitPx), 0)).x);
    if (rawDepth >= 1.0f)
    {
        bool _769 = max(dU2, dD2) < 1.0f;
        bool _777;
        if (_769)
        {
            _777 = abs(dU2 - dD2) < 0.00179999996908009052276611328125f;
        }
        else
        {
            _777 = _769;
        }
        if (_777)
        {
            return 0.25f * (((dL2 + dR2) + dU2) + dD2);
        }
        return rawDepth;
    }
    float dNW = depthMap.Load(int3(clamp(fullPx + int2(-s1, -s1), int2(0, 0), limitPx), 0)).x;
    float dSE = depthMap.Load(int3(clamp(fullPx + s1.xx, int2(0, 0), limitPx), 0)).x;
    float dNE = depthMap.Load(int3(clamp(fullPx + int2(s1, -s1), int2(0, 0), limitPx), 0)).x;
    float dSW = depthMap.Load(int3(clamp(fullPx + int2(-s1, s1), int2(0, 0), limitPx), 0)).x;
    float bridge = min(min(max(dL2, dR2), max(dU2, dD2)), min(max(dNW, dSE), max(dNE, dSW)));
    bool _860 = bridge < 1.0f;
    bool _868;
    if (_860)
    {
        _868 = (rawDepth - bridge) > 0.000349999987520277500152587890625f;
    }
    else
    {
        _868 = _860;
    }
    return _868 ? bridge : rawDepth;
}

float receiverDepth(int2 pixel, int2 limit, int kind, bool onSnow, inout float4 centre)
{
    float depth = depthMap.Load(int3(pixel, 0)).x;
    if ((centre.w > 0.25f) && (kind == 2))
    {
        depth = groundMap.Load(int3(pixel, 0)).x - (0.0030000000260770320892333984375f * ambient_view.w);
    }
    else
    {
        if ((!onSnow) && (kind != 1))
        {
            int2 param = pixel;
            float param_1 = depth;
            float param_2 = ambient_view.z;
            int2 param_3 = limit;
            depth = closeSpritePinholesDepth(param, param_1, param_2, param_3);
        }
    }
    if (depth < 1.0f)
    {
        centre.z = ((0.62000000476837158203125f - depth) / 0.0030000000260770320892333984375f) * 27.7128124237060546875f;
        centre.w = 0.0f;
    }
    return depth;
}

int indoorBandH(int2 size)
{
    if (size.x <= 1)
    {
        return 1;
    }
    int orient = int(ambient_clouds.z + 0.5f);
    int _1150;
    if ((orient & 1) == 0)
    {
        _1150 = int(ambient_drift.w + 0.5f);
    }
    else
    {
        _1150 = int(ambient_drift.z + 0.5f);
    }
    int hTiles = _1150;
    int margin = int(ambient_frame.w + 0.5f);
    int _1171;
    if (hTiles > 0)
    {
        _1171 = hTiles + (2 * margin);
    }
    else
    {
        _1171 = size.x;
    }
    return _1171;
}

int indoorStories(int2 size, int bandH)
{
    int _1187;
    if (size.x <= 1)
    {
        _1187 = 2;
    }
    else
    {
        _1187 = max(1, (size.y / (2 * bandH)));
    }
    return _1187;
}

int indoorStories()
{
    uint _1204_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1204_dummy_parameter));
    int2 param = size;
    int2 param_1 = size;
    int param_2 = indoorBandH(param);
    return indoorStories(param_1, param_2);
}

float3 lotPoint(float2 scene, float key, bool terrain, float2 frame)
{
    float2 local = scene - frame;
    float _433;
    if (terrain)
    {
        _433 = ((16.0f * key) - local.y) / 40.0f;
    }
    else
    {
        _433 = ((16.0f * key) - local.y) / 52.799999237060546875f;
    }
    float h = _433;
    float _457;
    if (terrain)
    {
        _457 = key;
    }
    else
    {
        _457 = key - (0.800000011920928955078125f * h);
    }
    float s = _457;
    float u = local.x / 32.0f;
    return float3(0.5f * (s + u), 0.5f * (s - u), h);
}

float3 wrappedNormal(float3 n)
{
    return normalize(lerp(n, float3(0.0f, 0.0f, 1.0f), 0.25f.xxx));
}

int4 indoorData(int2 at, int row, int width, int bandH)
{
    bool _1237 = width <= 1;
    bool _1244;
    if (!_1237)
    {
        _1244 = at.x < 0;
    }
    else
    {
        _1244 = _1237;
    }
    bool _1251;
    if (!_1244)
    {
        _1251 = at.y < 0;
    }
    else
    {
        _1251 = _1244;
    }
    bool _1259;
    if (!_1251)
    {
        _1259 = at.x >= width;
    }
    else
    {
        _1259 = _1251;
    }
    bool _1267;
    if (!_1259)
    {
        _1267 = at.y >= bandH;
    }
    else
    {
        _1267 = _1259;
    }
    if (_1267)
    {
        return int4(0, 0, 0, 0);
    }
    return int4((indoorMap.Load(int3(int2(at.x, at.y + (row * bandH)), 0)) * 255.0f) + 0.5f.xxxx);
}

int maskCatFast(int2 at, int cat, int row, int2 size, int bandH, int stories)
{
    if ((row < 0) || (row >= stories))
    {
        return 0;
    }
    if (cat >= 3)
    {
        int2 param = at;
        int param_1 = stories + row;
        int param_2 = size.x;
        int param_3 = bandH;
        return indoorData(param, param_1, param_2, param_3)[cat - 3];
    }
    int2 param_4 = at;
    int param_5 = row;
    int param_6 = size.x;
    int param_7 = bandH;
    return indoorData(param_4, param_5, param_6, param_7)[cat];
}

int maskCatAt(int2 at, int cat, int row)
{
    uint _1592_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1592_dummy_parameter));
    int2 param = size;
    int bandH = indoorBandH(param);
    int2 param_1 = size;
    int param_2 = bandH;
    int stories = indoorStories(param_1, param_2);
    int2 param_3 = at;
    int param_4 = cat;
    int param_5 = row;
    int2 param_6 = size;
    int param_7 = bandH;
    int param_8 = stories;
    return maskCatFast(param_3, param_4, param_5, param_6, param_7, param_8);
}

float floorHeight(int code, int row, float fallback)
{
    float _1620;
    if (code == 0)
    {
        _1620 = fallback;
    }
    else
    {
        _1620 = (ambient_contact.w + (float(row) * 2.9500000476837158203125f)) + (float(code - 1) / 8.0f);
    }
    return _1620;
}

float floorAt(int2 at, int row, float fallback)
{
    int2 param = at;
    int param_1 = 1;
    int param_2 = row;
    int param_3 = maskCatAt(param, param_1, param_2);
    int param_4 = row;
    float param_5 = fallback;
    return floorHeight(param_3, param_4, param_5);
}

float3 roomPoint(float3 lot, float4 built)
{
    bool _2111 = built.w > 0.100000001490116119384765625f;
    bool _2118;
    if (!_2111)
    {
        _2118 = built.x < 0.5f;
    }
    else
    {
        _2118 = _2111;
    }
    if (_2118)
    {
        return lot;
    }
    int row = int((built.y * 255.0f) + 0.5f);
    int2 param = int2(floor(lot.xy + ambient_frame.w.xx));
    int param_1 = 0;
    float param_2 = ambient_contact.w;
    float base = floorAt(param, param_1, param_2);
    return float3(lot.xy, min(lot.z, (base + (float(row + 1) * 2.9500000476837158203125f)) - 0.1500000059604644775390625f));
}

float groundAt(float2 pixel)
{
    int2 ip = clamp(int2(floor(pixel)), int2(0, 0), max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0)));
    float ground = groundMap.Load(int3(ip, 0)).x;
    float _1104;
    if (ground < 1.0f)
    {
        _1104 = (((0.62000000476837158203125f - ground) / 0.0030000000260770320892333984375f) + ambient_view.w) * 27.7128124237060546875f;
    }
    else
    {
        _1104 = -100000.0f;
    }
    return _1104;
}

float terrainBaseClamped(float2 _point, float fallback)
{
    float2 size = ambient_drift.zw;
    bool _2314 = size.x <= 0.0f;
    bool _2321;
    if (!_2314)
    {
        _2321 = size.y <= 0.0f;
    }
    else
    {
        _2321 = _2314;
    }
    if (_2321)
    {
        return fallback;
    }
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2334;
    if (orientation == 1)
    {
        _2334 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2348;
        if (orientation == 2)
        {
            _2348 = size - _point;
        }
        else
        {
            float2 _2357;
            if (orientation == 3)
            {
                _2357 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2357 = _point;
            }
            _2348 = _2357;
        }
        _2334 = _2348;
    }
    float2 source = _2334;
    uint _2376_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2376_dummy_parameter));
    bool _2383 = mapSize.y >= (mapSize.x * 2);
    bool _2389;
    if (_2383)
    {
        _2389 = mapSize.x > 1;
    }
    else
    {
        _2389 = _2383;
    }
    int2 _2390;
    if (_2389)
    {
        _2390 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2390 = mapSize;
    }
    int2 baseSize = _2390;
    if (baseSize.x <= 1)
    {
        return fallback;
    }
    float2 clamped = clamp(source, 0.0f.xx, max(size - 0.001000000047497451305389404296875f.xx, 0.0f.xx));
    float2 texelsPerTile = float2(baseSize) / max(size, 1.0f.xx);
    int2 at = clamp(int2(floor(clamped * texelsPerTile)), int2(0, 0), baseSize - int2(1, 1));
    int4 data = int4((overheadMap.Load(int3(at, 0)) * 255.0f) + 0.5f.xxxx);
    if (data.w == 0)
    {
        return fallback;
    }
    return float(((data.y * 256) + data.z) - 32768) / 256.0f;
}

float terrainBaseAt(float2 _point, float fallback)
{
    float2 size = ambient_drift.zw;
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2174;
    if (orientation == 1)
    {
        _2174 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2188;
        if (orientation == 2)
        {
            _2188 = size - _point;
        }
        else
        {
            float2 _2197;
            if (orientation == 3)
            {
                _2197 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2197 = _point;
            }
            _2188 = _2197;
        }
        _2174 = _2188;
    }
    float2 source = _2174;
    bool _2216 = any(bool2(source.x < 0.0f.xx.x, source.y < 0.0f.xx.y));
    bool _2224;
    if (!_2216)
    {
        _2224 = any(bool2(source.x >= size.x, source.y >= size.y));
    }
    else
    {
        _2224 = _2216;
    }
    if (_2224)
    {
        return fallback;
    }
    uint _2233_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2233_dummy_parameter));
    bool _2240 = mapSize.y >= (mapSize.x * 2);
    bool _2246;
    if (_2240)
    {
        _2246 = mapSize.x > 1;
    }
    else
    {
        _2246 = _2240;
    }
    int2 _2247;
    if (_2246)
    {
        _2247 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2247 = mapSize;
    }
    int2 baseSize = _2247;
    float2 texelsPerTile = float2(baseSize) / max(size, 1.0f.xx);
    int2 at = int2(floor(source * texelsPerTile));
    if (any(bool2(at.x >= baseSize.x, at.y >= baseSize.y)))
    {
        return fallback;
    }
    int4 data = int4((overheadMap.Load(int3(at, 0)) * 255.0f) + 0.5f.xxxx);
    if (data.w == 0)
    {
        return fallback;
    }
    return float(((data.y * 256) + data.z) - 32768) / 256.0f;
}

float riseAt(float2 pixel, float z)
{
    float2 param = pixel;
    float ground = groundAt(param);
    float2 param_1 = pixel + float2(0.0f, 4.0f);
    float below = groundAt(param_1);
    if ((ground < (-10000.0f)) || (below < (-10000.0f)))
    {
        return 0.0f;
    }
    float slope = ((below - ground) * ambient_view.z) / 4.0f;
    float _4954;
    if (slope > 0.100000001490116119384765625f)
    {
        _4954 = max(0.0f, (z - ground) / ((slope * 4.0f) / 3.0f));
    }
    else
    {
        _4954 = 0.0f;
    }
    return _4954;
}

float spriteFlatness(float2 pixel, float hereZ, float scale)
{
    float sxz = 0.0f;
    float sxx = 0.0f;
    float hxz = 0.0f;
    float hxx = 0.0f;
    for (int i = -3; i <= 3; i++)
    {
        if (i == 0)
        {
            continue;
        }
        float off = 2.0f * float(i);
        float2 param = pixel + float2(0.0f, off * scale);
        float4 v = positionAt(param);
        if (v.w < 0.25f)
        {
            float2 param_1 = v.xy;
            float param_2 = v.z / 27.7128124237060546875f;
            bool param_3 = false;
            float2 param_4 = ambient_frame.xy;
            float dz = lotPoint(param_1, param_2, param_3, param_4).z - hereZ;
            float w = 1.0f - smoothstep(0.100000001490116119384765625f, 0.180000007152557373046875f, abs(dz));
            sxz += ((w * off) * dz);
            sxx += ((w * off) * off);
        }
        float2 param_5 = pixel + float2(off * scale, 0.0f);
        float4 h = positionAt(param_5);
        if (h.w < 0.25f)
        {
            float2 param_6 = h.xy;
            float param_7 = h.z / 27.7128124237060546875f;
            bool param_8 = false;
            float2 param_9 = ambient_frame.xy;
            float dz_1 = lotPoint(param_6, param_7, param_8, param_9).z - hereZ;
            float w_1 = 1.0f - smoothstep(0.100000001490116119384765625f, 0.180000007152557373046875f, abs(dz_1));
            hxz += ((w_1 * off) * dz_1);
            hxx += ((w_1 * off) * off);
        }
    }
    float slope = 40.0f * max(abs(sxz) / max(sxx, 8.0f), abs(hxz) / max(hxx, 8.0f));
    return 1.0f - smoothstep(0.3499999940395355224609375f, 0.699999988079071044921875f, slope);
}

float matchArchWall(float3 rawHere, float2 sceneXY, float rawKey, float nSurfX, out float3 outWallPos, out float2 outWallN)
{
    outWallPos = rawHere;
    outWallN = 0.0f.xx;
    uint _3923_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _3923_dummy_parameter));
    if (mSize.x <= 1)
    {
        return 0.0f;
    }
    int2 param = mSize;
    int bandH = indoorBandH(param);
    int2 param_1 = mSize;
    int param_2 = bandH;
    int stories = indoorStories(param_1, param_2);
    float2 param_3 = sceneXY;
    float param_4 = rawKey + 0.14000000059604644775390625f;
    bool param_5 = false;
    float2 param_6 = ambient_frame.xy;
    float3 shifted = lotPoint(param_3, param_4, param_5, param_6);
    float2 atS = shifted.xy + ambient_frame.w.xx;
    float2 atR = rawHere.xy + ambient_frame.w.xx;
    int2 baseCell = int2(floor(atS - 0.5f.xx));
    float bestW = 0.0f;
    float bestScore = -100000.0f;
    float2 bestN = 0.707106769084930419921875f.xx;
    float2 snappedAt = atS;
    bool bestOverhangs = false;
    bool hasDiagonal = false;
    float2 diagonalAt = atS;
    float hasNx = step(0.1500000059604644775390625f, abs(nSurfX));
    float clampedNx = clamp(nSurfX, -0.75f, 0.75f);
    float _4067;
    int _4115;
    int _4122;
    int _4144;
    float _4165;
    float _4286;
    float _4307;
    float2 _4327;
    float2 _4334;
    float2 _4345;
    float2 _4361;
    float2 _4372;
    float2 _4379;
    bool _4536;
    float _4696;
    for (int cy = 0; cy <= 1; cy++)
    {
        for (int cx = 0; cx <= 1; cx++)
        {
            int2 cell = baseCell + int2(cx, cy);
            bool _4016 = cell.x < 0;
            bool _4023;
            if (!_4016)
            {
                _4023 = cell.y < 0;
            }
            else
            {
                _4023 = _4016;
            }
            bool _4032;
            if (!_4023)
            {
                _4032 = cell.x >= mSize.x;
            }
            else
            {
                _4032 = _4023;
            }
            bool _4040;
            if (!_4032)
            {
                _4040 = cell.y >= bandH;
            }
            else
            {
                _4040 = _4032;
            }
            if (_4040)
            {
                continue;
            }
            int2 param_7 = cell;
            int param_8 = 0;
            int param_9 = mSize.x;
            int param_10 = bandH;
            int4 baseCellData = indoorData(param_7, param_8, param_9, param_10);
            if ((baseCellData.w & 8) == 0)
            {
                continue;
            }
            int baseCode = baseCellData.y;
            if (baseCode == 0)
            {
                float2 param_11 = (float2(cell) + 0.5f.xx) - ambient_frame.w.xx;
                float param_12 = ambient_contact.w;
                _4067 = terrainBaseAt(param_11, param_12);
            }
            else
            {
                _4067 = ambient_contact.w + (float(baseCode - 1) / 8.0f);
            }
            float base0 = _4067;
            int rBase = clamp(int(floor((shifted.z - base0) / 2.9500000476837158203125f)), 0, stories - 1);
            int wBits = 0;
            for (int rOff = 0; rOff <= 2; rOff++)
            {
                if (rOff == 0)
                {
                    _4115 = rBase;
                }
                else
                {
                    if (rOff == 1)
                    {
                        _4122 = rBase - 1;
                    }
                    else
                    {
                        _4122 = rBase + 1;
                    }
                    _4115 = _4122;
                }
                int r = _4115;
                if ((r < 0) || (r >= stories))
                {
                    continue;
                }
                if (r == 0)
                {
                    _4144 = baseCode;
                }
                else
                {
                    int2 param_13 = cell;
                    int param_14 = 1;
                    int param_15 = r;
                    int2 param_16 = mSize;
                    int param_17 = bandH;
                    int param_18 = stories;
                    _4144 = maskCatFast(param_13, param_14, param_15, param_16, param_17, param_18);
                }
                int rowCode = _4144;
                if (rowCode == 0)
                {
                    _4165 = base0 + (float(r) * 2.9500000476837158203125f);
                }
                else
                {
                    _4165 = (ambient_contact.w + (float(r) * 2.9500000476837158203125f)) + (float(rowCode - 1) / 8.0f);
                }
                float floorZ = _4165;
                bool _4191 = shifted.z < (floorZ - 0.1599999964237213134765625f);
                bool _4202;
                if (!_4191)
                {
                    _4202 = shifted.z > ((floorZ + 2.9500000476837158203125f) + 0.07999999821186065673828125f);
                }
                else
                {
                    _4202 = _4191;
                }
                if (_4202)
                {
                    continue;
                }
                int2 param_19 = cell;
                int param_20 = 3;
                int param_21 = r;
                int2 param_22 = mSize;
                int param_23 = bandH;
                int param_24 = stories;
                int cellW = maskCatFast(param_19, param_20, param_21, param_22, param_23, param_24);
                if (shifted.z > (floorZ + 0.319999992847442626953125f))
                {
                    int upMask = (((cellW & 64) != 0) ? 3 : 0) | (((cellW & 128) != 0) ? 60 : 0);
                    cellW &= upMask;
                }
                wBits |= (cellW & 63);
            }
            if (wBits == 0)
            {
                continue;
            }
            float2 cMin = float2(cell);
            float2 cMax = cMin + 1.0f.xx;
            for (int d = 0; d < 4; d++)
            {
                if ((wBits & (1 << d)) == 0)
                {
                    continue;
                }
                bool2 _4281 = (d <= 1).xx;
                float2 wn = float2(_4281.x ? float2(1.0f, 0.0f).x : float2(0.0f, 1.0f).x, _4281.y ? float2(1.0f, 0.0f).y : float2(0.0f, 1.0f).y);
                if (d <= 1)
                {
                    _4286 = clamp(atS.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _4286 = clamp(atS.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pS = _4286;
                if (d <= 1)
                {
                    _4307 = clamp(atR.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _4307 = clamp(atR.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pR = _4307;
                if (d == 0)
                {
                    _4327 = cMin;
                }
                else
                {
                    if (d == 1)
                    {
                        _4334 = float2(cMax.x, cMin.y);
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _4345 = cMin;
                        }
                        else
                        {
                            _4345 = float2(cMin.x, cMax.y);
                        }
                        _4334 = _4345;
                    }
                    _4327 = _4334;
                }
                float2 segA = _4327;
                if (d == 0)
                {
                    _4361 = float2(cMin.x, cMax.y);
                }
                else
                {
                    if (d == 1)
                    {
                        _4372 = cMax;
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _4379 = float2(cMax.x, cMin.y);
                        }
                        else
                        {
                            _4379 = cMax;
                        }
                        _4372 = _4379;
                    }
                    _4361 = _4372;
                }
                float2 segB = _4361;
                float2 clS = lerp(segA, segB, pS.xx);
                float2 clR = lerp(segA, segB, pR.xx);
                float dS = length(atS - clS);
                float dR = length(atR - clR);
                bool useR = (dot(atR - clR, wn) >= (-0.0199999995529651641845703125f)) && (dR < dS);
                float dist = useR ? dR : dS;
                float w = 1.0f - smoothstep(0.07999999821186065673828125f, 0.1599999964237213134765625f, dist);
                if (w > 0.0f)
                {
                    bool2 _4443 = useR.xx;
                    float2 closest = float2(_4443.x ? clR.x : clS.x, _4443.y ? clR.y : clS.y);
                    float pSeg = useR ? pR : pS;
                    float2 segMid = (segA + segB) * 0.5f;
                    float camDelta = (segMid.x + segMid.y) - (closest.x + closest.y);
                    float nearLowEnd = 1.0f - smoothstep(-0.189999997615814208984375f, -0.100000001490116119384765625f, pSeg);
                    float nearHighEnd = smoothstep(0.800000011920928955078125f, 0.959999978542327880859375f, pSeg);
                    float endPen = (nearLowEnd * 0.14000000059604644775390625f) + (nearHighEnd * ((camDelta < (-0.100000001490116119384765625f)) ? 0.449999988079071044921875f : 0.14000000059604644775390625f));
                    float expNx = (wn.x - wn.y) * 0.4799999892711639404296875f;
                    float nxBonus = (hasNx * 0.119999997317790985107421875f) * (1.0f - abs(clampedNx - expNx));
                    float score = ((1.0f - (dist / 0.1599999964237213134765625f)) - endPen) + nxBonus;
                    bestW = max(bestW, w);
                    if (score > bestScore)
                    {
                        bestScore = score;
                        bestN = wn;
                        float column = (atS.x - atS.y) - (segA.x - segA.y);
                        if (d <= 1)
                        {
                            _4536 = (column > 0.0f) || (column < (-1.0f));
                        }
                        else
                        {
                            _4536 = (column < 0.0f) || (column > 1.0f);
                        }
                        bestOverhangs = _4536;
                        snappedAt = closest + (wn * 0.0350000001490116119384765625f);
                    }
                }
            }
            if ((wBits & 32) != 0)
            {
                float2 wn_1 = 0.707106769084930419921875f.xx;
                float2 segA_1 = float2(cMin.x, cMax.y);
                float2 segB_1 = float2(cMax.x, cMin.y);
                float pS_1 = clamp(0.5f * ((atS.x - cMin.x) - (atS.y - cMax.y)), 0.0f, 1.0f);
                float pR_1 = clamp(0.5f * ((atR.x - cMin.x) - (atR.y - cMax.y)), 0.0f, 1.0f);
                float2 clS_1 = lerp(segA_1, segB_1, pS_1.xx);
                float2 clR_1 = lerp(segA_1, segB_1, pR_1.xx);
                float dS_1 = length(atS - clS_1);
                float dR_1 = length(atR - clR_1);
                bool useR_1 = (dot(atR - clR_1, wn_1) >= (-0.0199999995529651641845703125f)) && (dR_1 < dS_1);
                float dist_1 = useR_1 ? dR_1 : dS_1;
                float w_1 = 1.0f - smoothstep(0.07999999821186065673828125f, 0.1599999964237213134765625f, dist_1);
                if (w_1 > 0.0f)
                {
                    bool2 _4653 = useR_1.xx;
                    float2 closest_1 = float2(_4653.x ? clR_1.x : clS_1.x, _4653.y ? clR_1.y : clS_1.y);
                    if ((pS_1 > 0.0f) && (pS_1 < 1.0f))
                    {
                        hasDiagonal = true;
                        diagonalAt = closest_1 + (wn_1 * 0.0350000001490116119384765625f);
                    }
                    float pSeg_1 = useR_1 ? pR_1 : pS_1;
                    float2 segMid_1 = (segA_1 + segB_1) * 0.5f;
                    float camDelta_1 = (segMid_1.x + segMid_1.y) - (closest_1.x + closest_1.y);
                    if ((pSeg_1 <= 0.00200000009499490261077880859375f) || (pSeg_1 >= 0.99800002574920654296875f))
                    {
                        _4696 = (camDelta_1 < (-0.20000000298023223876953125f)) ? 0.449999988079071044921875f : 0.14000000059604644775390625f;
                    }
                    else
                    {
                        _4696 = 0.0f;
                    }
                    float endPen_1 = _4696;
                    float nxBonus_1 = (hasNx * 0.119999997317790985107421875f) * (1.0f - abs(clampedNx));
                    float score_1 = ((1.0f - (dist_1 / 0.1599999964237213134765625f)) - endPen_1) + nxBonus_1;
                    bestW = max(bestW, w_1);
                    if (score_1 > bestScore)
                    {
                        bestScore = score_1;
                        bestN = wn_1;
                        bestOverhangs = false;
                        snappedAt = closest_1 + (wn_1 * 0.0350000001490116119384765625f);
                    }
                }
            }
            if ((wBits & 16) != 0)
            {
                float pS_2 = clamp(0.5f * ((atS.x - cMin.x) + (atS.y - cMin.y)), 0.0f, 1.0f);
                float pR_2 = clamp(0.5f * ((atR.x - cMin.x) + (atR.y - cMin.y)), 0.0f, 1.0f);
                float2 clS_2 = cMin + pS_2.xx;
                float2 clR_2 = cMin + pR_2.xx;
                float side = ((atS.x - cMin.x) >= (atS.y - cMin.y)) ? 1.0f : (-1.0f);
                float2 wn_2 = float2(0.707106769084930419921875f * side, (-0.707106769084930419921875f) * side);
                float dS_2 = length(atS - clS_2);
                float dR_2 = length(atR - clR_2);
                bool useR_2 = (dot(atR - clR_2, wn_2) >= (-0.0199999995529651641845703125f)) && (dR_2 < dS_2);
                float dist_2 = useR_2 ? dR_2 : dS_2;
                float w_2 = 1.0f - smoothstep(0.07999999821186065673828125f, 0.1599999964237213134765625f, dist_2);
                if (w_2 > 0.0f)
                {
                    bool2 _4835 = useR_2.xx;
                    float2 closest_2 = float2(_4835.x ? clR_2.x : clS_2.x, _4835.y ? clR_2.y : clS_2.y);
                    float pSeg_2 = useR_2 ? pR_2 : pS_2;
                    float2 segMid_2 = cMin + 0.5f.xx;
                    float camDelta_2 = (segMid_2.x + segMid_2.y) - (closest_2.x + closest_2.y);
                    float nearLowEnd_1 = 1.0f - smoothstep(0.0f, 0.07999999821186065673828125f, pSeg_2);
                    float nearHighEnd_1 = smoothstep(0.839999973773956298828125f, 0.9700000286102294921875f, pSeg_2);
                    float endPen_2 = (nearLowEnd_1 * 0.14000000059604644775390625f) + (nearHighEnd_1 * ((camDelta_2 < (-0.100000001490116119384765625f)) ? 0.449999988079071044921875f : 0.14000000059604644775390625f));
                    float score_2 = (1.0f - (dist_2 / 0.1599999964237213134765625f)) - endPen_2;
                    bestW = max(bestW, w_2);
                    if (score_2 > bestScore)
                    {
                        bestScore = score_2;
                        bestN = wn_2;
                        bestOverhangs = false;
                        snappedAt = closest_2 + (wn_2 * 0.0350000001490116119384765625f);
                    }
                }
            }
        }
    }
    if (bestW <= 0.001000000047497451305389404296875f)
    {
        return 0.0f;
    }
    if (bestOverhangs && hasDiagonal)
    {
        bestN = 0.707106769084930419921875f.xx;
        snappedAt = diagonalAt;
    }
    outWallN = bestN;
    outWallPos = float3(snappedAt - ambient_frame.w.xx, shifted.z);
    return bestW;
}

float wallBase(int a, int b)
{
    int param = max(a, b);
    int param_1 = 0;
    float param_2 = ambient_contact.w;
    return floorHeight(param, param_1, param_2);
}

float3 builtWallPoint(float2 sceneXY, float key, float2 n)
{
    float2 param = sceneXY;
    float param_1 = key + 0.14000000059604644775390625f;
    bool param_2 = false;
    float2 param_3 = ambient_frame.xy;
    float3 shifted = lotPoint(param, param_1, param_2, param_3);
    float2 at = shifted.xy + ambient_frame.w.xx;
    float2 snapped = at;
    if (abs(n.x) > 0.89999997615814208984375f)
    {
        snapped.x = floor(at.x + 0.5f);
    }
    else
    {
        if (abs(n.y) > 0.89999997615814208984375f)
        {
            snapped.y = floor(at.y + 0.5f);
        }
        else
        {
            snapped += (0.5f * (floor((at.x + at.y) + 0.5f) - (at.x + at.y))).xx;
        }
    }
    if (length(snapped - at) > 0.25f)
    {
        snapped = at;
    }
    float2 joint = floor(snapped + 0.5f.xx);
    float2 delta = snapped - joint;
    bool _1785 = max(n.x, n.y) > 0.89999997615814208984375f;
    bool _1796;
    if (_1785)
    {
        _1796 = max(abs(delta.x), abs(delta.y)) < 0.100000001490116119384765625f;
    }
    else
    {
        _1796 = _1785;
    }
    if (_1796)
    {
        int2 cell = int2(joint);
        int2 face = int2(round(n));
        int2 param_4 = cell;
        int param_5 = 1;
        int param_6 = 0;
        int2 param_7 = cell - face;
        int param_8 = 1;
        int param_9 = 0;
        int param_10 = maskCatAt(param_4, param_5, param_6);
        int param_11 = maskCatAt(param_7, param_8, param_9);
        float base0 = wallBase(param_10, param_11);
        int row = clamp(int(floor((shifted.z - base0) / 2.9500000476837158203125f)), 0, indoorStories() - 1);
        int2 param_12 = cell;
        int param_13 = 3;
        int param_14 = row;
        if ((maskCatAt(param_12, param_13, param_14) & 5) == 5)
        {
            snapped += ((0.100000001490116119384765625f.xx - delta) * float2(face.yx));
        }
    }
    return float3((snapped + (n * 0.0350000001490116119384765625f)) - ambient_frame.w.xx, shifted.z);
}

int voxelAoRows(int2 oSize)
{
    int aoSize = max(1, (oSize.x / 4));
    return max(1, (((oSize.y - oSize.x) - 256) / (512 + aoSize)));
}

float sampleHullDilated(float2 op, float key, int yOffset, int2 sliceMax, float pad)
{
    int2 center = int2(floor(op));
    float best = 0.0f;
    for (int dy = -1; dy <= 1; dy++)
    {
        for (int dx = -1; dx <= 1; dx++)
        {
            int2 c = clamp(center + int2(dx, dy), int2(0, 0), sliceMax);
            int4 r = int4((voxelMap.Load(int3(int2(c.x, c.y + yOffset), 0)) * 255.0f) + 0.5f.xxxx);
            int f = (r.x * 256) + r.y;
            if (f == 0)
            {
                continue;
            }
            float frontKey = (float(f) / 256.0f) - 16.0f;
            float backKey = (float((r.z * 256) + r.w) / 256.0f) - 16.0f;
            float v = smoothstep(-pad, 0.0599999986588954925537109375f, frontKey - key) * smoothstep(-pad, 0.0599999986588954925537109375f, key - backKey);
            best = max(best, v);
        }
    }
    return best;
}

float dualViewHullSolid(float3 q, int2 oSize, int halfH, float topMarginHalf, int2 sliceMax, float2 lotSz, float pad)
{
    float2 op0 = float2(((q.x - q.y) + lotSz.x) * 16.0f, (((q.x + q.y) * 8.0f) - (q.z * 20.0f)) + topMarginHalf);
    bool _7541 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _7551;
    if (!_7541)
    {
        _7551 = op0.x >= float(oSize.x);
    }
    else
    {
        _7551 = _7541;
    }
    bool _7560;
    if (!_7551)
    {
        _7560 = op0.y >= float(halfH);
    }
    else
    {
        _7560 = _7551;
    }
    if (_7560)
    {
        return 0.0f;
    }
    float2 param = op0;
    float param_1 = (q.x + q.y) + (0.800000011920928955078125f * q.z);
    int param_2 = 0;
    int2 param_3 = sliceMax;
    float param_4 = pad;
    float in0 = sampleHullDilated(param, param_1, param_2, param_3, param_4);
    if (in0 <= 0.00999999977648258209228515625f)
    {
        return 0.0f;
    }
    float3 qB = float3(lotSz.y - q.y, q.x, q.z);
    float2 op1 = float2(((qB.x - qB.y) + lotSz.x) * 16.0f, (((qB.x + qB.y) * 8.0f) - (qB.z * 20.0f)) + topMarginHalf);
    bool _7624 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _7634;
    if (!_7624)
    {
        _7634 = op1.x >= float(oSize.x);
    }
    else
    {
        _7634 = _7624;
    }
    bool _7643;
    if (!_7634)
    {
        _7643 = op1.y >= float(halfH);
    }
    else
    {
        _7643 = _7634;
    }
    if (_7643)
    {
        return 0.0f;
    }
    float2 param_5 = op1;
    float param_6 = (qB.x + qB.y) + (0.800000011920928955078125f * qB.z);
    int param_7 = halfH;
    int2 param_8 = sliceMax;
    float param_9 = pad;
    float in1 = sampleHullDilated(param_5, param_6, param_7, param_8, param_9);
    return min(in0, in1);
}

int structureDistance(int4 ground)
{
    return ground.w >> 4;
}

float indoors(float3 lot)
{
    uint _1871_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _1871_dummy_parameter));
    int2 param = mSize;
    int bandH = indoorBandH(param);
    int2 param_1 = mSize;
    int param_2 = bandH;
    int stories = indoorStories(param_1, param_2);
    float2 cell = (lot.xy + ambient_frame.w.xx) - 0.5f.xx;
    int2 base = int2(floor(cell));
    float2 f = clamp(((frac(cell) - 0.5f.xx) / 0.20000000298023223876953125f.xx) + 0.5f.xx, 0.0f.xx, 1.0f.xx);
    float sum = 0.0f;
    float _1921;
    float _1934;
    float2 _2068;
    float2 _2074;
    for (int i = 0; i < 4; i++)
    {
        if ((i & 1) == 1)
        {
            _1921 = f.x;
        }
        else
        {
            _1921 = 1.0f - f.x;
        }
        if ((i >> 1) == 1)
        {
            _1934 = f.y;
        }
        else
        {
            _1934 = 1.0f - f.y;
        }
        float weight = _1921 * _1934;
        int2 at = base + int2(i & 1, i >> 1);
        int2 param_3 = at;
        int param_4 = 0;
        int param_5 = mSize.x;
        int param_6 = bandH;
        int4 data = indoorData(param_3, param_4, param_5, param_6);
        bool _1964 = i == 0;
        bool _1971;
        if (_1964)
        {
            int4 param_7 = data;
            _1971 = structureDistance(param_7) >= 2;
        }
        else
        {
            _1971 = _1964;
        }
        if (_1971)
        {
            return 0.0f;
        }
        int baseCode = data.y;
        bool _1979 = baseCode == 0;
        bool _1987;
        if (!_1979)
        {
            _1987 = (data.w & 2) == 0;
        }
        else
        {
            _1987 = _1979;
        }
        if (_1987)
        {
            continue;
        }
        float ground = ambient_contact.w + (float(baseCode - 1) / 8.0f);
        if (lot.z > ((ground + (float(stories) * 2.9500000476837158203125f)) - 0.100000001490116119384765625f))
        {
            continue;
        }
        if (lot.z < (ground - 0.119999997317790985107421875f))
        {
            continue;
        }
        int row = clamp(int(floor(((lot.z - ground) + 0.099899999797344207763671875f) / 2.9500000476837158203125f)), 0, stories - 1);
        if (row > 0)
        {
            int2 param_8 = at;
            int param_9 = row;
            int param_10 = mSize.x;
            int param_11 = bandH;
            data = indoorData(param_8, param_9, param_10, param_11);
        }
        if (data.x < 2)
        {
            continue;
        }
        int part = data.z & 7;
        if (part == 0)
        {
            sum += weight;
            continue;
        }
        if (part == 1)
        {
            _2068 = float2(1.0f, -1.0f);
        }
        else
        {
            if (part == 2)
            {
                _2074 = float2(-1.0f, 1.0f);
            }
            else
            {
                bool2 _2080 = (part == 3).xx;
                _2074 = float2(_2080.x ? (-1.0f).xx.x : 1.0f.xx.x, _2080.y ? (-1.0f).xx.y : 1.0f.xx.y);
            }
            _2068 = _2074;
        }
        float2 toward = _2068;
        sum += (weight * smoothstep(-0.0599999986588954925537109375f, 0.0599999986588954925537109375f, dot(((lot.xy + ambient_frame.w.xx) - float2(at)) - 0.5f.xx, toward)));
    }
    return sum;
}

bool clearSegment(int4 ground, float2 delta)
{
    int4 param = ground;
    return (max(abs(delta.x), abs(delta.y)) + 1.0099999904632568359375f) < float(structureDistance(param));
}

float foundationHitT(int2 c, int code, float2 start, float2 direction, float rise, float startZ, float tEnter, float tExit, int halfCode)
{
    if ((halfCode & 8) == 0)
    {
        return -1.0f;
    }
    float top = (ambient_contact.w + (float(code - 1) / 8.0f)) - 0.0599999986588954925537109375f;
    if ((startZ + (tEnter * rise)) >= top)
    {
        return -1.0f;
    }
    int part = halfCode & 7;
    if (part == 0)
    {
        return tEnter;
    }
    float2 _5006;
    if (part == 1)
    {
        _5006 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _5012;
        if (part == 2)
        {
            _5012 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _5018 = (part == 3).xx;
            _5012 = float2(_5018.x ? (-1.0f).xx.x : 1.0f.xx.x, _5018.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _5006 = _5012;
    }
    float2 toward = _5006;
    float2 entry = (start + (direction * tEnter)) - float2(c);
    if (dot(entry - 0.5f.xx, toward) >= 0.0f)
    {
        return tEnter;
    }
    float _5044;
    if (part <= 2)
    {
        _5044 = direction.x - direction.y;
    }
    else
    {
        _5044 = direction.x + direction.y;
    }
    float denom = _5044;
    if (abs(denom) <= 9.9999997473787516355514526367188e-05f)
    {
        return -1.0f;
    }
    float _5068;
    if (part <= 2)
    {
        _5068 = ((start.y - float(c.y)) - (start.x - float(c.x))) / denom;
    }
    else
    {
        _5068 = ((1.0f - (start.x - float(c.x))) - (start.y - float(c.y))) / denom;
    }
    float tD = _5068;
    bool _5110 = (tD > tEnter) && (tD <= tExit);
    bool _5120;
    if (_5110)
    {
        _5120 = (startZ + (tD * rise)) < top;
    }
    else
    {
        _5120 = _5110;
    }
    return _5120 ? tD : (-1.0f);
}

int4 indoorCell(int2 at, int row)
{
    uint _1294_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1294_dummy_parameter));
    int2 param = size;
    int bandH = indoorBandH(param);
    bool _1300 = row < 0;
    bool _1311;
    if (!_1300)
    {
        int2 param_1 = size;
        int param_2 = bandH;
        _1311 = row >= indoorStories(param_1, param_2);
    }
    else
    {
        _1311 = _1300;
    }
    if (_1311)
    {
        return int4(0, 0, 0, 0);
    }
    int2 param_3 = at;
    int param_4 = row;
    int param_5 = size.x;
    int param_6 = bandH;
    return indoorData(param_3, param_4, param_5, param_6);
}

int cellRoom(int4 data, float2 localU)
{
    int room = data.x >> 1;
    int part = data.z & 7;
    if ((room == 0) || (part == 0))
    {
        return room;
    }
    float2 _1391;
    if (part == 1)
    {
        _1391 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _1399;
        if (part == 2)
        {
            _1399 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _1409 = (part == 3).xx;
            _1399 = float2(_1409.x ? (-1.0f).xx.x : 1.0f.xx.x, _1409.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _1391 = _1399;
    }
    float2 toward = _1391;
    return (dot(localU - 0.5f.xx, toward) >= 0.0f) ? room : 0;
}

int effectiveRoomAt(int2 cell, int row, float2 localU)
{
    int2 param = cell;
    int param_1 = row;
    int4 param_2 = indoorCell(param, param_1);
    float2 param_3 = localU;
    return cellRoom(param_2, param_3);
}

float wallFloorAt(int2 cell, int2 to, int row, float base0)
{
    if (row == 0)
    {
        return base0;
    }
    int2 param = cell;
    int param_1 = 1;
    int param_2 = row;
    int2 param_3 = to;
    int param_4 = 1;
    int param_5 = row;
    int code = max(maskCatAt(param, param_1, param_2), maskCatAt(param_3, param_4, param_5));
    int param_6 = code;
    int param_7 = row;
    float param_8 = base0 + (float(row) * 2.9500000476837158203125f);
    return floorHeight(param_6, param_7, param_8);
}

bool windowEdge(int2 from, int2 to, int row, int2 size, int bandH, int stories)
{
    int bit = (from.x != to.x) ? 64 : 128;
    int2 param = max(from, to);
    int param_1 = 4;
    int param_2 = row;
    int2 param_3 = size;
    int param_4 = bandH;
    int param_5 = stories;
    return (maskCatFast(param, param_1, param_2, param_3, param_4, param_5) & bit) != 0;
}

float3 wallRay(float3 here, float onFlatFloor, float2 horizN)
{
    float3 sun = ambient_sunLot.xyz;
    float across = length(sun.xy);
    if (across < 0.001000000047497451305389404296875f)
    {
        return float3(1.0f, 0.0f, 0.0f);
    }
    uint _5142_dummy_parameter;
    int2 maskTexSize = int2(spvTextureSize(indoorMap, uint(0), _5142_dummy_parameter));
    int2 param = maskTexSize;
    int maskBandH = indoorBandH(param);
    int2 param_1 = maskTexSize;
    int param_2 = maskBandH;
    int stories = indoorStories(param_1, param_2);
    float2 direction = sun.xy / across.xx;
    float rise = sun.z / across;
    float invAcross = length(sun) / across;
    float2 start = (here.xy + ambient_frame.w.xx) + (horizN * (0.0599999986588954925537109375f * (1.0f - onFlatFloor)));
    float startZ = here.z;
    float topGuard = lerp(0.0f, 0.119999997317790985107421875f, onFlatFloor);
    int2 cell = int2(floor(start));
    int2 stepDir = int2(sign(direction));
    float2 safeDir = direction + (float2(bool2(direction.x == 0.0f.xx.x, direction.y == 0.0f.xx.y)) * 9.9999997473787516355514526367188e-06f);
    float2 delta = abs(1.0f.xx / safeDir);
    float2 next = ((float2(cell) + max(float2(stepDir), 0.0f.xx)) - start) / safeDir;
    float maxReachH = (ambient_sunLot.w * across) + 0.25f;
    float maxDist = min(maxReachH, ((float(stories) * 2.9500000476837158203125f) + 1.5f) / max(rise, 0.119999997317790985107421875f));
    float vis = 1.0f;
    float winHit = 0.0f;
    float wallOccTSum = 0.0f;
    float wallOccW = 0.0f;
    float tPrev = 0.0f;
    int2 param_3 = cell;
    int param_4 = 0;
    int param_5 = maskTexSize.x;
    int param_6 = maskBandH;
    int4 cellData = indoorData(param_3, param_4, param_5, param_6);
    int4 param_7 = cellData;
    float2 param_8 = direction * maxDist;
    if (clearSegment(param_7, param_8))
    {
        return float3(1.0f, 0.0f, 0.0f);
    }
    float _5335;
    float _5529;
    float _5553;
    int2 _6120;
    float _6151;
    float _6164;
    float2 _6257;
    int _6308;
    int _6315;
    int _6337;
    int _6352;
    int _6397;
    int _6413;
    int _6457;
    int _6473;
    float _6608;
    for (int i = 0; i < 64; i++)
    {
        bool _5272 = cell.x < 0;
        bool _5278;
        if (_5272)
        {
            _5278 = stepDir.x <= 0;
        }
        else
        {
            _5278 = _5272;
        }
        bool _5293;
        if (!_5278)
        {
            bool _5286 = cell.x >= maskTexSize.x;
            bool _5292;
            if (_5286)
            {
                _5292 = stepDir.x >= 0;
            }
            else
            {
                _5292 = _5286;
            }
            _5293 = _5292;
        }
        else
        {
            _5293 = _5278;
        }
        bool _5306;
        if (!_5293)
        {
            bool _5299 = cell.y < 0;
            bool _5305;
            if (_5299)
            {
                _5305 = stepDir.y <= 0;
            }
            else
            {
                _5305 = _5299;
            }
            _5306 = _5305;
        }
        else
        {
            _5306 = _5293;
        }
        bool _5320;
        if (!_5306)
        {
            bool _5313 = cell.y >= maskBandH;
            bool _5319;
            if (_5313)
            {
                _5319 = stepDir.y >= 0;
            }
            else
            {
                _5319 = _5313;
            }
            _5320 = _5319;
        }
        else
        {
            _5320 = _5306;
        }
        if (_5320)
        {
            break;
        }
        int cellCode0 = cellData.y;
        bool alongX = next.x < next.y;
        if (alongX)
        {
            _5335 = next.x;
        }
        else
        {
            _5335 = next.y;
        }
        float t = _5335;
        float segEnd = min(t, maxDist);
        if ((i == 0) && (cellCode0 != 0))
        {
            int2 param_9 = cell;
            int param_10 = cellCode0;
            float2 param_11 = start;
            float2 param_12 = direction;
            float param_13 = rise;
            float param_14 = startZ;
            float param_15 = 0.0f;
            float param_16 = segEnd;
            int param_17 = cellData.z;
            float tB = foundationHitT(param_9, param_10, param_11, param_12, param_13, param_14, param_15, param_16, param_17);
            if (tB > 0.0f)
            {
                wallOccTSum += (vis * (tB * invAcross));
                wallOccW += vis;
                vis = 0.0f;
                break;
            }
        }
        bool _5395 = (segEnd > tPrev) && (cellCode0 != 0);
        bool _5402;
        if (_5395)
        {
            _5402 = (cellData.w & 1) != 0;
        }
        else
        {
            _5402 = _5395;
        }
        if (_5402)
        {
            float cellBase0 = ambient_contact.w + (float(cellCode0 - 1) / 8.0f);
            float zMid = startZ + ((0.5f * (tPrev + segEnd)) * rise);
            int midRow = clamp(int(floor(((zMid - cellBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
            int lowR = max(0, (midRow - 1));
            int highR = min((stories - 1), (midRow + 1));
            int firstPart = 0;
            int secondPart = 0;
            for (int r = lowR; r <= highR; r++)
            {
                int2 param_18 = cell;
                int param_19 = 0;
                int param_20 = r;
                int2 param_21 = maskTexSize;
                int param_22 = maskBandH;
                int param_23 = stories;
                if (maskCatFast(param_18, param_19, param_20, param_21, param_22, param_23) < 2)
                {
                    continue;
                }
                int2 param_24 = cell;
                int param_25 = 2;
                int param_26 = r;
                int2 param_27 = maskTexSize;
                int param_28 = maskBandH;
                int param_29 = stories;
                int p = maskCatFast(param_24, param_25, param_26, param_27, param_28, param_29) & 7;
                if (p == 0)
                {
                    continue;
                }
                if (firstPart == 0)
                {
                    firstPart = p;
                }
                else
                {
                    if ((p != firstPart) && (secondPart == 0))
                    {
                        secondPart = p;
                    }
                }
            }
            for (int _pass = 0; _pass < 2; _pass++)
            {
                int part = (_pass == 0) ? firstPart : secondPart;
                if (part == 0)
                {
                    continue;
                }
                if (part <= 2)
                {
                    _5529 = direction.x - direction.y;
                }
                else
                {
                    _5529 = direction.x + direction.y;
                }
                float denom = _5529;
                if (abs(denom) <= 9.9999997473787516355514526367188e-05f)
                {
                    continue;
                }
                if (part <= 2)
                {
                    _5553 = ((start.y - float(cell.y)) - (start.x - float(cell.x))) / denom;
                }
                else
                {
                    _5553 = ((1.0f - (start.x - float(cell.x))) - (start.y - float(cell.y))) / denom;
                }
                float tDiag = _5553;
                bool _5592 = tDiag <= (tPrev + 9.9999997473787516355514526367188e-05f);
                bool _5600;
                if (!_5592)
                {
                    _5600 = tDiag > (t + 9.9999997473787516355514526367188e-05f);
                }
                else
                {
                    _5600 = _5592;
                }
                if (_5600 || (tDiag > maxDist))
                {
                    continue;
                }
                float2 uDiag = (start + (direction * tDiag)) - float2(cell);
                bool _5621 = any(bool2(uDiag.x < (-0.00999999977648258209228515625f).xx.x, uDiag.y < (-0.00999999977648258209228515625f).xx.y));
                bool _5629;
                if (!_5621)
                {
                    _5629 = any(bool2(uDiag.x > 1.0099999904632568359375f.xx.x, uDiag.y > 1.0099999904632568359375f.xx.y));
                }
                else
                {
                    _5629 = _5621;
                }
                if (_5629)
                {
                    continue;
                }
                float zDiag = startZ + (tDiag * rise);
                int dRow = clamp(int(floor(((zDiag - cellBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
                int hitRow = -1;
                int2 param_30 = cell;
                int param_31 = 0;
                int param_32 = dRow;
                int2 param_33 = maskTexSize;
                int param_34 = maskBandH;
                int param_35 = stories;
                bool _5663 = maskCatFast(param_30, param_31, param_32, param_33, param_34, param_35) >= 2;
                bool _5681;
                if (_5663)
                {
                    int2 param_36 = cell;
                    int param_37 = 2;
                    int param_38 = dRow;
                    int2 param_39 = maskTexSize;
                    int param_40 = maskBandH;
                    int param_41 = stories;
                    _5681 = (maskCatFast(param_36, param_37, param_38, param_39, param_40, param_41) & 7) == part;
                }
                else
                {
                    _5681 = _5663;
                }
                if (_5681)
                {
                    hitRow = dRow;
                }
                else
                {
                    bool _5687 = dRow > 0;
                    bool _5704;
                    if (_5687)
                    {
                        int2 param_42 = cell;
                        int param_43 = 0;
                        int param_44 = dRow - 1;
                        int2 param_45 = maskTexSize;
                        int param_46 = maskBandH;
                        int param_47 = stories;
                        _5704 = maskCatFast(param_42, param_43, param_44, param_45, param_46, param_47) >= 2;
                    }
                    else
                    {
                        _5704 = _5687;
                    }
                    bool _5723;
                    if (_5704)
                    {
                        int2 param_48 = cell;
                        int param_49 = 2;
                        int param_50 = dRow - 1;
                        int2 param_51 = maskTexSize;
                        int param_52 = maskBandH;
                        int param_53 = stories;
                        _5723 = (maskCatFast(param_48, param_49, param_50, param_51, param_52, param_53) & 7) == part;
                    }
                    else
                    {
                        _5723 = _5704;
                    }
                    if (_5723)
                    {
                        hitRow = dRow - 1;
                    }
                    else
                    {
                        bool _5732 = (dRow + 1) < stories;
                        bool _5749;
                        if (_5732)
                        {
                            int2 param_54 = cell;
                            int param_55 = 0;
                            int param_56 = dRow + 1;
                            int2 param_57 = maskTexSize;
                            int param_58 = maskBandH;
                            int param_59 = stories;
                            _5749 = maskCatFast(param_54, param_55, param_56, param_57, param_58, param_59) >= 2;
                        }
                        else
                        {
                            _5749 = _5732;
                        }
                        bool _5768;
                        if (_5749)
                        {
                            int2 param_60 = cell;
                            int param_61 = 2;
                            int param_62 = dRow + 1;
                            int2 param_63 = maskTexSize;
                            int param_64 = maskBandH;
                            int param_65 = stories;
                            _5768 = (maskCatFast(param_60, param_61, param_62, param_63, param_64, param_65) & 7) == part;
                        }
                        else
                        {
                            _5768 = _5749;
                        }
                        if (_5768)
                        {
                            hitRow = dRow + 1;
                        }
                    }
                }
                if (hitRow < 0)
                {
                    continue;
                }
                int botRow = hitRow;
                for (;;)
                {
                    bool _5786 = botRow > 0;
                    bool _5803;
                    if (_5786)
                    {
                        int2 param_66 = cell;
                        int param_67 = 0;
                        int param_68 = botRow - 1;
                        int2 param_69 = maskTexSize;
                        int param_70 = maskBandH;
                        int param_71 = stories;
                        _5803 = maskCatFast(param_66, param_67, param_68, param_69, param_70, param_71) >= 2;
                    }
                    else
                    {
                        _5803 = _5786;
                    }
                    bool _5822;
                    if (_5803)
                    {
                        int2 param_72 = cell;
                        int param_73 = 2;
                        int param_74 = botRow - 1;
                        int2 param_75 = maskTexSize;
                        int param_76 = maskBandH;
                        int param_77 = stories;
                        _5822 = (maskCatFast(param_72, param_73, param_74, param_75, param_76, param_77) & 7) == part;
                    }
                    else
                    {
                        _5822 = _5803;
                    }
                    if (_5822)
                    {
                        botRow--;
                        continue;
                    }
                    else
                    {
                        break;
                    }
                }
                int topRow = hitRow;
                for (;;)
                {
                    bool _5835 = (topRow + 1) < stories;
                    bool _5852;
                    if (_5835)
                    {
                        int2 param_78 = cell;
                        int param_79 = 0;
                        int param_80 = topRow + 1;
                        int2 param_81 = maskTexSize;
                        int param_82 = maskBandH;
                        int param_83 = stories;
                        _5852 = maskCatFast(param_78, param_79, param_80, param_81, param_82, param_83) >= 2;
                    }
                    else
                    {
                        _5852 = _5835;
                    }
                    bool _5871;
                    if (_5852)
                    {
                        int2 param_84 = cell;
                        int param_85 = 2;
                        int param_86 = topRow + 1;
                        int2 param_87 = maskTexSize;
                        int param_88 = maskBandH;
                        int param_89 = stories;
                        _5871 = (maskCatFast(param_84, param_85, param_86, param_87, param_88, param_89) & 7) == part;
                    }
                    else
                    {
                        _5871 = _5852;
                    }
                    if (_5871)
                    {
                        topRow++;
                        continue;
                    }
                    else
                    {
                        break;
                    }
                }
                int2 param_90 = cell;
                int param_91 = botRow;
                float param_92 = cellBase0 + (float(botRow) * 2.9500000476837158203125f);
                float wallBot = floorAt(param_90, param_91, param_92);
                int2 param_93 = cell;
                int param_94 = topRow;
                float param_95 = cellBase0 + (float(topRow) * 2.9500000476837158203125f);
                float wallTop = floorAt(param_93, param_94, param_95) + 2.9500000476837158203125f;
                float topClearD = 1.0f - smoothstep(wallTop - max(topGuard, 0.1599999964237213134765625f), wallTop - 0.02999999932944774627685546875f, here.z);
                if (topClearD > 0.001000000047497451305389404296875f)
                {
                    float pen = min((0.04500000178813934326171875f * tDiag) + 0.0350000001490116119384765625f, 0.5f);
                    float wallV = (topClearD * smoothstep(wallBot - 0.039999999105930328369140625f, wallBot + 0.039999999105930328369140625f, zDiag)) * (1.0f - smoothstep(wallTop - (0.25f * pen), wallTop + (0.75f * pen), zDiag));
                    float winOpen = 0.0f;
                    int winRow = clamp(int(floor(((zDiag - cellBase0) + 0.00999999977648258209228515625f) / 2.9500000476837158203125f)), botRow, topRow);
                    int2 param_96 = cell;
                    int param_97 = 0;
                    int param_98 = winRow;
                    int2 param_99 = maskTexSize;
                    int param_100 = maskBandH;
                    int param_101 = stories;
                    int winMask = maskCatFast(param_96, param_97, param_98, param_99, param_100, param_101);
                    bool _5970 = winMask >= 2;
                    bool _5988;
                    if (_5970)
                    {
                        int2 param_102 = cell;
                        int param_103 = 2;
                        int param_104 = winRow;
                        int2 param_105 = maskTexSize;
                        int param_106 = maskBandH;
                        int param_107 = stories;
                        _5988 = (maskCatFast(param_102, param_103, param_104, param_105, param_106, param_107) & 7) == part;
                    }
                    else
                    {
                        _5988 = _5970;
                    }
                    bool _5994;
                    if (_5988)
                    {
                        _5994 = (winMask & 1) != 0;
                    }
                    else
                    {
                        _5994 = _5988;
                    }
                    if (_5994)
                    {
                        int2 param_108 = cell;
                        int param_109 = winRow;
                        float param_110 = cellBase0 + (float(winRow) * 2.9500000476837158203125f);
                        float winFloor = floorAt(param_108, param_109, param_110);
                        float relH = zDiag - winFloor;
                        float along = uDiag.x;
                        float wPen = (0.039999999105930328369140625f * tDiag) + 0.039999999105930328369140625f;
                        winOpen = ((smoothstep(0.75f - wPen, 0.75f + wPen, relH) * (1.0f - smoothstep(2.349999904632568359375f - wPen, 2.349999904632568359375f + wPen, relH))) * smoothstep(0.14000000059604644775390625f - wPen, 0.14000000059604644775390625f + wPen, along)) * smoothstep(0.14000000059604644775390625f - wPen, 0.14000000059604644775390625f + wPen, 1.0f - along);
                    }
                    float distFade = 1.0f - smoothstep(maxReachH * 0.86000001430511474609375f, maxReachH, tDiag);
                    float occ = (wallV * (1.0f - winOpen)) * distFade;
                    float prevVis = vis;
                    vis = min(vis, 1.0f - occ);
                    float dVis = max(0.0f, prevVis - vis);
                    wallOccTSum += (dVis * (tDiag * invAcross));
                    wallOccW += dVis;
                    winHit = max(winHit, (winOpen * wallV) * distFade);
                    if (vis <= 0.00999999977648258209228515625f)
                    {
                        break;
                    }
                }
            }
            if (vis <= 0.00999999977648258209228515625f)
            {
                break;
            }
        }
        if (t > maxDist)
        {
            break;
        }
        float zCross = startZ + (t * rise);
        if (alongX)
        {
            _6120 = int2(stepDir.x, 0);
        }
        else
        {
            _6120 = int2(0, stepDir.y);
        }
        int2 to = cell + _6120;
        int2 param_111 = to;
        int param_112 = 0;
        int param_113 = maskTexSize.x;
        int param_114 = maskBandH;
        int4 toData = indoorData(param_111, param_112, param_113, param_114);
        int toCode0 = toData.y;
        if (toCode0 != 0)
        {
            if (alongX)
            {
                _6151 = next.x + delta.x;
            }
            else
            {
                _6151 = next.x;
            }
            if (alongX)
            {
                _6164 = next.y;
            }
            else
            {
                _6164 = next.y + delta.y;
            }
            float tExit = min(_6151, _6164);
            int2 param_115 = to;
            int param_116 = toCode0;
            float2 param_117 = start;
            float2 param_118 = direction;
            float param_119 = rise;
            float param_120 = startZ;
            float param_121 = t;
            float param_122 = min(tExit, maxDist);
            int param_123 = toData.z;
            float tB_1 = foundationHitT(param_115, param_116, param_117, param_118, param_119, param_120, param_121, param_122, param_123);
            if (tB_1 >= 0.0f)
            {
                wallOccTSum += (vis * (tB_1 * invAcross));
                wallOccW += vis;
                vis = 0.0f;
                break;
            }
        }
        if ((cellCode0 | toCode0) != 0)
        {
            int param_124 = cellCode0;
            int param_125 = toCode0;
            float base0 = wallBase(param_124, param_125);
            if (zCross > ((base0 + (float(stories) * 2.9500000476837158203125f)) + 0.25f))
            {
                break;
            }
            int wRow = clamp(int(floor(((zCross - base0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
            float2 crossing = start + (direction * t);
            if (alongX)
            {
                _6257 = float2(float(stepDir.x), 0.0f);
            }
            else
            {
                _6257 = float2(0.0f, float(stepDir.y));
            }
            float2 edgeStep = _6257;
            float2 localA = (crossing - float2(cell)) - (edgeStep * 0.00999999977648258209228515625f);
            float2 localB = (crossing - float2(to)) + (edgeStep * 0.00999999977648258209228515625f);
            int hitRow_1 = -1;
            bool hasRoom = ((cellData.w | toData.w) & 2) != 0;
            for (int off = 0; hasRoom && (off <= 2); off++)
            {
                if (off == 0)
                {
                    _6308 = wRow;
                }
                else
                {
                    if (off == 1)
                    {
                        _6315 = wRow - 1;
                    }
                    else
                    {
                        _6315 = wRow + 1;
                    }
                    _6308 = _6315;
                }
                int r_1 = _6308;
                if ((r_1 < 0) || (r_1 >= stories))
                {
                    continue;
                }
                if (cellCode0 != 0)
                {
                    int2 param_126 = cell;
                    int param_127 = r_1;
                    float2 param_128 = localA;
                    _6337 = effectiveRoomAt(param_126, param_127, param_128);
                }
                else
                {
                    _6337 = 0;
                }
                int rA = _6337;
                if (toCode0 != 0)
                {
                    int2 param_129 = to;
                    int param_130 = r_1;
                    float2 param_131 = localB;
                    _6352 = effectiveRoomAt(param_129, param_130, param_131);
                }
                else
                {
                    _6352 = 0;
                }
                int rB = _6352;
                bool _6366 = rA != rB;
                bool _6374;
                if (_6366)
                {
                    _6374 = (rA > 0) || (rB > 0);
                }
                else
                {
                    _6374 = _6366;
                }
                if (_6374)
                {
                    hitRow_1 = r_1;
                    break;
                }
            }
            if (hitRow_1 >= 0)
            {
                int botRow_1 = hitRow_1;
                while (botRow_1 > 0)
                {
                    if (cellCode0 != 0)
                    {
                        int2 param_132 = cell;
                        int param_133 = botRow_1 - 1;
                        float2 param_134 = localA;
                        _6397 = effectiveRoomAt(param_132, param_133, param_134);
                    }
                    else
                    {
                        _6397 = 0;
                    }
                    int rA_1 = _6397;
                    if (toCode0 != 0)
                    {
                        int2 param_135 = to;
                        int param_136 = botRow_1 - 1;
                        float2 param_137 = localB;
                        _6413 = effectiveRoomAt(param_135, param_136, param_137);
                    }
                    else
                    {
                        _6413 = 0;
                    }
                    int rB_1 = _6413;
                    bool _6428 = rA_1 == rB_1;
                    bool _6437;
                    if (!_6428)
                    {
                        _6437 = (rA_1 == 0) && (rB_1 == 0);
                    }
                    else
                    {
                        _6437 = _6428;
                    }
                    if (_6437)
                    {
                        break;
                    }
                    botRow_1--;
                }
                int topRow_1 = hitRow_1;
                while ((topRow_1 + 1) < stories)
                {
                    if (cellCode0 != 0)
                    {
                        int2 param_138 = cell;
                        int param_139 = topRow_1 + 1;
                        float2 param_140 = localA;
                        _6457 = effectiveRoomAt(param_138, param_139, param_140);
                    }
                    else
                    {
                        _6457 = 0;
                    }
                    int rA_2 = _6457;
                    if (toCode0 != 0)
                    {
                        int2 param_141 = to;
                        int param_142 = topRow_1 + 1;
                        float2 param_143 = localB;
                        _6473 = effectiveRoomAt(param_141, param_142, param_143);
                    }
                    else
                    {
                        _6473 = 0;
                    }
                    int rB_2 = _6473;
                    bool _6488 = rA_2 == rB_2;
                    bool _6497;
                    if (!_6488)
                    {
                        _6497 = (rA_2 == 0) && (rB_2 == 0);
                    }
                    else
                    {
                        _6497 = _6488;
                    }
                    if (_6497)
                    {
                        break;
                    }
                    topRow_1++;
                }
                int2 param_144 = cell;
                int2 param_145 = to;
                int param_146 = botRow_1;
                float param_147 = base0;
                float wallBot_1 = wallFloorAt(param_144, param_145, param_146, param_147);
                int2 param_148 = cell;
                int2 param_149 = to;
                int param_150 = topRow_1;
                float param_151 = base0;
                float wallTop_1 = wallFloorAt(param_148, param_149, param_150, param_151) + 2.9500000476837158203125f;
                float topClearO = 1.0f - smoothstep(wallTop_1 - max(topGuard, 0.1599999964237213134765625f), wallTop_1 - 0.02999999932944774627685546875f, here.z);
                if (topClearO > 0.001000000047497451305389404296875f)
                {
                    float pen_1 = min((0.04500000178813934326171875f * t) + 0.0350000001490116119384765625f, 0.5f);
                    float wallV_1 = (topClearO * smoothstep(wallBot_1 - 0.039999999105930328369140625f, wallBot_1 + 0.039999999105930328369140625f, zCross)) * (1.0f - smoothstep(wallTop_1 - (0.25f * pen_1), wallTop_1 + (0.75f * pen_1), zCross));
                    float winOpen_1 = 0.0f;
                    int winRow_1 = clamp(int(floor(((zCross - base0) + 0.00999999977648258209228515625f) / 2.9500000476837158203125f)), botRow_1, topRow_1);
                    int2 param_152 = cell;
                    int2 param_153 = to;
                    int param_154 = winRow_1;
                    int2 param_155 = maskTexSize;
                    int param_156 = maskBandH;
                    int param_157 = stories;
                    if (windowEdge(param_152, param_153, param_154, param_155, param_156, param_157))
                    {
                        int2 param_158 = cell;
                        int2 param_159 = to;
                        int param_160 = winRow_1;
                        float param_161 = base0;
                        float winFloor_1 = wallFloorAt(param_158, param_159, param_160, param_161);
                        float relH_1 = zCross - winFloor_1;
                        if (alongX)
                        {
                            _6608 = crossing.y;
                        }
                        else
                        {
                            _6608 = crossing.x;
                        }
                        float along_1 = frac(_6608);
                        float wPen_1 = (0.039999999105930328369140625f * t) + 0.039999999105930328369140625f;
                        winOpen_1 = ((smoothstep(0.75f - wPen_1, 0.75f + wPen_1, relH_1) * (1.0f - smoothstep(2.349999904632568359375f - wPen_1, 2.349999904632568359375f + wPen_1, relH_1))) * smoothstep(0.100000001490116119384765625f - wPen_1, 0.100000001490116119384765625f + wPen_1, along_1)) * smoothstep(0.100000001490116119384765625f - wPen_1, 0.100000001490116119384765625f + wPen_1, 1.0f - along_1);
                    }
                    float distFade_1 = 1.0f - smoothstep(maxReachH * 0.86000001430511474609375f, maxReachH, t);
                    float occ_1 = (wallV_1 * (1.0f - winOpen_1)) * distFade_1;
                    float prevVis_1 = vis;
                    vis = min(vis, 1.0f - occ_1);
                    float dVis_1 = max(0.0f, prevVis_1 - vis);
                    wallOccTSum += (dVis_1 * (t * invAcross));
                    wallOccW += dVis_1;
                    winHit = max(winHit, (winOpen_1 * wallV_1) * distFade_1);
                    if (vis <= 0.00999999977648258209228515625f)
                    {
                        break;
                    }
                }
            }
        }
        cell = to;
        cellData = toData;
        tPrev = t;
        if (alongX)
        {
            next.x += delta.x;
        }
        else
        {
            next.y += delta.y;
        }
    }
    float _6725;
    if (wallOccW > 9.9999997473787516355514526367188e-05f)
    {
        _6725 = wallOccTSum / wallOccW;
    }
    else
    {
        _6725 = 0.0f;
    }
    return float3(vis, winHit * vis, _6725);
}

void clipAxisSlab(float orig, float dir, float lo, float hi, inout float tEnter, inout float tExit)
{
    if (abs(dir) < 9.9999999747524270787835121154785e-07f)
    {
        if ((orig < lo) || (orig > hi))
        {
            tEnter = 1000000.0f;
            tExit = -1000000.0f;
        }
        return;
    }
    float invD = 1.0f / dir;
    float a = (lo - orig) * invD;
    float b = (hi - orig) * invD;
    tEnter = max(tEnter, min(a, b));
    tExit = min(tExit, max(a, b));
}

float2 sceneOf(float3 q)
{
    return float2(32.0f * (q.x - q.y), (16.0f * (q.x + q.y)) - (40.0f * q.z)) + ambient_frame.xy;
}

float rayStepOf(float relT, float dtBase, float sCap, float relTCap)
{
    if (relT <= 0.0f)
    {
        return 0.0f;
    }
    float _8535;
    if (relT <= relTCap)
    {
        _8535 = log(1.0f + ((0.03599999845027923583984375f * relT) / dtBase)) / 0.03599999845027923583984375f;
    }
    else
    {
        _8535 = sCap + ((relT - relTCap) / 0.20000000298023223876953125f);
    }
    return _8535;
}

float rayRelT(float s, float dtBase, float sCap, float relTCap)
{
    float _8506;
    if (s <= sCap)
    {
        _8506 = (dtBase / 0.03599999845027923583984375f) * (exp(0.03599999845027923583984375f * s) - 1.0f);
    }
    else
    {
        _8506 = relTCap + (0.20000000298023223876953125f * (s - sCap));
    }
    return _8506;
}

int2 voxelCell(float2 xy, int size)
{
    return clamp(int2(floor(xy * 8.0f)), int2(0, 0), (size - 1).xx);
}

int4 voxelColumn(int2 cell, inout int2 cachedCell, inout int4 cachedBounds)
{
    if (any(bool2(cell.x != cachedCell.x, cell.y != cachedCell.y)))
    {
        cachedBounds = int4((contactMap.Load(int3(cell, 0)) * 255.0f) + 0.5f.xxxx);
        cachedCell = cell;
    }
    return cachedBounds;
}

float canopyBlockedTexel(int4 data, int slabMask16, bool hasBand1, float canopyClearZ, float qPrevZ, float qZ, float pen, float smoothRoofTop)
{
    bool _2461 = data.w == 0;
    bool _2469;
    if (!_2461)
    {
        _2469 = data.w == 255;
    }
    else
    {
        _2469 = _2461;
    }
    if (_2469)
    {
        return 0.0f;
    }
    bool hasCeil1 = (data.x & 32) != 0;
    bool hasAnyUpper = (data.x & 64) != 0;
    bool _2488 = (!hasCeil1) && (!hasAnyUpper);
    bool _2494;
    if (_2488)
    {
        _2494 = data.w <= 1;
    }
    else
    {
        _2494 = _2488;
    }
    if (_2494)
    {
        return 0.0f;
    }
    float qBase = float(((data.y * 256) + data.z) - 32768) / 256.0f;
    float prevRel = qPrevZ - qBase;
    float curRel = qZ - qBase;
    float topScale = hasBand1 ? 4.0f : 8.0f;
    float _2524;
    if (data.w >= 2)
    {
        float _2529;
        if (smoothRoofTop >= 0.0f)
        {
            _2529 = smoothRoofTop;
        }
        else
        {
            _2529 = float(data.w - 2) / topScale;
        }
        _2524 = _2529;
    }
    else
    {
        _2524 = -1.0f;
    }
    float canopyTop = _2524;
    float botPen = min(pen, 0.14000000059604644775390625f);
    float topPen = min(pen, 0.62000000476837158203125f);
    if (prevRel > ((max(canopyTop, 2.9500000476837158203125f) + 0.3499999940395355224609375f) + (0.64999997615814208984375f * topPen)))
    {
        return 0.0f;
    }
    float occ = 0.0f;
    float clear1 = 1.0f - smoothstep(2.730000019073486328125f, 2.8900001049041748046875f, canopyClearZ);
    if (hasCeil1 && (clear1 > 0.001000000047497451305389404296875f))
    {
        float top1 = max(canopyTop, 3.13000011444091796875f);
        occ = max(occ, (clear1 * smoothstep(2.849999904632568359375f - botPen, 2.849999904632568359375f + botPen, curRel)) * (1.0f - smoothstep(top1 - (0.3499999940395355224609375f * topPen), top1 + (0.64999997615814208984375f * topPen), prevRel)));
    }
    int topUpperStory = 1;
    int _2604;
    if (hasBand1)
    {
        _2604 = slabMask16 & 65534;
    }
    else
    {
        int _2612;
        if (hasAnyUpper)
        {
            _2612 = (data.x & 28) | 2;
        }
        else
        {
            _2612 = 0;
        }
        _2604 = _2612;
    }
    int upperBits = _2604;
    while (upperBits != 0)
    {
        int k = firstbitlow(upperBits) + 1;
        upperBits &= (upperBits - 1);
        topUpperStory = k;
        float slabH = float(k) * 2.9500000476837158203125f;
        float clearK = 1.0f - smoothstep(slabH - 0.2199999988079071044921875f, slabH - 0.0599999986588954925537109375f, canopyClearZ);
        if (clearK > 0.001000000047497451305389404296875f)
        {
            float prevH = float(k - 1) * 2.9500000476837158203125f;
            float botK = lerp(prevH - 0.100000001490116119384765625f, slabH - 0.100000001490116119384765625f, smoothstep(prevH - 0.2199999988079071044921875f, prevH - 0.0599999986588954925537109375f, canopyClearZ));
            float topK = max(canopyTop, slabH + 0.180000007152557373046875f);
            occ = max(occ, (clearK * smoothstep(botK - botPen, botK + botPen, curRel)) * (1.0f - smoothstep(topK - (0.3499999940395355224609375f * topPen), topK + (0.64999997615814208984375f * topPen), prevRel)));
        }
    }
    if (canopyTop >= 2.900000095367431640625f)
    {
        float roofStories = max(floor((canopyTop + 0.0500000007450580596923828125f) / 2.9500000476837158203125f), 1.0f);
        float _2717;
        if (hasCeil1 || hasAnyUpper)
        {
            _2717 = min(roofStories, float(topUpperStory));
        }
        else
        {
            _2717 = roofStories;
        }
        float eaveStories = _2717;
        float eaveBase = eaveStories * 2.9500000476837158203125f;
        float clearE = 1.0f - smoothstep(eaveBase - 0.2199999988079071044921875f, eaveBase - 0.0599999986588954925537109375f, canopyClearZ);
        if (clearE > 0.001000000047497451305389404296875f)
        {
            float topR = max(canopyTop, eaveBase + 0.180000007152557373046875f);
            occ = max(occ, (clearE * smoothstep((eaveBase - 0.14000000059604644775390625f) - botPen, (eaveBase - 0.14000000059604644775390625f) + botPen, curRel)) * (1.0f - smoothstep(topR - (0.3499999940395355224609375f * topPen), topR + (0.64999997615814208984375f * topPen), prevRel)));
        }
    }
    return occ;
}

float canopyOcclusionAt(float2 _point, float canopyClearZ, float qPrevZ, float qZ, float pen)
{
    float2 size = ambient_drift.zw;
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2788;
    if (orientation == 1)
    {
        _2788 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2802;
        if (orientation == 2)
        {
            _2802 = size - _point;
        }
        else
        {
            float2 _2811;
            if (orientation == 3)
            {
                _2811 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2811 = _point;
            }
            _2802 = _2811;
        }
        _2788 = _2802;
    }
    float2 source = _2788;
    bool _2829 = any(bool2(source.x < 0.0f.xx.x, source.y < 0.0f.xx.y));
    bool _2837;
    if (!_2829)
    {
        _2837 = any(bool2(source.x >= size.x, source.y >= size.y));
    }
    else
    {
        _2837 = _2829;
    }
    if (_2837)
    {
        return 0.0f;
    }
    uint _2844_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2844_dummy_parameter));
    bool _2851 = mapSize.y >= (mapSize.x * 2);
    bool _2857;
    if (_2851)
    {
        _2857 = mapSize.x > 1;
    }
    else
    {
        _2857 = _2851;
    }
    bool hasBand1 = _2857;
    int2 _2860;
    if (hasBand1)
    {
        _2860 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2860 = mapSize;
    }
    int2 baseSize = _2860;
    float2 fPos = (source * (float2(baseSize) / max(size, 1.0f.xx))) - 0.5f.xx;
    int2 i0 = int2(floor(fPos));
    float2 f = frac(fPos);
    int2 maxIdx = baseSize - int2(1, 1);
    int2 p00 = clamp(i0, int2(0, 0), maxIdx);
    int2 p10 = clamp(i0 + int2(1, 0), int2(0, 0), maxIdx);
    int2 p01 = clamp(i0 + int2(0, 1), int2(0, 0), maxIdx);
    int2 p11 = clamp(i0 + int2(1, 1), int2(0, 0), maxIdx);
    int4 c00 = int4((overheadMap.Load(int3(p00, 0)) * 255.0f) + 0.5f.xxxx);
    bool _2925 = (c00.x & 128) != 0;
    bool _2931;
    if (_2925)
    {
        _2931 = all(bool2(i0.x >= int2(0, 0).x, i0.y >= int2(0, 0).y));
    }
    else
    {
        _2931 = _2925;
    }
    bool homogeneous = _2931;
    bool _2940;
    if (homogeneous)
    {
        _2940 = (c00.x & 96) == 0;
    }
    else
    {
        _2940 = homogeneous;
    }
    bool _2946;
    if (_2940)
    {
        _2946 = c00.w <= 1;
    }
    else
    {
        _2946 = _2940;
    }
    if (_2946)
    {
        return 0.0f;
    }
    int4 c10 = c00;
    int4 c01 = c00;
    int4 c11 = c00;
    if (!homogeneous)
    {
        c10 = int4((overheadMap.Load(int3(p10, 0)) * 255.0f) + 0.5f.xxxx);
        c01 = int4((overheadMap.Load(int3(p01, 0)) * 255.0f) + 0.5f.xxxx);
        c11 = int4((overheadMap.Load(int3(p11, 0)) * 255.0f) + 0.5f.xxxx);
    }
    int rUnion = ((c00.x | c10.x) | c01.x) | c11.x;
    int aMax = max(max(c00.w, c10.w), max(c01.w, c11.w));
    if (((rUnion & 96) == 0) && (aMax <= 1))
    {
        return 0.0f;
    }
    bool _3020 = c00.w != 0;
    bool _3026;
    if (_3020)
    {
        _3026 = c00.w != 255;
    }
    else
    {
        _3026 = _3020;
    }
    bool v00 = _3026;
    bool _3030 = c10.w != 0;
    bool _3036;
    if (_3030)
    {
        _3036 = c10.w != 255;
    }
    else
    {
        _3036 = _3030;
    }
    bool v10 = _3036;
    bool _3040 = c01.w != 0;
    bool _3046;
    if (_3040)
    {
        _3046 = c01.w != 255;
    }
    else
    {
        _3046 = _3040;
    }
    bool v01 = _3046;
    bool _3050 = c11.w != 0;
    bool _3056;
    if (_3050)
    {
        _3056 = c11.w != 255;
    }
    else
    {
        _3056 = _3050;
    }
    bool v11 = _3056;
    if ((((!v00) && (!v10)) && (!v01)) && (!v11))
    {
        return 0.0f;
    }
    float _3073;
    if (v00)
    {
        _3073 = float(((c00.y * 256) + c00.z) - 32768) / 256.0f;
    }
    else
    {
        float _3087;
        if (v10)
        {
            _3087 = float(((c10.y * 256) + c10.z) - 32768) / 256.0f;
        }
        else
        {
            float _3101;
            if (v01)
            {
                _3101 = float(((c01.y * 256) + c01.z) - 32768) / 256.0f;
            }
            else
            {
                _3101 = float(((c11.y * 256) + c11.z) - 32768) / 256.0f;
            }
            _3087 = _3101;
        }
        _3073 = _3087;
    }
    float refBase = _3073;
    if ((qZ - refBase) < 2.5299999713897705078125f)
    {
        return 0.0f;
    }
    float roofOcc = 0.0f;
    if (aMax >= 2)
    {
        float topScale = hasBand1 ? 4.0f : 8.0f;
        if ((qPrevZ - refBase) <= (((float(aMax - 2) / topScale) + 0.60000002384185791015625f) + min(pen, 0.62000000476837158203125f)))
        {
            float2 um = 1.0f.xx - f;
            float4 wx = float4(((um.x * um.x) * um.x) / 6.0f, (((((3.0f * f.x) * f.x) * f.x) - ((6.0f * f.x) * f.x)) + 4.0f) / 6.0f, (((((((-3.0f) * f.x) * f.x) * f.x) + ((3.0f * f.x) * f.x)) + (3.0f * f.x)) + 1.0f) / 6.0f, ((f.x * f.x) * f.x) / 6.0f);
            float4 wy = float4(((um.y * um.y) * um.y) / 6.0f, (((((3.0f * f.y) * f.y) * f.y) - ((6.0f * f.y) * f.y)) + 4.0f) / 6.0f, (((((((-3.0f) * f.y) * f.y) * f.y) + ((3.0f * f.y) * f.y)) + (3.0f * f.y)) + 1.0f) / 6.0f, ((f.y * f.y) * f.y) / 6.0f);
            float2 invM = 1.0f.xx / float2(max(mapSize, int2(1, 1)));
            int2 gTL = clamp(i0 - int2(1, 1), int2(0, 0), max((maxIdx - int2(1, 1)), int2(0, 0)));
            int2 gTR = clamp(i0 + int2(1, -1), int2(0, 0), max((maxIdx - int2(1, 1)), int2(0, 0)));
            int2 gBL = clamp(i0 + int2(-1, 1), int2(0, 0), max((maxIdx - int2(1, 1)), int2(0, 0)));
            int2 gBR = clamp(i0 + int2(1, 1), int2(0, 0), max((maxIdx - int2(1, 1)), int2(0, 0)));
            float4 qTL = floor((overheadMap.GatherAlpha(_overheadMap_sampler, (float2(gTL) + 1.0f.xx) * invM) * 255.0f) + 0.5f.xxxx);
            float4 qTR = floor((overheadMap.GatherAlpha(_overheadMap_sampler, (float2(gTR) + 1.0f.xx) * invM) * 255.0f) + 0.5f.xxxx);
            float4 qBL = floor((overheadMap.GatherAlpha(_overheadMap_sampler, (float2(gBL) + 1.0f.xx) * invM) * 255.0f) + 0.5f.xxxx);
            float4 qBR = floor((overheadMap.GatherAlpha(_overheadMap_sampler, (float2(gBR) + 1.0f.xx) * invM) * 255.0f) + 0.5f.xxxx);
            float4 vTL = step(1.5f.xxxx, qTL) * step(qTL, 254.5f.xxxx);
            float4 vTR = step(1.5f.xxxx, qTR) * step(qTR, 254.5f.xxxx);
            float4 vBL = step(1.5f.xxxx, qBL) * step(qBL, 254.5f.xxxx);
            float4 vBR = step(1.5f.xxxx, qBR) * step(qBR, 254.5f.xxxx);
            float4 wTL = vTL * float4(wx.x * wy.y, wx.y * wy.y, wx.y * wy.x, wx.x * wy.x);
            float4 wTR = vTR * float4(wx.z * wy.y, wx.w * wy.y, wx.w * wy.x, wx.z * wy.x);
            float4 wBL = vBL * float4(wx.x * wy.w, wx.y * wy.w, wx.y * wy.z, wx.x * wy.z);
            float4 wBR = vBR * float4(wx.z * wy.w, wx.w * wy.w, wx.w * wy.z, wx.z * wy.z);
            float roofW = ((dot(wTL, 1.0f.xxxx) + dot(wTR, 1.0f.xxxx)) + dot(wBL, 1.0f.xxxx)) + dot(wBR, 1.0f.xxxx);
            if (roofW > 9.9999997473787516355514526367188e-05f)
            {
                float sumTop = (((dot(wTL, qTL - 2.0f.xxxx) + dot(wTR, qTR - 2.0f.xxxx)) + dot(wBL, qBL - 2.0f.xxxx)) + dot(wBR, qBR - 2.0f.xxxx)) / topScale;
                float smoothRoofTop = sumTop / roofW;
                bool _3553 = c00.w >= 2;
                bool _3559;
                if (_3553)
                {
                    _3559 = c00.w != 255;
                }
                else
                {
                    _3559 = _3553;
                }
                int4 _3560;
                if (_3559)
                {
                    _3560 = c00;
                }
                else
                {
                    bool _3567 = c10.w >= 2;
                    bool _3573;
                    if (_3567)
                    {
                        _3573 = c10.w != 255;
                    }
                    else
                    {
                        _3573 = _3567;
                    }
                    int4 _3574;
                    if (_3573)
                    {
                        _3574 = c10;
                    }
                    else
                    {
                        bool _3581 = c01.w >= 2;
                        bool _3587;
                        if (_3581)
                        {
                            _3587 = c01.w != 255;
                        }
                        else
                        {
                            _3587 = _3581;
                        }
                        bool4 _3591 = _3587.xxxx;
                        _3574 = int4(_3591.x ? c01.x : c11.x, _3591.y ? c01.y : c11.y, _3591.z ? c01.z : c11.z, _3591.w ? c01.w : c11.w);
                    }
                    _3560 = _3574;
                }
                int4 cRef = _3560;
                int4 param = cRef;
                int param_1 = 0;
                bool param_2 = hasBand1;
                float param_3 = canopyClearZ;
                float param_4 = qPrevZ;
                float param_5 = qZ;
                float param_6 = pen;
                float param_7 = smoothRoofTop;
                roofOcc = clamp(roofW, 0.0f, 1.0f) * canopyBlockedTexel(param, param_1, param_2, param_3, param_4, param_5, param_6, param_7);
            }
        }
    }
    if (((rUnion & 96) == 0) || (roofOcc >= 1.0f))
    {
        return roofOcc;
    }
    int baseMax = max(max(((c00.y * 256) + c00.z), ((c10.y * 256) + c10.z)), max(((c01.y * 256) + c01.z), ((c11.y * 256) + c11.z)));
    if ((qPrevZ - (float(baseMax - 32768) / 256.0f)) > (3.2999999523162841796875f + (0.64999997615814208984375f * min(pen, 0.62000000476837158203125f))))
    {
        return roofOcc;
    }
    int s00 = 0;
    int s10 = 0;
    int s01 = 0;
    int s11 = 0;
    bool _3678;
    if (hasBand1)
    {
        _3678 = (rUnion & 64) != 0;
    }
    else
    {
        _3678 = hasBand1;
    }
    if (_3678)
    {
        int2 bOff = int2(0, baseSize.y);
        if ((c00.x & 64) != 0)
        {
            int4 d = int4((overheadMap.Load(int3(p00 + bOff, 0)) * 255.0f) + 0.5f.xxxx);
            s00 = d.z | (d.w << 8);
        }
        if ((c10.x & 64) != 0)
        {
            int4 d_1 = int4((overheadMap.Load(int3(p10 + bOff, 0)) * 255.0f) + 0.5f.xxxx);
            s10 = d_1.z | (d_1.w << 8);
        }
        if ((c01.x & 64) != 0)
        {
            int4 d_2 = int4((overheadMap.Load(int3(p01 + bOff, 0)) * 255.0f) + 0.5f.xxxx);
            s01 = d_2.z | (d_2.w << 8);
        }
        if ((c11.x & 64) != 0)
        {
            int4 d_3 = int4((overheadMap.Load(int3(p11 + bOff, 0)) * 255.0f) + 0.5f.xxxx);
            s11 = d_3.z | (d_3.w << 8);
        }
    }
    float _3782;
    if ((c00.x & 96) != 0)
    {
        int4 param_8 = int4(c00.xyz, 1);
        int param_9 = s00;
        bool param_10 = hasBand1;
        float param_11 = canopyClearZ;
        float param_12 = qPrevZ;
        float param_13 = qZ;
        float param_14 = pen;
        float param_15 = -1.0f;
        _3782 = canopyBlockedTexel(param_8, param_9, param_10, param_11, param_12, param_13, param_14, param_15);
    }
    else
    {
        _3782 = 0.0f;
    }
    float b00 = _3782;
    float _3814;
    if ((c10.x & 96) != 0)
    {
        int4 param_16 = int4(c10.xyz, 1);
        int param_17 = s10;
        bool param_18 = hasBand1;
        float param_19 = canopyClearZ;
        float param_20 = qPrevZ;
        float param_21 = qZ;
        float param_22 = pen;
        float param_23 = -1.0f;
        _3814 = canopyBlockedTexel(param_16, param_17, param_18, param_19, param_20, param_21, param_22, param_23);
    }
    else
    {
        _3814 = 0.0f;
    }
    float b10 = _3814;
    float _3845;
    if ((c01.x & 96) != 0)
    {
        int4 param_24 = int4(c01.xyz, 1);
        int param_25 = s01;
        bool param_26 = hasBand1;
        float param_27 = canopyClearZ;
        float param_28 = qPrevZ;
        float param_29 = qZ;
        float param_30 = pen;
        float param_31 = -1.0f;
        _3845 = canopyBlockedTexel(param_24, param_25, param_26, param_27, param_28, param_29, param_30, param_31);
    }
    else
    {
        _3845 = 0.0f;
    }
    float b01 = _3845;
    float _3876;
    if ((c11.x & 96) != 0)
    {
        int4 param_32 = int4(c11.xyz, 1);
        int param_33 = s11;
        bool param_34 = hasBand1;
        float param_35 = canopyClearZ;
        float param_36 = qPrevZ;
        float param_37 = qZ;
        float param_38 = pen;
        float param_39 = -1.0f;
        _3876 = canopyBlockedTexel(param_32, param_33, param_34, param_35, param_36, param_37, param_38, param_39);
    }
    else
    {
        _3876 = 0.0f;
    }
    float b11 = _3876;
    return max(roofOcc, lerp(lerp(b00, b10, f.x), lerp(b01, b11, f.x), f.y));
}

bool voxelColumnOverlap(float2 xy, float qMinZ, float qMaxZ, int size, float2 lotSz, inout int2 cachedCell, inout int4 cachedBounds)
{
    bool _6786 = xy.x < (-0.449999988079071044921875f);
    bool _6793;
    if (!_6786)
    {
        _6793 = xy.y < (-0.449999988079071044921875f);
    }
    else
    {
        _6793 = _6786;
    }
    bool _6803;
    if (!_6793)
    {
        _6803 = xy.x > (lotSz.x + 0.449999988079071044921875f);
    }
    else
    {
        _6803 = _6793;
    }
    bool _6813;
    if (!_6803)
    {
        _6813 = xy.y > (lotSz.y + 0.449999988079071044921875f);
    }
    else
    {
        _6813 = _6803;
    }
    if (_6813)
    {
        return false;
    }
    float2 param = xy;
    int param_1 = size;
    int2 cell = voxelCell(param, param_1);
    int2 delta = abs(cell - cachedCell);
    bool _6830 = cachedBounds.x == 0;
    bool _6841;
    if (_6830)
    {
        _6841 = max(delta.x, delta.y) < cachedBounds.y;
    }
    else
    {
        _6841 = _6830;
    }
    if (_6841)
    {
        return false;
    }
    int2 param_2 = cell;
    int2 param_3 = cachedCell;
    int4 param_4 = cachedBounds;
    int4 _6852 = voxelColumn(param_2, param_3, param_4);
    cachedCell = param_3;
    cachedBounds = param_4;
    int4 bounds = _6852;
    bool _6857 = bounds.x == 0;
    bool _6871;
    if (!_6857)
    {
        _6871 = qMinZ > ((float(bounds.x - 1) * 0.125f) - 3.61999988555908203125f);
    }
    else
    {
        _6871 = _6857;
    }
    if (_6871)
    {
        return false;
    }
    bool _6877 = bounds.y > 0;
    bool _6889;
    if (_6877)
    {
        _6889 = qMaxZ < ((float(bounds.y - 1) * 0.125f) - 4.38000011444091796875f);
    }
    else
    {
        _6889 = _6877;
    }
    if (_6889)
    {
        return false;
    }
    bool _6895 = bounds.z == 0;
    bool _6907;
    if (!_6895)
    {
        _6907 = qMinZ > ((float(bounds.z - 1) * 0.125f) - 3.61999988555908203125f);
    }
    else
    {
        _6907 = _6895;
    }
    if (_6907)
    {
        bool _6912 = bounds.w == 0;
        bool _6924;
        if (!_6912)
        {
            _6924 = qMaxZ < ((float(bounds.w - 1) * 0.125f) - 4.38000011444091796875f);
        }
        else
        {
            _6924 = _6912;
        }
        if (_6924)
        {
            return false;
        }
    }
    return true;
}

bool nearWindow(int2 at, float2 u, int row, int2 size, int bandH, int stories)
{
    int2 param = at;
    int param_1 = 4;
    int param_2 = row;
    int2 param_3 = size;
    int param_4 = bandH;
    int param_5 = stories;
    int here = maskCatFast(param, param_1, param_2, param_3, param_4, param_5);
    bool _1478 = u.x < 0.2199999988079071044921875f;
    bool _1484;
    if (_1478)
    {
        _1484 = (here & 64) != 0;
    }
    else
    {
        _1484 = _1478;
    }
    if (_1484)
    {
        return true;
    }
    bool _1491 = u.y < 0.2199999988079071044921875f;
    bool _1497;
    if (_1491)
    {
        _1497 = (here & 128) != 0;
    }
    else
    {
        _1497 = _1491;
    }
    if (_1497)
    {
        return true;
    }
    bool _1504 = u.x > 0.7799999713897705078125f;
    bool _1523;
    if (_1504)
    {
        int2 param_6 = at + int2(1, 0);
        int param_7 = 4;
        int param_8 = row;
        int2 param_9 = size;
        int param_10 = bandH;
        int param_11 = stories;
        _1523 = (maskCatFast(param_6, param_7, param_8, param_9, param_10, param_11) & 64) != 0;
    }
    else
    {
        _1523 = _1504;
    }
    if (_1523)
    {
        return true;
    }
    bool _1529 = u.y > 0.7799999713897705078125f;
    bool _1548;
    if (_1529)
    {
        int2 param_12 = at + int2(0, 1);
        int param_13 = 4;
        int param_14 = row;
        int2 param_15 = size;
        int param_16 = bandH;
        int param_17 = stories;
        _1548 = (maskCatFast(param_12, param_13, param_14, param_15, param_16, param_17) & 128) != 0;
    }
    else
    {
        _1548 = _1529;
    }
    if (_1548)
    {
        return true;
    }
    bool _1558 = abs(u.x - u.y) >= 0.2199999988079071044921875f;
    bool _1569;
    if (_1558)
    {
        _1569 = abs((u.x + u.y) - 1.0f) >= 0.2199999988079071044921875f;
    }
    else
    {
        _1569 = _1558;
    }
    if (_1569)
    {
        return false;
    }
    int2 param_18 = at;
    int param_19 = 0;
    int param_20 = row;
    int2 param_21 = size;
    int param_22 = bandH;
    int param_23 = stories;
    return (maskCatFast(param_18, param_19, param_20, param_21, param_22, param_23) & 1) != 0;
}

bool hullNeedsFraction(float4 whole, float lower, float upper)
{
    float4 gap = max(lower.xxxx - (whole + 1.0f.xxxx), whole - upper.xxxx);
    return any(bool4(gap.x <= 0.00390625f.xxxx.x, gap.y <= 0.00390625f.xxxx.y, gap.z <= 0.00390625f.xxxx.z, gap.w <= 0.00390625f.xxxx.w));
}

float sampleHullIntervalSlice(float2 op, float kMin, float kMax, float pad, float kTop, int yOffset, int2 sliceMax, float2 invVSize)
{
    float2 p = op - 0.5f.xx;
    int2 i0 = int2(floor(p));
    int2 gi = clamp(i0, int2(0, 0), max((sliceMax - int2(1, 1)), int2(0, 0)));
    float2 gUv = (float2(gi) + float2(1.0f, float(yOffset) + 1.0f)) * invVSize;
    float4 gR = voxelMap.GatherRed(_voxelMap_sampler, gUv) * 255.0f;
    float maxR = max(max(gR.x, gR.y), max(gR.z, gR.w));
    bool _6993 = maxR < 0.5f;
    bool _7004;
    if (!_6993)
    {
        _7004 = (maxR - 14.8999996185302734375f) < (kMin - pad);
    }
    else
    {
        _7004 = _6993;
    }
    if (_7004)
    {
        return 0.0f;
    }
    float4 gG = 0.0f.xxxx;
    bool _7014 = (kMin - pad) < (-15.0f);
    bool _7034;
    if (!_7014)
    {
        float4 param = floor(gR + 0.5f.xxxx) - 16.0f.xxxx;
        float param_1 = kMin - pad;
        float param_2 = kMin + kTop;
        _7034 = hullNeedsFraction(param, param_1, param_2);
    }
    else
    {
        _7034 = _7014;
    }
    if (_7034)
    {
        gG = voxelMap.GatherGreen(_voxelMap_sampler, gUv) * 255.0f;
    }
    float4 fCode = (floor(gR + 0.5f.xxxx) * 256.0f) + floor(gG + 0.5f.xxxx);
    float maxFrontCode = max(max(fCode.x, fCode.y), max(fCode.z, fCode.w));
    if (maxFrontCode < ((((kMin - pad) + 16.0f) * 256.0f) - 1.0f))
    {
        return 0.0f;
    }
    float4 gB = voxelMap.GatherBlue(_voxelMap_sampler, gUv) * 255.0f;
    float4 gap = max(max(0.5f.xxxx - gR, (kMin - pad).xxxx - (gR - 14.8999996185302734375f.xxxx)), (gB - 16.1000003814697265625f.xxxx) - (kMax + pad).xxxx);
    if (min(min(gap.x, gap.y), min(gap.z, gap.w)) > 0.0f)
    {
        return 0.0f;
    }
    float2 f = clamp(p - float2(gi), 0.0f.xx, 1.0f.xx);
    float4 gA = 0.0f.xxxx;
    float4 param_3 = floor(gB + 0.5f.xxxx) - 16.0f.xxxx;
    float param_4 = kMax - kTop;
    float param_5 = kMax + pad;
    if (hullNeedsFraction(param_3, param_4, param_5))
    {
        gA = voxelMap.GatherAlpha(_voxelMap_sampler, gUv) * 255.0f;
    }
    float4 bCode = (floor(gB + 0.5f.xxxx) * 256.0f) + floor(gA + 0.5f.xxxx);
    float4 fk = (fCode * 0.00390625f) - 16.0f.xxxx;
    float4 bk = (bCode * 0.00390625f) - 16.0f.xxxx;
    float4 nz = step(0.5f.xxxx, fCode);
    float4 vv = (nz * smoothstep((-pad).xxxx, kTop.xxxx, fk - kMin.xxxx)) * smoothstep((-pad).xxxx, kTop.xxxx, kMax.xxxx - bk);
    return lerp(lerp(vv.w, vv.z, f.x), lerp(vv.x, vv.y, f.x), f.y);
}

float evalHullInterval3D(float3 qSub, float3 halfStepQ, float pad, float kTop, int2 oSize, int halfH, float topMarginHalf, int2 sliceMax, float2 lotSz, float2 invVSize)
{
    float2 op0 = float2(((qSub.x - qSub.y) + lotSz.x) * 16.0f, (((qSub.x + qSub.y) * 8.0f) - (qSub.z * 20.0f)) + topMarginHalf);
    bool _7242 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _7252;
    if (!_7242)
    {
        _7252 = op0.x >= float(oSize.x);
    }
    else
    {
        _7252 = _7242;
    }
    bool _7261;
    if (!_7252)
    {
        _7261 = op0.y >= float(halfH);
    }
    else
    {
        _7261 = _7252;
    }
    if (_7261)
    {
        return 0.0f;
    }
    float k0Mid = (qSub.x + qSub.y) + (0.800000011920928955078125f * qSub.z);
    float dk0 = abs((halfStepQ.x + halfStepQ.y) + (0.800000011920928955078125f * halfStepQ.z));
    float2 param = op0;
    float param_1 = k0Mid - dk0;
    float param_2 = k0Mid + dk0;
    float param_3 = pad;
    float param_4 = kTop;
    int param_5 = 0;
    int2 param_6 = sliceMax;
    float2 param_7 = invVSize;
    float in0 = sampleHullIntervalSlice(param, param_1, param_2, param_3, param_4, param_5, param_6, param_7);
    if (in0 <= 0.004999999888241291046142578125f)
    {
        return 0.0f;
    }
    float3 qB = float3(lotSz.y - qSub.y, qSub.x, qSub.z);
    float2 op1 = float2(((qB.x - qB.y) + lotSz.x) * 16.0f, (((qB.x + qB.y) * 8.0f) - (qB.z * 20.0f)) + topMarginHalf);
    bool _7349 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _7359;
    if (!_7349)
    {
        _7359 = op1.x >= float(oSize.x);
    }
    else
    {
        _7359 = _7349;
    }
    bool _7368;
    if (!_7359)
    {
        _7368 = op1.y >= float(halfH);
    }
    else
    {
        _7368 = _7359;
    }
    if (_7368)
    {
        return 0.0f;
    }
    float k1Mid = (qB.x + qB.y) + (0.800000011920928955078125f * qB.z);
    float dk1 = abs(((-halfStepQ.y) + halfStepQ.x) + (0.800000011920928955078125f * halfStepQ.z));
    float2 param_8 = op1;
    float param_9 = k1Mid - dk1;
    float param_10 = k1Mid + dk1;
    float param_11 = pad;
    float param_12 = kTop;
    int param_13 = halfH;
    int2 param_14 = sliceMax;
    float2 param_15 = invVSize;
    float in1 = sampleHullIntervalSlice(param_8, param_9, param_10, param_11, param_12, param_13, param_14, param_15);
    return min(in0, in1);
}

void stepHullCone4(float3 qMid, float3 dQ, float3 coneU, float3 coneV, float rTiles, float pad, float kTop, float distFade, int2 oSize, int halfH, float topMarginHalf, int2 sliceMax, float2 lotSz, float2 invVSize, inout float4 laneLit)
{
    float marginPx = (rTiles * 24.0f) + 3.0f;
    float2 op0Mid = float2(((qMid.x - qMid.y) + lotSz.x) * 16.0f, (((qMid.x + qMid.y) * 8.0f) - (qMid.z * 20.0f)) + topMarginHalf);
    float2 _8215 = (-marginPx).xx;
    bool _8217 = any(bool2(op0Mid.x < _8215.x, op0Mid.y < _8215.y));
    bool _8229;
    if (!_8217)
    {
        _8229 = op0Mid.x >= (float(oSize.x) + marginPx);
    }
    else
    {
        _8229 = _8217;
    }
    bool _8240;
    if (!_8229)
    {
        _8240 = op0Mid.y >= (float(halfH) + marginPx);
    }
    else
    {
        _8240 = _8229;
    }
    if (_8240)
    {
        return;
    }
    float3 qBMid = float3(lotSz.y - qMid.y, qMid.x, qMid.z);
    float2 op1Mid = float2(((qBMid.x - qBMid.y) + lotSz.x) * 16.0f, (((qBMid.x + qBMid.y) * 8.0f) - (qBMid.z * 20.0f)) + topMarginHalf);
    float2 _8281 = (-marginPx).xx;
    bool _8283 = any(bool2(op1Mid.x < _8281.x, op1Mid.y < _8281.y));
    bool _8295;
    if (!_8283)
    {
        _8295 = op1Mid.x >= (float(oSize.x) + marginPx);
    }
    else
    {
        _8295 = _8283;
    }
    bool _8306;
    if (!_8295)
    {
        _8306 = op1Mid.y >= (float(halfH) + marginPx);
    }
    else
    {
        _8306 = _8295;
    }
    if (_8306)
    {
        return;
    }
    float3 halfStepQ = dQ * 0.5f;
    if (rTiles <= 0.02199999988079071044921875f)
    {
        if (max(max(laneLit.x, laneLit.y), max(laneLit.z, laneLit.w)) > 0.006000000052154064178466796875f)
        {
            float3 param = qMid;
            float3 param_1 = halfStepQ;
            float param_2 = pad;
            float param_3 = kTop;
            int2 param_4 = oSize;
            int param_5 = halfH;
            float param_6 = topMarginHalf;
            int2 param_7 = sliceMax;
            float2 param_8 = lotSz;
            float2 param_9 = invVSize;
            float occC = evalHullInterval3D(param, param_1, param_2, param_3, param_4, param_5, param_6, param_7, param_8, param_9) * distFade;
            laneLit = min(laneLit, (1.0f - occC).xxxx);
        }
        return;
    }
    float3 uScaled = coneU * rTiles;
    float3 vScaled = coneV * rTiles;
    float3 off0 = (uScaled * 0.1599999964237213134765625f) + (vScaled * 0.36000001430511474609375f);
    float3 off1 = ((-uScaled) * 0.579999983310699462890625f) + (vScaled * 0.300000011920928955078125f);
    float3 off2 = ((-uScaled) * 0.439999997615814208984375f) - (vScaled * 0.680000007152557373046875f);
    float3 off3 = (uScaled * 0.86000001430511474609375f) + (vScaled * 0.0199999995529651641845703125f);
    float3 _8403[4] = { off0, off1, off2, off3 };
    float3 offsets[4] = _8403;
    for (int i = 0; i < 4; i++)
    {
        if (laneLit[i] <= 0.006000000052154064178466796875f)
        {
            continue;
        }
        float3 param_10 = qMid + offsets[i];
        float3 param_11 = halfStepQ;
        float param_12 = pad;
        float param_13 = kTop;
        int2 param_14 = oSize;
        int param_15 = halfH;
        float param_16 = topMarginHalf;
        int2 param_17 = sliceMax;
        float2 param_18 = lotSz;
        float2 param_19 = invVSize;
        float occ = evalHullInterval3D(param_10, param_11, param_12, param_13, param_14, param_15, param_16, param_17, param_18, param_19) * distFade;
        float4 _8452 = min(laneLit, (1.0f - occ).xxxx);
        int4 _8455 = i.xxxx;
        bool4 _8456 = bool4(int4(0, 1, 2, 3).x == _8455.x, int4(0, 1, 2, 3).y == _8455.y, int4(0, 1, 2, 3).z == _8455.z, int4(0, 1, 2, 3).w == _8455.w);
        laneLit = float4(_8456.x ? _8452.x : laneLit.x, _8456.y ? _8452.y : laneLit.y, _8456.z ? _8452.z : laneLit.z, _8456.w ? _8452.w : laneLit.w);
    }
}

float sceneryShellOcc(float2 sp, float2 scSize, float key, float shellDepth, float frontSoft)
{
    bool _7674 = any(bool2(sp.x < 1.0f.xx.x, sp.y < 1.0f.xx.y));
    bool _7684;
    if (!_7674)
    {
        float2 _7681 = scSize - 1.0f.xx;
        _7684 = any(bool2(sp.x >= _7681.x, sp.y >= _7681.y));
    }
    else
    {
        _7684 = _7674;
    }
    if (_7684)
    {
        return 0.0f;
    }
    float4 wFront = sceneryDepthMap.GatherRed(_sceneryDepthMap_sampler, sp / scSize);
    if (min(min(wFront.x, wFront.y), min(wFront.z, wFront.w)) >= 0.99989998340606689453125f)
    {
        return 0.0f;
    }
    float2 f = frac(sp - 0.5f.xx);
    float backSoft = max(0.180000007152557373046875f, 0.449999988079071044921875f * shellDepth);
    float4 vFront = step(wFront, 0.99989998340606689453125f.xxxx);
    float4 bFront = ((0.62000000476837158203125f.xxxx - wFront) / 0.0030000000260770320892333984375f.xxxx) - key.xxxx;
    float4 shl = (vFront * clamp((bFront + (0.550000011920928955078125f * frontSoft).xxxx) / frontSoft.xxxx, 0.0f.xxxx, 1.0f.xxxx)) * clamp((shellDepth.xxxx - bFront) / backSoft.xxxx, 0.0f.xxxx, 1.0f.xxxx);
    return lerp(lerp(shl.w, shl.z, f.x), lerp(shl.x, shl.y, f.x), f.y);
}

void stepSceneryCone4(float3 qMid, float3 dQ, float3 rotU, float3 rotV, float rTiles, float shellDepth, float frontSoft, float distFade, float2 scSize, inout int2 emptyBlock, inout float4 laneLit)
{
    float scScale = ambient_sceneryShadowView.z;
    float3 param = qMid;
    float2 spMid = ambient_sceneryShadowView.xy + (sceneOf(param) * scScale);
    float marginPx = (((rTiles * 42.0f) + 3.0f) * scScale) + 2.0f;
    float2 _7802 = (-marginPx).xx;
    bool _7804 = any(bool2(spMid.x < _7802.x, spMid.y < _7802.y));
    bool _7815;
    if (!_7804)
    {
        float2 _7812 = scSize + marginPx.xx;
        _7815 = any(bool2(spMid.x >= _7812.x, spMid.y >= _7812.y));
    }
    else
    {
        _7815 = _7804;
    }
    if (_7815)
    {
        return;
    }
    int2 block = int2(clamp(spMid, 0.0f.xx, scSize - 1.0f.xx)) / int2(16, 16);
    if (all(bool2(block.x == emptyBlock.x, block.y == emptyBlock.y)))
    {
        return;
    }
    if (sceneryCoverageMap.Load(int3(block, 0)).x == 0.0f)
    {
        emptyBlock = block;
        return;
    }
    float kMid = (qMid.x + qMid.y) + (0.800000011920928955078125f * qMid.z);
    float dkHalf = 0.5f * abs((dQ.x + dQ.y) + (0.800000011920928955078125f * dQ.z));
    float effFront = frontSoft + dkHalf;
    float effShell = shellDepth + dkHalf;
    if (rTiles <= 0.02199999988079071044921875f)
    {
        if (max(max(laneLit.x, laneLit.y), max(laneLit.z, laneLit.w)) > 0.006000000052154064178466796875f)
        {
            float2 param_1 = spMid;
            float2 param_2 = scSize;
            float param_3 = kMid;
            float param_4 = effShell;
            float param_5 = effFront;
            float occC = sceneryShellOcc(param_1, param_2, param_3, param_4, param_5) * distFade;
            laneLit = min(laneLit, (1.0f - occC).xxxx);
        }
        return;
    }
    float3 uScaled = rotU * rTiles;
    float3 vScaled = rotV * rTiles;
    float3 off0 = (uScaled * 0.1599999964237213134765625f) + (vScaled * 0.36000001430511474609375f);
    float3 off1 = ((-uScaled) * 0.579999983310699462890625f) + (vScaled * 0.300000011920928955078125f);
    float3 off2 = ((-uScaled) * 0.439999997615814208984375f) - (vScaled * 0.680000007152557373046875f);
    float3 off3 = (uScaled * 0.86000001430511474609375f) + (vScaled * 0.0199999995529651641845703125f);
    if (laneLit.x > 0.006000000052154064178466796875f)
    {
        float2 sp0 = spMid + (float2(32.0f * (off0.x - off0.y), (16.0f * (off0.x + off0.y)) - (40.0f * off0.z)) * scScale);
        float2 param_6 = sp0;
        float2 param_7 = scSize;
        float param_8 = ((kMid + off0.x) + off0.y) + (0.800000011920928955078125f * off0.z);
        float param_9 = effShell;
        float param_10 = effFront;
        float occ0 = sceneryShellOcc(param_6, param_7, param_8, param_9, param_10) * distFade;
        laneLit.x = min(laneLit.x, 1.0f - occ0);
    }
    if (laneLit.y > 0.006000000052154064178466796875f)
    {
        float2 sp1 = spMid + (float2(32.0f * (off1.x - off1.y), (16.0f * (off1.x + off1.y)) - (40.0f * off1.z)) * scScale);
        float2 param_11 = sp1;
        float2 param_12 = scSize;
        float param_13 = ((kMid + off1.x) + off1.y) + (0.800000011920928955078125f * off1.z);
        float param_14 = effShell;
        float param_15 = effFront;
        float occ1 = sceneryShellOcc(param_11, param_12, param_13, param_14, param_15) * distFade;
        laneLit.y = min(laneLit.y, 1.0f - occ1);
    }
    if (laneLit.z > 0.006000000052154064178466796875f)
    {
        float2 sp2 = spMid + (float2(32.0f * (off2.x - off2.y), (16.0f * (off2.x + off2.y)) - (40.0f * off2.z)) * scScale);
        float2 param_16 = sp2;
        float2 param_17 = scSize;
        float param_18 = ((kMid + off2.x) + off2.y) + (0.800000011920928955078125f * off2.z);
        float param_19 = effShell;
        float param_20 = effFront;
        float occ2 = sceneryShellOcc(param_16, param_17, param_18, param_19, param_20) * distFade;
        laneLit.z = min(laneLit.z, 1.0f - occ2);
    }
    if (laneLit.w > 0.006000000052154064178466796875f)
    {
        float2 sp3 = spMid + (float2(32.0f * (off3.x - off3.y), (16.0f * (off3.x + off3.y)) - (40.0f * off3.z)) * scScale);
        float2 param_21 = sp3;
        float2 param_22 = scSize;
        float param_23 = ((kMid + off3.x) + off3.y) + (0.800000011920928955078125f * off3.z);
        float param_24 = effShell;
        float param_25 = effFront;
        float occ3 = sceneryShellOcc(param_21, param_22, param_23, param_24, param_25) * distFade;
        laneLit.w = min(laneLit.w, 1.0f - occ3);
    }
}

float3 sunMarchFast(float3 here, float start, float canopyClearZ, float scenerySelfGuard, float ignPhase, float ignAngle, int2 vSize, int stories)
{
    bool hasVoxels = vSize.x > 1;
    float2 invVSize = 1.0f.xx / float2(max(vSize, int2(1, 1)));
    uint _8627_dummy_parameter;
    float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _8627_dummy_parameter)));
    uint _8632_dummy_parameter;
    float2 scSize = float2(int2(spvTextureSize(sceneryDepthMap, uint(0), _8632_dummy_parameter)));
    bool _8637 = ambient_sceneryShadowView.w > 0.5f;
    bool _8643;
    if (_8637)
    {
        _8643 = scSize.x > 1.5f;
    }
    else
    {
        _8643 = _8637;
    }
    bool hasScenery = _8643;
    uint _8647_dummy_parameter;
    bool hasOverhead = int2(spvTextureSize(overheadMap, uint(0), _8647_dummy_parameter)).x > 1;
    int _8652;
    if (hasVoxels)
    {
        int2 param = vSize;
        _8652 = voxelAoRows(param);
    }
    else
    {
        _8652 = 1;
    }
    int vAoRows = _8652;
    int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
    uint _8671_dummy_parameter;
    int columnSize = int2(spvTextureSize(contactMap, uint(0), _8671_dummy_parameter)).x;
    bool hasColBounds = hasVoxels && (columnSize > 1);
    float vTopMarginHalf = float(64 + (256 * vAoRows));
    int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
    float2 sLotSz = max(ambient_drift.zw, 1.0f.xx);
    int orient = int(ambient_clouds.z + 0.5f);
    float2 _8704;
    if ((orient & 1) == 0)
    {
        _8704 = ambient_drift.zw;
    }
    else
    {
        _8704 = ambient_drift.wz;
    }
    float2 camLotSz = max(_8704, 1.0f.xx);
    uint _8719_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _8719_dummy_parameter));
    int2 param_1 = mSize;
    int mBandH = indoorBandH(param_1);
    float3 sunDir = ambient_sunLot.xyz;
    float2 sunProj = float2(32.0f * (sunDir.x - sunDir.y), (16.0f * (sunDir.x + sunDir.y)) - (40.0f * sunDir.z));
    float projLen = length(sunProj);
    float2 _8752;
    if (projLen > 0.001000000047497451305389404296875f)
    {
        _8752 = sunProj / projLen.xx;
    }
    else
    {
        _8752 = float2(1.0f, 0.0f);
    }
    float2 sunDirPx = _8752;
    float2 sunPerp = float2(-sunDirPx.y, sunDirPx.x);
    float maxCasterH = max(10.5f, (float(stories) * 2.9500000476837158203125f) + 4.599999904632568359375f);
    float maxVoxelH = (float(stories) * 2.9500000476837158203125f) + 3.7999999523162841796875f;
    float minCanopyZ = (ambient_contact.w + 2.9500000476837158203125f) - 0.449999988079071044921875f;
    float maxReach = ambient_sunLot.w + 0.20000000298023223876953125f;
    float maxT = min(maxReach, maxCasterH / max(sunDir.z, 0.14000000059604644775390625f));
    if (maxT <= (start + 0.00999999977648258209228515625f))
    {
        return float3(1.0f, 1.0f, 0.0f);
    }
    float marginLo = (-ambient_frame.w) + (1.0f / max(ambient_frame.z, 1.0f));
    float2 marginHi = (camLotSz + ambient_frame.w.xx) - (1.0f / max(ambient_frame.z, 1.0f)).xx;
    float lotEnter = start;
    float lotExit = maxT;
    float param_2 = here.x;
    float param_3 = sunDir.x;
    float param_4 = marginLo;
    float param_5 = marginHi.x;
    float param_6 = lotEnter;
    float param_7 = lotExit;
    clipAxisSlab(param_2, param_3, param_4, param_5, param_6, param_7);
    lotEnter = param_6;
    lotExit = param_7;
    float param_8 = here.y;
    float param_9 = sunDir.y;
    float param_10 = marginLo;
    float param_11 = marginHi.y;
    float param_12 = lotEnter;
    float param_13 = lotExit;
    clipAxisSlab(param_8, param_9, param_10, param_11, param_12, param_13);
    lotEnter = param_12;
    lotExit = param_13;
    bool hitsLotRegion = lotEnter < (lotExit - 0.00999999977648258209228515625f);
    float2 tVox = float2(1000000.0f, -1000000.0f);
    bool _8877 = hitsLotRegion && hasVoxels;
    bool _8885;
    if (_8877)
    {
        _8885 = ambient_voxShadowBounds.x <= ambient_voxShadowBounds.z;
    }
    else
    {
        _8885 = _8877;
    }
    bool _8894;
    if (_8885)
    {
        _8894 = ambient_casterZBounds.x <= ambient_casterZBounds.y;
    }
    else
    {
        _8894 = _8885;
    }
    if (_8894)
    {
        float ve = lotEnter;
        float vx = min(lotExit, (maxVoxelH + 0.25f) / max(sunDir.z, 9.9999997473787516355514526367188e-05f));
        float param_14 = here.x;
        float param_15 = sunDir.x;
        float param_16 = ambient_voxShadowBounds.x;
        float param_17 = ambient_voxShadowBounds.z;
        float param_18 = ve;
        float param_19 = vx;
        clipAxisSlab(param_14, param_15, param_16, param_17, param_18, param_19);
        ve = param_18;
        vx = param_19;
        float param_20 = here.y;
        float param_21 = sunDir.y;
        float param_22 = ambient_voxShadowBounds.y;
        float param_23 = ambient_voxShadowBounds.w;
        float param_24 = ve;
        float param_25 = vx;
        clipAxisSlab(param_20, param_21, param_22, param_23, param_24, param_25);
        ve = param_24;
        vx = param_25;
        float param_26 = here.z;
        float param_27 = sunDir.z;
        float param_28 = ambient_casterZBounds.x;
        float param_29 = ambient_casterZBounds.y;
        float param_30 = ve;
        float param_31 = vx;
        clipAxisSlab(param_26, param_27, param_28, param_29, param_30, param_31);
        ve = param_30;
        vx = param_31;
        if (ve <= vx)
        {
            tVox = float2(ve, vx);
        }
    }
    float2 tRoof = float2(1000000.0f, -1000000.0f);
    bool _8976 = hitsLotRegion && hasOverhead;
    bool _8985;
    if (_8976)
    {
        _8985 = ambient_roofShadowBounds.x <= ambient_roofShadowBounds.z;
    }
    else
    {
        _8985 = _8976;
    }
    bool _8993;
    if (_8985)
    {
        _8993 = ambient_casterZBounds.z <= ambient_casterZBounds.w;
    }
    else
    {
        _8993 = _8985;
    }
    if (_8993)
    {
        float re = lotEnter;
        float rx = lotExit;
        float param_32 = here.x;
        float param_33 = sunDir.x;
        float param_34 = ambient_roofShadowBounds.x;
        float param_35 = ambient_roofShadowBounds.z;
        float param_36 = re;
        float param_37 = rx;
        clipAxisSlab(param_32, param_33, param_34, param_35, param_36, param_37);
        re = param_36;
        rx = param_37;
        float param_38 = here.y;
        float param_39 = sunDir.y;
        float param_40 = ambient_roofShadowBounds.y;
        float param_41 = ambient_roofShadowBounds.w;
        float param_42 = re;
        float param_43 = rx;
        clipAxisSlab(param_38, param_39, param_40, param_41, param_42, param_43);
        re = param_42;
        rx = param_43;
        float param_44 = here.z;
        float param_45 = sunDir.z;
        float param_46 = max(minCanopyZ, ambient_casterZBounds.z);
        float param_47 = ambient_casterZBounds.w;
        float param_48 = re;
        float param_49 = rx;
        clipAxisSlab(param_44, param_45, param_46, param_47, param_48, param_49);
        re = param_48;
        rx = param_49;
        if (re <= rx)
        {
            tRoof = float2(re, rx);
        }
    }
    float2 tScn = float2(1000000.0f, -1000000.0f);
    float2 tCore = float2(1000000.0f, -1000000.0f);
    if (hasScenery)
    {
        float sce = max(start, scenerySelfGuard);
        float scx = min(maxT, 7.19999980926513671875f / max(sunDir.z, 9.9999997473787516355514526367188e-05f));
        float3 param_50 = here;
        float2 scOrig = ambient_sceneryShadowView.xy + (sceneOf(param_50) * ambient_sceneryShadowView.z);
        float2 scDir = sunProj * ambient_sceneryShadowView.z;
        float scPad = 14.0f;
        float param_51 = scOrig.x;
        float param_52 = scDir.x;
        float param_53 = -scPad;
        float param_54 = scSize.x + scPad;
        float param_55 = sce;
        float param_56 = scx;
        clipAxisSlab(param_51, param_52, param_53, param_54, param_55, param_56);
        sce = param_55;
        scx = param_56;
        float param_57 = scOrig.y;
        float param_58 = scDir.y;
        float param_59 = -scPad;
        float param_60 = scSize.y + scPad;
        float param_61 = sce;
        float param_62 = scx;
        clipAxisSlab(param_57, param_58, param_59, param_60, param_61, param_62);
        sce = param_61;
        scx = param_62;
        if (sce <= scx)
        {
            tScn = float2(sce, scx);
        }
        bool _9155 = camLotSz.x > 4.5f;
        bool _9161;
        if (_9155)
        {
            _9161 = camLotSz.y > 4.5f;
        }
        else
        {
            _9161 = _9155;
        }
        if (_9161)
        {
            float ce = start;
            float cx = maxT;
            float param_63 = here.x;
            float param_64 = sunDir.x;
            float param_65 = 2.2000000476837158203125f;
            float param_66 = camLotSz.x - 2.2000000476837158203125f;
            float param_67 = ce;
            float param_68 = cx;
            clipAxisSlab(param_63, param_64, param_65, param_66, param_67, param_68);
            ce = param_67;
            cx = param_68;
            float param_69 = here.y;
            float param_70 = sunDir.y;
            float param_71 = 2.2000000476837158203125f;
            float param_72 = camLotSz.y - 2.2000000476837158203125f;
            float param_73 = ce;
            float param_74 = cx;
            clipAxisSlab(param_69, param_70, param_71, param_72, param_73, param_74);
            ce = param_73;
            cx = param_74;
            if (ce <= cx)
            {
                tCore = float2(ce, cx);
            }
        }
    }
    float _9219;
    if (tVox.x <= tVox.y)
    {
        _9219 = tVox.x;
    }
    else
    {
        _9219 = 1000000.0f;
    }
    float _9231;
    if (tRoof.x <= tRoof.y)
    {
        _9231 = tRoof.x;
    }
    else
    {
        _9231 = 1000000.0f;
    }
    float _9244;
    if (tScn.x <= tScn.y)
    {
        _9244 = tScn.x;
    }
    else
    {
        _9244 = 1000000.0f;
    }
    float tEnter = min(min(_9219, _9231), _9244);
    float _9258;
    if (tVox.x <= tVox.y)
    {
        _9258 = tVox.y;
    }
    else
    {
        _9258 = -1000000.0f;
    }
    float _9270;
    if (tRoof.x <= tRoof.y)
    {
        _9270 = tRoof.y;
    }
    else
    {
        _9270 = -1000000.0f;
    }
    float _9283;
    if (tScn.x <= tScn.y)
    {
        _9283 = tScn.y;
    }
    else
    {
        _9283 = -1000000.0f;
    }
    float tExit = max(max(_9258, _9270), _9283);
    if (tEnter > tExit)
    {
        return float3(1.0f, 1.0f, 0.0f);
    }
    float dtBase = clamp(1.32000005245208740234375f / max(projLen, 20.0f), 0.048000000417232513427734375f, 0.0579999983310699462890625f);
    float sCap = log(0.20000000298023223876953125f / dtBase) / 0.03599999845027923583984375f;
    float relTCap = (0.20000000298023223876953125f - dtBase) / 0.03599999845027923583984375f;
    float param_75 = tEnter - start;
    float param_76 = dtBase;
    float param_77 = sCap;
    float param_78 = relTCap;
    int iStart = max(0, int(floor(rayStepOf(param_75, param_76, param_77, param_78))));
    float param_79 = tExit - start;
    float param_80 = dtBase;
    float param_81 = sCap;
    float param_82 = relTCap;
    int iEnd = min(168, (int(ceil(rayStepOf(param_79, param_80, param_81, param_82))) + 1));
    if (iStart >= iEnd)
    {
        return float3(1.0f, 1.0f, 0.0f);
    }
    float sunChebRate = max(max(abs(sunDir.x), abs(sunDir.y)), 9.9999997473787516355514526367188e-05f);
    float3 sunDir3 = normalize(sunDir);
    bool3 _9371 = (abs(sunDir3.z) < 0.920000016689300537109375f).xxx;
    float3 refAxis = float3(_9371.x ? float3(0.0f, 0.0f, 1.0f).x : float3(1.0f, 0.0f, 0.0f).x, _9371.y ? float3(0.0f, 0.0f, 1.0f).y : float3(1.0f, 0.0f, 0.0f).y, _9371.z ? float3(0.0f, 0.0f, 1.0f).z : float3(1.0f, 0.0f, 0.0f).z);
    float3 baseU = normalize(cross(sunDir3, refAxis));
    float3 baseV = cross(sunDir3, baseU);
    float phi = ignAngle * 6.283185482025146484375f;
    float cPhi = cos(phi);
    float sPhi = sin(phi);
    float3 rotU = (baseU * cPhi) + (baseV * sPhi);
    float3 rotV = ((-baseU) * sPhi) + (baseV * cPhi);
    float4 laneLit = 1.0f.xxxx;
    float roofLit = 1.0f;
    float blockerTSum = 0.0f;
    float blockerW = 0.0f;
    int2 prevWinCell = int2(-99999, -99999);
    int2 emptySceneryBlock = int2(-1, -1);
    int2 cachedColumn = int2(-1, -1);
    int4 cachedBounds = int4(0, 0, 0, 0);
    int4 cachedCell = int4(0, 0, 0, 0);
    int _10113;
    float _10134;
    for (int i = iStart; i < iEnd; i++)
    {
        float param_83 = float(i);
        float param_84 = dtBase;
        float param_85 = sCap;
        float param_86 = relTCap;
        float t = start + rayRelT(param_83, param_84, param_85, param_86);
        if (t >= tExit)
        {
            break;
        }
        float param_87 = float(i + 1);
        float param_88 = dtBase;
        float param_89 = sCap;
        float param_90 = relTCap;
        float tNext = min(start + rayRelT(param_87, param_88, param_89, param_90), tExit);
        float stepLen = tNext - t;
        if (stepLen <= 9.9999997473787516355514526367188e-05f)
        {
            break;
        }
        float param_91 = float(i) + ignPhase;
        float param_92 = dtBase;
        float param_93 = sCap;
        float param_94 = relTCap;
        float tMid = min(start + rayRelT(param_91, param_92, param_93, param_94), tExit);
        bool _9497 = tRoof.x <= tRoof.y;
        bool _9504;
        if (_9497)
        {
            _9504 = tNext >= tRoof.x;
        }
        else
        {
            _9504 = _9497;
        }
        bool _9511;
        if (_9504)
        {
            _9511 = t <= tRoof.y;
        }
        else
        {
            _9511 = _9504;
        }
        bool inRoof = _9511;
        bool _9517 = tVox.x <= tVox.y;
        bool _9524;
        if (_9517)
        {
            _9524 = tNext >= tVox.x;
        }
        else
        {
            _9524 = _9517;
        }
        bool _9531;
        if (_9524)
        {
            _9531 = t <= tVox.y;
        }
        else
        {
            _9531 = _9524;
        }
        bool inVox = _9531;
        bool _9537 = tCore.x <= tCore.y;
        bool _9544;
        if (_9537)
        {
            _9544 = t >= tCore.x;
        }
        else
        {
            _9544 = _9537;
        }
        bool _9551;
        if (_9544)
        {
            _9551 = tNext <= tCore.y;
        }
        else
        {
            _9551 = _9544;
        }
        bool insideCore = _9551;
        bool _9557 = tScn.x <= tScn.y;
        bool _9564;
        if (_9557)
        {
            _9564 = tNext >= tScn.x;
        }
        else
        {
            _9564 = _9557;
        }
        bool _9571;
        if (_9564)
        {
            _9571 = t <= tScn.y;
        }
        else
        {
            _9571 = _9564;
        }
        bool inScn = _9571 && (!insideCore);
        if (((!inRoof) && (!inVox)) && (!inScn))
        {
            float nextEnter = 1000000.0f;
            bool _9590 = tVox.x <= tVox.y;
            bool _9597;
            if (_9590)
            {
                _9597 = tVox.x > tNext;
            }
            else
            {
                _9597 = _9590;
            }
            if (_9597)
            {
                nextEnter = min(nextEnter, tVox.x);
            }
            bool _9608 = tRoof.x <= tRoof.y;
            bool _9615;
            if (_9608)
            {
                _9615 = tRoof.x > tNext;
            }
            else
            {
                _9615 = _9608;
            }
            if (_9615)
            {
                nextEnter = min(nextEnter, tRoof.x);
            }
            if (tScn.x <= tScn.y)
            {
                if (tScn.x > tNext)
                {
                    nextEnter = min(nextEnter, tScn.x);
                }
                else
                {
                    bool _9648;
                    if (insideCore)
                    {
                        _9648 = tCore.y <= tScn.y;
                    }
                    else
                    {
                        _9648 = insideCore;
                    }
                    bool _9655;
                    if (_9648)
                    {
                        _9655 = tCore.y > tNext;
                    }
                    else
                    {
                        _9655 = _9648;
                    }
                    if (_9655)
                    {
                        nextEnter = min(nextEnter, tCore.y);
                    }
                }
            }
            if (nextEnter >= 100000.0f)
            {
                break;
            }
            float param_95 = nextEnter - start;
            float param_96 = dtBase;
            float param_97 = sCap;
            float param_98 = relTCap;
            int jumpIdx = int(floor(rayStepOf(param_95, param_96, param_97, param_98))) - 1;
            if (jumpIdx > i)
            {
                i = jumpIdx;
            }
            continue;
        }
        float3 qPrev = here + (sunDir * t);
        float3 q = here + (sunDir * tNext);
        bool _9713;
        if (inRoof)
        {
            _9713 = max(qPrev.z, q.z) >= minCanopyZ;
        }
        else
        {
            _9713 = inRoof;
        }
        bool activeRoof = _9713;
        bool _9720 = ((!activeRoof) && (!inScn)) && hasColBounds;
        bool _9726;
        if (_9720)
        {
            _9726 = qPrev.x >= 0.0f;
        }
        else
        {
            _9726 = _9720;
        }
        bool _9732;
        if (_9726)
        {
            _9732 = qPrev.y >= 0.0f;
        }
        else
        {
            _9732 = _9726;
        }
        bool _9740;
        if (_9732)
        {
            _9740 = qPrev.x < sLotSz.x;
        }
        else
        {
            _9740 = _9732;
        }
        bool _9748;
        if (_9740)
        {
            _9748 = qPrev.y < sLotSz.y;
        }
        else
        {
            _9748 = _9740;
        }
        if (_9748)
        {
            float2 param_99 = qPrev.xy;
            int param_100 = columnSize;
            int2 param_101 = voxelCell(param_99, param_100);
            int2 param_102 = cachedColumn;
            int4 param_103 = cachedBounds;
            int4 _9763 = voxelColumn(param_101, param_102, param_103);
            cachedColumn = param_102;
            cachedBounds = param_103;
            int4 column = _9763;
            if (column.x == 0)
            {
                int dCheb = column.y;
                if (dCheb >= 2)
                {
                    float tTarget = min(t + ((float(dCheb - 1) * 0.125f) / sunChebRate), tExit);
                    bool _9793 = tRoof.x <= tRoof.y;
                    bool _9800;
                    if (_9793)
                    {
                        _9800 = tRoof.y > t;
                    }
                    else
                    {
                        _9800 = _9793;
                    }
                    if (_9800)
                    {
                        float tRoofActive = max(tRoof.x, (minCanopyZ - here.z) / max(sunDir.z, 9.9999997473787516355514526367188e-05f));
                        if (tRoofActive > t)
                        {
                            tTarget = min(tTarget, tRoofActive);
                        }
                    }
                    if (tScn.x <= tScn.y)
                    {
                        if (tScn.x > t)
                        {
                            tTarget = min(tTarget, tScn.x);
                        }
                        bool _9847;
                        if (insideCore)
                        {
                            _9847 = tCore.y > t;
                        }
                        else
                        {
                            _9847 = insideCore;
                        }
                        if (_9847)
                        {
                            tTarget = min(tTarget, tCore.y);
                        }
                    }
                    float param_104 = tTarget - start;
                    float param_105 = dtBase;
                    float param_106 = sCap;
                    float param_107 = relTCap;
                    int jumpIdx_1 = int(floor(rayStepOf(param_104, param_105, param_106, param_107))) - 1;
                    if (jumpIdx_1 > i)
                    {
                        i = jumpIdx_1;
                        continue;
                    }
                }
                continue;
            }
        }
        float3 qMid = here + (sunDir * tMid);
        float relZPrev = qPrev.z - here.z;
        if ((qMid.z - here.z) > maxCasterH)
        {
            break;
        }
        float startFade = smoothstep(0.0f, dtBase * 1.14999997615814208984375f, tMid - start);
        float reachFade = 1.0f - smoothstep(maxReach * 0.86000001430511474609375f, maxReach, tMid);
        float distFade = reachFade * startFade;
        float prevVis = min(roofLit, dot(laneLit, 0.25f.xxxx));
        bool _9933;
        if (inRoof)
        {
            _9933 = max(qPrev.z, q.z) >= minCanopyZ;
        }
        else
        {
            _9933 = inRoof;
        }
        if (_9933)
        {
            float roofPen = (0.08200000226497650146484375f * tMid) + 0.054999999701976776123046875f;
            float2 param_108 = qMid.xy;
            float param_109 = canopyClearZ;
            float param_110 = qPrev.z;
            float param_111 = q.z;
            float param_112 = roofPen;
            float cOcc = canopyOcclusionAt(param_108, param_109, param_110, param_111, param_112) * distFade;
            roofLit = min(roofLit, 1.0f - cOcc);
        }
        bool _9964 = roofLit > 0.004999999888241291046142578125f;
        bool _9970;
        if (_9964)
        {
            _9970 = inVox || inScn;
        }
        else
        {
            _9970 = _9964;
        }
        if (_9970 && (relZPrev <= maxVoxelH))
        {
            float3 dQ = sunDir * stepLen;
            float rTiles = clamp(0.017999999225139617919921875f + (0.026000000536441802978515625f * tMid), 0.017999999225139617919921875f, 0.25f);
            if (inVox)
            {
                bool _9993 = !hasColBounds;
                bool _10023;
                if (!_9993)
                {
                    float2 param_113 = qMid.xy;
                    float param_114 = min(qPrev.z, q.z);
                    float param_115 = max(qPrev.z, q.z);
                    int param_116 = columnSize;
                    float2 param_117 = sLotSz;
                    int2 param_118 = cachedColumn;
                    int4 param_119 = cachedBounds;
                    bool _10020 = voxelColumnOverlap(param_113, param_114, param_115, param_116, param_117, param_118, param_119);
                    cachedColumn = param_118;
                    cachedBounds = param_119;
                    _10023 = _10020;
                }
                else
                {
                    _10023 = _9993;
                }
                bool checkHull = _10023;
                if (checkHull)
                {
                    bool skipWindow = false;
                    int2 qCell = int2(floor(qMid.xy + ambient_frame.w.xx));
                    if (any(bool2(qCell.x != prevWinCell.x, qCell.y != prevWinCell.y)))
                    {
                        prevWinCell = qCell;
                        int2 param_120 = qCell;
                        int param_121 = 0;
                        int param_122 = mSize.x;
                        int param_123 = mBandH;
                        cachedCell = indoorData(param_120, param_121, param_122, param_123);
                    }
                    int qBaseCode0 = cachedCell.y;
                    bool _10057 = qBaseCode0 != 0;
                    bool _10064;
                    if (_10057)
                    {
                        _10064 = (cachedCell.w & 4) != 0;
                    }
                    else
                    {
                        _10064 = _10057;
                    }
                    if (_10064)
                    {
                        float qBase0 = ambient_contact.w + (float(qBaseCode0 - 1) / 8.0f);
                        int qRow = clamp(int(floor(((qMid.z - qBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
                        float2 qFrac = frac(qMid.xy + ambient_frame.w.xx);
                        int2 param_124 = qCell;
                        float2 param_125 = qFrac;
                        int param_126 = qRow;
                        int2 param_127 = mSize;
                        int param_128 = mBandH;
                        int param_129 = stories;
                        if (nearWindow(param_124, param_125, param_126, param_127, param_128, param_129))
                        {
                            if (qRow == 0)
                            {
                                _10113 = qBaseCode0;
                            }
                            else
                            {
                                int2 param_130 = qCell;
                                int param_131 = 1;
                                int param_132 = qRow;
                                int2 param_133 = mSize;
                                int param_134 = mBandH;
                                int param_135 = stories;
                                _10113 = maskCatFast(param_130, param_131, param_132, param_133, param_134, param_135);
                            }
                            int rCode = _10113;
                            if (rCode != 0)
                            {
                                _10134 = (ambient_contact.w + (float(qRow) * 2.9500000476837158203125f)) + (float(rCode - 1) / 8.0f);
                            }
                            else
                            {
                                _10134 = qBase0 + (float(qRow) * 2.9500000476837158203125f);
                            }
                            float qFloorH = _10134;
                            float qRelH = qMid.z - qFloorH;
                            skipWindow = (qRelH > 0.670000016689300537109375f) && (qRelH < 2.4300000667572021484375f);
                        }
                    }
                    if (!skipWindow)
                    {
                        float pad = 0.2199999988079071044921875f + (1.0499999523162841796875f * rTiles);
                        float kTop = 0.100000001490116119384765625f + (0.550000011920928955078125f * rTiles);
                        float3 param_136 = qMid;
                        float3 param_137 = dQ;
                        float3 param_138 = rotU;
                        float3 param_139 = rotV;
                        float param_140 = rTiles;
                        float param_141 = pad;
                        float param_142 = kTop;
                        float param_143 = distFade;
                        int2 param_144 = vSize;
                        int param_145 = vHalfH;
                        float param_146 = vTopMarginHalf;
                        int2 param_147 = vSliceMax;
                        float2 param_148 = sLotSz;
                        float2 param_149 = invVSize;
                        float4 param_150 = laneLit;
                        stepHullCone4(param_136, param_137, param_138, param_139, param_140, param_141, param_142, param_143, param_144, param_145, param_146, param_147, param_148, param_149, param_150);
                        laneLit = param_150;
                    }
                }
            }
            if ((inScn && (tMid >= scenerySelfGuard)) && (relZPrev <= 7.0f))
            {
                float scnGate = smoothstep(scenerySelfGuard, scenerySelfGuard + 0.180000007152557373046875f, tMid) * distFade;
                float canopyLift = smoothstep(0.85000002384185791015625f, 2.349999904632568359375f, qMid.z - here.z);
                float shellDepth = lerp(0.579999983310699462890625f, 1.4500000476837158203125f, canopyLift);
                float frontSoft = 0.2199999988079071044921875f + (0.04500000178813934326171875f * tMid);
                float3 param_151 = qMid;
                float3 param_152 = dQ;
                float3 param_153 = rotU;
                float3 param_154 = rotV;
                float param_155 = rTiles;
                float param_156 = shellDepth;
                float param_157 = frontSoft;
                float param_158 = scnGate;
                float2 param_159 = scSize;
                int2 param_160 = emptySceneryBlock;
                float4 param_161 = laneLit;
                stepSceneryCone4(param_151, param_152, param_153, param_154, param_155, param_156, param_157, param_158, param_159, param_160, param_161);
                emptySceneryBlock = param_160;
                laneLit = param_161;
            }
        }
        float curVis = min(roofLit, dot(laneLit, 0.25f.xxxx));
        float dOcc = max(0.0f, prevVis - curVis);
        if (dOcc > 9.9999997473787516355514526367188e-05f)
        {
            blockerTSum += (dOcc * tMid);
            blockerW += dOcc;
        }
        if (roofLit <= 0.004999999888241291046142578125f)
        {
            break;
        }
        float maxLane = max(max(laneLit.x, laneLit.y), max(laneLit.z, laneLit.w));
        if (maxLane <= 0.004999999888241291046142578125f)
        {
            roofLit = 0.0f;
            break;
        }
    }
    float hullVis = dot(laneLit, 0.25f.xxxx);
    float combined = min(roofLit, hullVis);
    float _10328;
    if (blockerW > 9.9999997473787516355514526367188e-05f)
    {
        _10328 = blockerTSum / blockerW;
    }
    else
    {
        _10328 = 0.0f;
    }
    float avgBlockerT = _10328;
    return float3(combined, combined, avgBlockerT);
}

float4 bytesToTarget(float4 v)
{
    float3 c = floor((clamp(v.xyz, 0.0f.xxx, 1.0f.xxx) * 255.0f) + 0.5f.xxx) / 255.0f.xxx;
    return float4(lerp(c / 12.9200000762939453125f.xxx, pow((c + 0.054999999701976776123046875f.xxx) / 1.05499994754791259765625f.xxx, 2.400000095367431640625f.xxx), step(0.040449999272823333740234375f.xxx, c)), v.w);
}

float4 packSunSurface(float3 origin, float2 pixel, float start, float guard)
{
    float2 scene = ((pixel - ambient_view.xy) / ambient_view.z.xx) - ambient_frame.xy;
    float across = scene.x / 32.0f;
    float down = (scene.y + (40.0f * origin.z)) / 16.0f;
    float2 offset = origin.xy - (float2(down + across, down - across) * 0.5f);
    return float4(origin.z, offset, (floor((guard * 101.6128997802734375f) + 0.5f) * 32.0f) + floor((start * 47.6923065185546875f) + 0.5f));
}

void frag_main()
{
    int2 param = int2(gl_FragCoord.xy);
    if (surfaceKept(param))
    {
        discard;
    }
    surface = float4(0.0f, 0.0f, 0.0f, -1.0f);
    float _10667;
    if (ambient_extent.w > 0.5f)
    {
        _10667 = ambient_extent.w;
    }
    else
    {
        _10667 = 1.0f;
    }
    float ambScale = _10667;
    float2 param_1 = floor(gl_FragCoord.xy);
    float param_2 = ambScale;
    float2 rawPx = termPixel(param_1, param_2);
    bool _10688 = rawPx.x >= (ambient_extent.x + ambScale);
    bool _10699;
    if (!_10688)
    {
        _10699 = rawPx.y >= (ambient_extent.y + ambScale);
    }
    else
    {
        _10699 = _10688;
    }
    bool _10706;
    if (!_10699)
    {
        _10706 = ambient_sunLot.w <= 0.0f;
    }
    else
    {
        _10706 = _10699;
    }
    bool _10713;
    if (!_10706)
    {
        _10713 = ambient_params.z <= 0.001000000047497451305389404296875f;
    }
    else
    {
        _10713 = _10706;
    }
    if (_10713)
    {
        color = float4(1.0f, 0.0f, 1.0f, 0.0f);
        return;
    }
    int2 limitPx = max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0));
    int2 fullPx = clamp(int2(floor(rawPx)), int2(0, 0), limitPx);
    float2 pixel = float2(fullPx) + 0.5f.xx;
    float2 param_3 = pixel;
    float4 centre = positionAt(param_3);
    if (centre.w > 0.75f)
    {
        color = float4(1.0f, 0.0f, 1.0f, 0.0f);
        return;
    }
    float scale = ambient_view.z;
    uint _10754_dummy_parameter;
    float4 _10757;
    if (int2(spvTextureSize(liftMap, uint(0), _10754_dummy_parameter)).x > 1)
    {
        _10757 = liftMap.Load(int3(fullPx, 0));
    }
    else
    {
        _10757 = 0.0f.xxxx;
    }
    float4 lift = _10757;
    bool onSnow = lift.z > 0.5f;
    float4 param_4 = lift;
    float3 snowOffset = snowSurfaceOffset(param_4);
    float4 built = builtSurfaceMap.Load(int3(fullPx, 0));
    int kind = int((built.w * 4.0f) + 0.5f);
    int2 param_5 = fullPx;
    int2 param_6 = limitPx;
    int param_7 = kind;
    bool param_8 = onSnow;
    float4 param_9 = centre;
    float _10797 = receiverDepth(param_5, param_6, param_7, param_8, param_9);
    centre = param_9;
    float closedCentreDepth = _10797;
    int builtKind = ((centre.w < 0.25f) && (!onSnow)) ? kind : 0;
    float3 p = centre.xyz;
    uint _10814_dummy_parameter;
    int2 vSize = int2(spvTextureSize(voxelMap, uint(0), _10814_dummy_parameter));
    bool hasVoxels = vSize.x > 1;
    int storiesCount = indoorStories();
    float2 horizN = 0.0f.xx;
    float3 nLot = float3(0.0f, 0.0f, 1.0f);
    float onFlatFloor = 1.0f;
    float isVertical = 0.0f;
    float roofCalm = 0.0f;
    float onDynamicSim = 0.0f;
    float surfFaceLit = 1.0f;
    float selfShadow = 1.0f;
    bool _10831 = centre.w > 0.25f;
    bool _10837;
    if (_10831)
    {
        _10837 = lift.w <= 0.001000000047497451305389404296875f;
    }
    else
    {
        _10837 = _10831;
    }
    float3 hereSurf;
    if (_10837)
    {
        float gKey = ((0.62000000476837158203125f - groundMap.Load(int3(fullPx, 0)).x) / 0.0030000000260770320892333984375f) + ambient_view.w;
        float2 param_10 = p.xy;
        float param_11 = gKey;
        bool param_12 = true;
        float2 param_13 = ambient_frame.xy;
        hereSurf = lotPoint(param_10, param_11, param_12, param_13);
        if (onSnow)
        {
            hereSurf += snowOffset;
        }
    }
    else
    {
        bool hasVertGrad = true;
        float3 nSurf;
        float3 normal;
        if (builtKind == 1)
        {
            nSurf = float3(0.0f, -0.866025388240814208984375f, 0.5f);
            float3 param_14 = nSurf;
            normal = wrappedNormal(param_14);
        }
        else
        {
            bool isSprite = centre.w < 0.25f;
            float _10889;
            if (isSprite)
            {
                _10889 = clamp(2.599999904632568359375f * scale, max(2.599999904632568359375f, ambScale * 1.35000002384185791015625f), max(5.5f, 2.599999904632568359375f * scale));
            }
            else
            {
                _10889 = clamp(1.75f * scale, max(1.75f, ambScale), max(4.0f, 1.75f * scale));
            }
            float _step = _10889;
            float maxCont = max(3.5f, (1.35000002384185791015625f * _step) / max(scale, 0.25f));
            float2 param_15 = pixel - float2(_step, 0.0f);
            float4 leftP = positionAt(param_15);
            float2 param_16 = pixel + float2(_step, 0.0f);
            float4 rightP = positionAt(param_16);
            float2 param_17 = pixel - float2(0.0f, _step);
            float4 upP = positionAt(param_17);
            float2 param_18 = pixel + float2(0.0f, _step);
            float4 downP = positionAt(param_18);
            float3 left = leftP.xyz;
            float3 right = rightP.xyz;
            float3 up = upP.xyz;
            float3 down = downP.xyz;
            bool _10964 = leftP.w < 0.75f;
            bool _10972;
            if (_10964)
            {
                _10972 = (leftP.w < 0.25f) == isSprite;
            }
            else
            {
                _10972 = _10964;
            }
            bool _10983;
            if (_10972)
            {
                _10983 = abs(p.z - left.z) < maxCont;
            }
            else
            {
                _10983 = _10972;
            }
            bool lOk = _10983;
            bool _10987 = rightP.w < 0.75f;
            bool _10995;
            if (_10987)
            {
                _10995 = (rightP.w < 0.25f) == isSprite;
            }
            else
            {
                _10995 = _10987;
            }
            bool _11006;
            if (_10995)
            {
                _11006 = abs(right.z - p.z) < maxCont;
            }
            else
            {
                _11006 = _10995;
            }
            bool rOk = _11006;
            bool _11010 = upP.w < 0.75f;
            bool _11018;
            if (_11010)
            {
                _11018 = (upP.w < 0.25f) == isSprite;
            }
            else
            {
                _11018 = _11010;
            }
            bool _11029;
            if (_11018)
            {
                _11029 = abs(p.z - up.z) < maxCont;
            }
            else
            {
                _11029 = _11018;
            }
            bool uOk = _11029;
            bool _11033 = downP.w < 0.75f;
            bool _11041;
            if (_11033)
            {
                _11041 = (downP.w < 0.25f) == isSprite;
            }
            else
            {
                _11041 = _11033;
            }
            bool _11052;
            if (_11041)
            {
                _11052 = abs(down.z - p.z) < maxCont;
            }
            else
            {
                _11052 = _11041;
            }
            bool dOk = _11052;
            float creaseTol = max(2.2000000476837158203125f, (0.550000011920928955078125f * _step) / max(scale, 0.25f));
            float dLx = p.z - left.z;
            float dRx = right.z - p.z;
            float dUy = p.z - up.z;
            float dDy = down.z - p.z;
            bool _11087 = lOk && rOk;
            bool _11096;
            if (_11087)
            {
                _11096 = abs(dRx - dLx) < creaseTol;
            }
            else
            {
                _11096 = _11087;
            }
            bool _11104;
            if (_11096)
            {
                _11104 = (dRx * dLx) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _11104 = _11096;
            }
            bool xSmooth = _11104;
            bool _11108 = uOk && dOk;
            bool _11117;
            if (_11108)
            {
                _11117 = abs(dDy - dUy) < creaseTol;
            }
            else
            {
                _11117 = _11108;
            }
            bool _11124;
            if (_11117)
            {
                _11124 = (dDy * dUy) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _11124 = _11117;
            }
            bool ySmooth = _11124;
            float3 _11127;
            if (xSmooth)
            {
                _11127 = (right - left) * 0.5f;
            }
            else
            {
                float3 _11136;
                if (lOk)
                {
                    _11136 = p - left;
                }
                else
                {
                    float3 _11144;
                    if (rOk)
                    {
                        _11144 = right - p;
                    }
                    else
                    {
                        _11144 = float3(_step / max(scale, 0.25f), 0.0f, 0.0f);
                    }
                    _11136 = _11144;
                }
                _11127 = _11136;
            }
            float3 dx = _11127;
            float3 _11161;
            if (ySmooth)
            {
                _11161 = (down - up) * 0.5f;
            }
            else
            {
                float3 _11170;
                if (uOk)
                {
                    _11170 = p - up;
                }
                else
                {
                    float3 _11178;
                    if (dOk)
                    {
                        _11178 = down - p;
                    }
                    else
                    {
                        _11178 = float3(0.0f, _step / max(scale, 0.25f), 0.0f);
                    }
                    _11170 = _11178;
                }
                _11161 = _11170;
            }
            float3 dy = _11161;
            float fineStep = max(1.0f, ambScale);
            bool _11200 = (!lOk) && (!rOk);
            bool _11207;
            if (_11200)
            {
                _11207 = _step > (fineStep + 0.5f);
            }
            else
            {
                _11207 = _11200;
            }
            if (_11207)
            {
                float fineMaxCont = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_19 = pixel - float2(fineStep, 0.0f);
                float4 lfP = positionAt(param_19);
                float2 param_20 = pixel + float2(fineStep, 0.0f);
                float4 rfP = positionAt(param_20);
                bool _11235 = lfP.w < 0.75f;
                bool _11243;
                if (_11235)
                {
                    _11243 = (lfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _11243 = _11235;
                }
                bool _11254;
                if (_11243)
                {
                    _11254 = abs(p.z - lfP.z) < fineMaxCont;
                }
                else
                {
                    _11254 = _11243;
                }
                bool lfOk = _11254;
                bool _11258 = rfP.w < 0.75f;
                bool _11266;
                if (_11258)
                {
                    _11266 = (rfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _11266 = _11258;
                }
                bool _11277;
                if (_11266)
                {
                    _11277 = abs(rfP.z - p.z) < fineMaxCont;
                }
                else
                {
                    _11277 = _11266;
                }
                bool rfOk = _11277;
                if (lfOk || rfOk)
                {
                    float3 _11286;
                    if (lfOk && rfOk)
                    {
                        _11286 = (rfP.xyz - lfP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _11297;
                        if (lfOk)
                        {
                            _11297 = p - lfP.xyz;
                        }
                        else
                        {
                            _11297 = rfP.xyz - p;
                        }
                        _11286 = _11297;
                    }
                    dx = _11286;
                }
            }
            hasVertGrad = uOk || dOk;
            bool _11318 = (!uOk) && (!dOk);
            bool _11325;
            if (_11318)
            {
                _11325 = _step > (fineStep + 0.5f);
            }
            else
            {
                _11325 = _11318;
            }
            if (_11325)
            {
                float fineMaxCont_1 = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_21 = pixel - float2(0.0f, fineStep);
                float4 ufP = positionAt(param_21);
                float2 param_22 = pixel + float2(0.0f, fineStep);
                float4 dfP = positionAt(param_22);
                bool _11352 = ufP.w < 0.75f;
                bool _11366;
                if (_11352)
                {
                    bool _11357 = ufP.w < 0.75f;
                    bool _11363;
                    if (_11357)
                    {
                        _11363 = ufP.w < 0.25f;
                    }
                    else
                    {
                        _11363 = _11357;
                    }
                    _11366 = _11363 == isSprite;
                }
                else
                {
                    _11366 = _11352;
                }
                bool _11377;
                if (_11366)
                {
                    _11377 = abs(p.z - ufP.z) < fineMaxCont_1;
                }
                else
                {
                    _11377 = _11366;
                }
                bool ufOk = _11377;
                bool _11381 = dfP.w < 0.75f;
                bool _11395;
                if (_11381)
                {
                    bool _11386 = dfP.w < 0.75f;
                    bool _11392;
                    if (_11386)
                    {
                        _11392 = dfP.w < 0.25f;
                    }
                    else
                    {
                        _11392 = _11386;
                    }
                    _11395 = _11392 == isSprite;
                }
                else
                {
                    _11395 = _11381;
                }
                bool _11406;
                if (_11395)
                {
                    _11406 = abs(dfP.z - p.z) < fineMaxCont_1;
                }
                else
                {
                    _11406 = _11395;
                }
                bool dfOk = _11406;
                hasVertGrad = ufOk || dfOk;
                if (hasVertGrad)
                {
                    float3 _11416;
                    if (ufOk && dfOk)
                    {
                        _11416 = (dfP.xyz - ufP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _11427;
                        if (ufOk)
                        {
                            _11427 = p - ufP.xyz;
                        }
                        else
                        {
                            _11427 = dfP.xyz - p;
                        }
                        _11416 = _11427;
                    }
                    dy = _11416;
                }
            }
            if (isSprite)
            {
                float step2 = _step * 2.0f;
                float maxCont2 = max(6.0f, (1.5499999523162841796875f * step2) / max(scale, 0.25f));
                float2 param_23 = pixel - float2(step2, 0.0f);
                float4 l2P = positionAt(param_23);
                float2 param_24 = pixel + float2(step2, 0.0f);
                float4 r2P = positionAt(param_24);
                float2 param_25 = pixel - float2(0.0f, step2);
                float4 u2P = positionAt(param_25);
                float2 param_26 = pixel + float2(0.0f, step2);
                float4 d2P = positionAt(param_26);
                float3 l2 = l2P.xyz;
                float3 r2 = r2P.xyz;
                float3 u2 = u2P.xyz;
                float3 d2 = d2P.xyz;
                bool _11502;
                if (lOk)
                {
                    _11502 = l2P.w < 0.25f;
                }
                else
                {
                    _11502 = lOk;
                }
                bool _11513;
                if (_11502)
                {
                    _11513 = abs(left.z - l2.z) < maxCont;
                }
                else
                {
                    _11513 = _11502;
                }
                bool _11524;
                if (_11513)
                {
                    _11524 = abs(p.z - l2.z) < maxCont2;
                }
                else
                {
                    _11524 = _11513;
                }
                bool _11541;
                if (_11524)
                {
                    _11541 = abs((p.z - left.z) - (left.z - l2.z)) < creaseTol;
                }
                else
                {
                    _11541 = _11524;
                }
                bool l2Ok = _11541;
                bool _11549;
                if (rOk)
                {
                    _11549 = r2P.w < 0.25f;
                }
                else
                {
                    _11549 = rOk;
                }
                bool _11560;
                if (_11549)
                {
                    _11560 = abs(r2.z - right.z) < maxCont;
                }
                else
                {
                    _11560 = _11549;
                }
                bool _11571;
                if (_11560)
                {
                    _11571 = abs(r2.z - p.z) < maxCont2;
                }
                else
                {
                    _11571 = _11560;
                }
                bool _11588;
                if (_11571)
                {
                    _11588 = abs((r2.z - right.z) - (right.z - p.z)) < creaseTol;
                }
                else
                {
                    _11588 = _11571;
                }
                bool r2Ok = _11588;
                bool _11596;
                if (uOk)
                {
                    _11596 = u2P.w < 0.25f;
                }
                else
                {
                    _11596 = uOk;
                }
                bool _11607;
                if (_11596)
                {
                    _11607 = abs(up.z - u2.z) < maxCont;
                }
                else
                {
                    _11607 = _11596;
                }
                bool _11618;
                if (_11607)
                {
                    _11618 = abs(p.z - u2.z) < maxCont2;
                }
                else
                {
                    _11618 = _11607;
                }
                bool _11635;
                if (_11618)
                {
                    _11635 = abs((p.z - up.z) - (up.z - u2.z)) < creaseTol;
                }
                else
                {
                    _11635 = _11618;
                }
                bool u2Ok = _11635;
                bool _11643;
                if (dOk)
                {
                    _11643 = d2P.w < 0.25f;
                }
                else
                {
                    _11643 = dOk;
                }
                bool _11654;
                if (_11643)
                {
                    _11654 = abs(d2.z - down.z) < maxCont;
                }
                else
                {
                    _11654 = _11643;
                }
                bool _11665;
                if (_11654)
                {
                    _11665 = abs(d2.z - p.z) < maxCont2;
                }
                else
                {
                    _11665 = _11654;
                }
                bool _11682;
                if (_11665)
                {
                    _11682 = abs((d2.z - down.z) - (down.z - p.z)) < creaseTol;
                }
                else
                {
                    _11682 = _11665;
                }
                bool d2Ok = _11682;
                if ((xSmooth && l2Ok) && r2Ok)
                {
                    dx = (r2 - l2) * 0.25f;
                }
                else
                {
                    if (((!xSmooth) && lOk) && rOk)
                    {
                        float _11705;
                        if (l2Ok)
                        {
                            _11705 = abs((p.z - left.z) - (left.z - l2.z));
                        }
                        else
                        {
                            _11705 = 10000.0f;
                        }
                        float errL = _11705;
                        float _11725;
                        if (r2Ok)
                        {
                            _11725 = abs((r2.z - right.z) - (right.z - p.z));
                        }
                        else
                        {
                            _11725 = 10000.0f;
                        }
                        float errR = _11725;
                        float3 _11745;
                        if (errR < errL)
                        {
                            float3 _11749;
                            if (r2Ok)
                            {
                                _11749 = (r2 - p) * 0.5f;
                            }
                            else
                            {
                                _11749 = right - p;
                            }
                            _11745 = _11749;
                        }
                        else
                        {
                            float3 _11763;
                            if (l2Ok)
                            {
                                _11763 = (p - l2) * 0.5f;
                            }
                            else
                            {
                                _11763 = p - left;
                            }
                            _11745 = _11763;
                        }
                        dx = _11745;
                    }
                }
                if ((ySmooth && u2Ok) && d2Ok)
                {
                    dy = (d2 - u2) * 0.25f;
                }
                else
                {
                    if (((!ySmooth) && uOk) && dOk)
                    {
                        float _11798;
                        if (u2Ok)
                        {
                            _11798 = abs((p.z - up.z) - (up.z - u2.z));
                        }
                        else
                        {
                            _11798 = 10000.0f;
                        }
                        float errU = _11798;
                        float _11817;
                        if (d2Ok)
                        {
                            _11817 = abs((d2.z - down.z) - (down.z - p.z));
                        }
                        else
                        {
                            _11817 = 10000.0f;
                        }
                        float errD = _11817;
                        float3 _11837;
                        if (errD < errU)
                        {
                            float3 _11841;
                            if (d2Ok)
                            {
                                _11841 = (d2 - p) * 0.5f;
                            }
                            else
                            {
                                _11841 = down - p;
                            }
                            _11837 = _11841;
                        }
                        else
                        {
                            float3 _11855;
                            if (u2Ok)
                            {
                                _11855 = (p - u2) * 0.5f;
                            }
                            else
                            {
                                _11855 = p - up;
                            }
                            _11837 = _11855;
                        }
                        dy = _11837;
                    }
                }
            }
            float3 rawCross = cross(dy, dx);
            float rawLen = length(rawCross);
            float3 _11878;
            if (rawLen > 9.9999997473787516355514526367188e-06f)
            {
                _11878 = rawCross / rawLen.xxx;
            }
            else
            {
                _11878 = float3(0.0f, 0.0f, 1.0f);
            }
            float3 n = _11878;
            if (n.z < 0.0f)
            {
                n = -n;
            }
            nSurf = n;
            float3 _11898;
            if (centre.w > 0.25f)
            {
                _11898 = n;
            }
            else
            {
                float3 param_27 = n;
                _11898 = wrappedNormal(param_27);
            }
            normal = _11898;
        }
        float _11911;
        if (centre.w < 0.25f)
        {
            _11911 = (0.62000000476837158203125f - closedCentreDepth) / 0.0030000000260770320892333984375f;
        }
        else
        {
            _11911 = ((0.62000000476837158203125f - groundMap.Load(int3(fullPx, 0)).x) / 0.0030000000260770320892333984375f) + ambient_view.w;
        }
        float key = _11911;
        float2 param_28 = p.xy;
        float param_29 = key;
        bool param_30 = centre.w > 0.25f;
        float2 param_31 = ambient_frame.xy;
        float3 here = lotPoint(param_28, param_29, param_30, param_31);
        if (centre.w < 0.25f)
        {
            float3 param_32 = here;
            float4 param_33 = built;
            here = roomPoint(param_32, param_33);
        }
        float riseHere;
        if (centre.w > 0.25f)
        {
            riseHere = 0.0f;
        }
        else
        {
            uint _11963_dummy_parameter;
            if (int2(spvTextureSize(overheadMap, uint(0), _11963_dummy_parameter)).x > 1)
            {
                float2 param_34 = pixel;
                float gAtHere = groundAt(param_34);
                float _11975;
                if (gAtHere > (-10000.0f))
                {
                    float2 param_35 = p.xy;
                    float param_36 = gAtHere / 27.7128124237060546875f;
                    bool param_37 = true;
                    float2 param_38 = ambient_frame.xy;
                    _11975 = lotPoint(param_35, param_36, param_37, param_38).z;
                }
                else
                {
                    float2 param_39 = here.xy;
                    float param_40 = ambient_contact.w;
                    _11975 = terrainBaseClamped(param_39, param_40);
                }
                float fallbackBaseZ = _11975;
                float2 param_41 = here.xy;
                float param_42 = fallbackBaseZ;
                float groundBaseZ = terrainBaseAt(param_41, param_42);
                riseHere = max(0.0f, here.z - groundBaseZ) * 40.0f;
            }
            else
            {
                float2 param_43 = pixel;
                bool _12017 = groundAt(param_43) < (-10000.0f);
                bool _12026;
                if (!_12017)
                {
                    float2 param_44 = pixel + float2(0.0f, 4.0f);
                    _12026 = groundAt(param_44) < (-10000.0f);
                }
                else
                {
                    _12026 = _12017;
                }
                float _12027;
                if (_12026)
                {
                    _12027 = max(20.0f, (here.z - ambient_contact.w) * 40.0f);
                }
                else
                {
                    float2 param_45 = pixel;
                    float param_46 = p.z;
                    _12027 = riseAt(param_45, param_46);
                }
                riseHere = _12027;
            }
        }
        float _12055;
        if ((centre.w > 0.25f) || (riseHere >= 6.0f))
        {
            _12055 = 1.0f;
        }
        else
        {
            float2 param_47 = pixel;
            float param_48 = here.z;
            float param_49 = scale;
            _12055 = spriteFlatness(param_47, param_48, param_49);
        }
        float onGround = (1.0f - smoothstep(2.0f, 6.0f, riseHere)) * _12055;
        if (onSnow)
        {
            here += snowOffset;
            onGround = 1.0f;
        }
        int2 hereCell = int2(floor(here.xy + ambient_frame.w.xx));
        int2 param_50 = hereCell;
        int param_51 = 0;
        float param_52 = here.z;
        float hereBase0 = floorAt(param_50, param_51, param_52);
        int candUpperRow = clamp(int(floor(((here.z - hereBase0) / 2.9500000476837158203125f) + 0.5f)), 1, max(1, (storiesCount - 1)));
        float _12109;
        if (candUpperRow < storiesCount)
        {
            int2 param_53 = hereCell;
            int param_54 = candUpperRow;
            float param_55 = -100.0f;
            _12109 = floorAt(param_53, param_54, param_55);
        }
        else
        {
            _12109 = -100.0f;
        }
        float floor2Z = _12109;
        float _12125;
        if (floor2Z > (-50.0f))
        {
            _12125 = (1.0f - smoothstep(0.07999999821186065673828125f, 0.2199999988079071044921875f, abs(here.z - floor2Z))) * smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
        }
        else
        {
            _12125 = 0.0f;
        }
        float onLevel2Floor = _12125;
        float _12145;
        if (floor2Z > (-50.0f))
        {
            _12145 = floor2Z;
        }
        else
        {
            float _12153;
            if (candUpperRow < storiesCount)
            {
                _12153 = hereBase0 + (float(candUpperRow) * 2.9500000476837158203125f);
            }
            else
            {
                _12153 = -100.0f;
            }
            _12145 = _12153;
        }
        float seamZ = _12145;
        float rimKeyShift = smoothstep(0.449999988079071044921875f, 0.75f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f))) * 0.100000001490116119384765625f;
        float slabRim = 0.0f;
        float slabDz = 0.0f;
        bool _12178 = ((builtKind == 0) || (builtKind == 1)) && (!onSnow);
        bool _12184;
        if (_12178)
        {
            _12184 = centre.w < 0.25f;
        }
        else
        {
            _12184 = _12178;
        }
        bool _12187 = _12184 && (seamZ > (-50.0f));
        bool _12195;
        if (_12187)
        {
            _12195 = here.z >= (seamZ - 0.0599999986588954925537109375f);
        }
        else
        {
            _12195 = _12187;
        }
        bool _12204;
        if (_12195)
        {
            _12204 = here.z <= (seamZ + 0.23999999463558197021484375f);
        }
        else
        {
            _12204 = _12195;
        }
        if (_12204)
        {
            float rimStep = max(max(4.0f, ambScale * 1.75f), ((max(0.0f, here.z - seamZ) * 40.0f) + 6.5f) * scale);
            float2 param_56 = pixel + float2(0.0f, rimStep);
            float4 belowP = positionAt(param_56);
            bool dropsBelow = belowP.w >= 0.25f;
            if (!dropsBelow)
            {
                float2 param_57 = belowP.xy;
                float param_58 = belowP.z / 27.7128124237060546875f;
                bool param_59 = false;
                float2 param_60 = ambient_frame.xy;
                float3 belowLot = lotPoint(param_57, param_58, param_59, param_60);
                dropsBelow = belowLot.z < (seamZ - 0.070000000298023223876953125f);
            }
            if (dropsBelow)
            {
                float testDz = max(0.0f, (seamZ + 0.180000007152557373046875f) - here.z);
                float3 param_61 = here + float3(0.0f, 0.0f, testDz);
                float2 param_62 = p.xy - float2(0.0f, 40.0f * testDz);
                float param_63 = (key - rimKeyShift) + (0.800000011920928955078125f * testDz);
                float param_64 = 0.0f;
                float3 param_65;
                float2 param_66;
                float _12292 = matchArchWall(param_61, param_62, param_63, param_64, param_65, param_66);
                float3 tmpPos = param_65;
                float2 tmpN = param_66;
                float rimWall = _12292;
                if (rimWall > 0.5f)
                {
                    slabRim = 1.0f;
                    slabDz = testDz;
                }
            }
        }
        onLevel2Floor *= (1.0f - slabRim);
        onFlatFloor = max(onGround, onLevel2Floor);
        bool _12310 = centre.w < 0.25f;
        bool _12318;
        if (_12310)
        {
            uint _12315_dummy_parameter;
            _12318 = int2(spvTextureSize(simMaskMap, uint(0), _12315_dummy_parameter)).x > 1;
        }
        else
        {
            _12318 = _12310;
        }
        float _12319;
        if (_12318)
        {
            _12319 = simMaskMap.SampleLevel(_simMaskMap_sampler, pixel / ambient_extent.xy, 0.0f).x;
        }
        else
        {
            _12319 = 0.0f;
        }
        float simMaskVal = _12319;
        onDynamicSim = smoothstep(0.100000001490116119384765625f, 0.449999988079071044921875f, simMaskVal);
        uint _12336_dummy_parameter;
        bool _12344 = ((int2(spvTextureSize(simMaskMap, uint(0), _12336_dummy_parameter)).x <= 1) && (onDynamicSim < 0.9900000095367431640625f)) && hasVoxels;
        bool _12351;
        if (_12344)
        {
            _12351 = ambient_shadowView.w > 0.5f;
        }
        else
        {
            _12351 = _12344;
        }
        bool _12357;
        if (_12351)
        {
            _12357 = centre.w < 0.25f;
        }
        else
        {
            _12357 = _12351;
        }
        if (_12357)
        {
            float2 wpSelf = ambient_shadowView.xy + (p.xy * ambient_shadowView.z);
            bool _12375 = wpSelf.x >= ambient_dynShadowBounds.x;
            bool _12383;
            if (_12375)
            {
                _12383 = wpSelf.y >= ambient_dynShadowBounds.y;
            }
            else
            {
                _12383 = _12375;
            }
            bool _12391;
            if (_12383)
            {
                _12391 = wpSelf.x <= ambient_dynShadowBounds.z;
            }
            else
            {
                _12391 = _12383;
            }
            bool _12399;
            if (_12391)
            {
                _12399 = wpSelf.y <= ambient_dynShadowBounds.w;
            }
            else
            {
                _12399 = _12391;
            }
            if (_12399)
            {
                uint _12405_dummy_parameter;
                float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _12405_dummy_parameter)));
                bool _12409 = all(bool2(wpSelf.x >= 0.0f.xx.x, wpSelf.y >= 0.0f.xx.y));
                bool _12416;
                if (_12409)
                {
                    _12416 = all(bool2(wpSelf.x < wSize.x, wpSelf.y < wSize.y));
                }
                else
                {
                    _12416 = _12409;
                }
                if (_12416)
                {
                    float wSelf = worldDepthMap.Load(int3(clamp(int2(floor(wpSelf)), int2(0, 0), int2(wSize) - int2(1, 1)), 0)).x;
                    bool _12433 = wSelf < 0.99989998340606689453125f;
                    bool _12443;
                    if (_12433)
                    {
                        _12443 = abs(((0.62000000476837158203125f - wSelf) / 0.0030000000260770320892333984375f) - key) < 0.07999999821186065673828125f;
                    }
                    else
                    {
                        _12443 = _12433;
                    }
                    if (_12443)
                    {
                        onDynamicSim = 1.0f;
                    }
                }
            }
        }
        float roofSnow = lift.w;
        float3 matchedWallPos = here;
        float2 matchedWallN = 0.0f.xx;
        float archWallMatch = 0.0f;
        if ((onDynamicSim < 0.5f) && (builtKind == 2))
        {
            onLevel2Floor = 0.0f;
            onFlatFloor = 0.0f;
            matchedWallN = normalize((built.xy * 2.0f) - 1.0f.xx);
            float2 param_67 = p.xy;
            float param_68 = key;
            float2 param_69 = matchedWallN;
            matchedWallPos = builtWallPoint(param_67, param_68, param_69);
            archWallMatch = 1.0f;
        }
        else
        {
            bool _12476 = builtKind == 0;
            bool _12485;
            if (!_12476)
            {
                _12485 = (builtKind == 1) && (slabRim > 0.5f);
            }
            else
            {
                _12485 = _12476;
            }
            bool _12488 = _12485 && (!onSnow);
            bool _12494;
            if (_12488)
            {
                _12494 = centre.w < 0.25f;
            }
            else
            {
                _12494 = _12488;
            }
            if (((_12494 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f))
            {
                float _12511;
                if (hasVertGrad && (slabRim < 0.5f))
                {
                    _12511 = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
                }
                else
                {
                    _12511 = 0.0f;
                }
                float upCheck = _12511;
                float wallStoryRel = max(0.0f, (here.z - hereBase0) - (floor(max(0.0f, (here.z - hereBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f) * 2.9500000476837158203125f));
                float midWallBand = smoothstep(0.4600000083446502685546875f, 0.60000002384185791015625f, wallStoryRel) * (1.0f - smoothstep(2.6700000762939453125f, 2.809999942779541015625f, wallStoryRel));
                float upLo = lerp(0.2800000011920928955078125f, 0.560000002384185791015625f, midWallBand);
                float upHi = lerp(0.439999997615814208984375f, 0.7200000286102294921875f, midWallBand);
                if (upCheck < upHi)
                {
                    float wallKey = key - (slabRim * rimKeyShift);
                    float _12580;
                    if (slabRim > 0.5f)
                    {
                        _12580 = 0.0f;
                    }
                    else
                    {
                        _12580 = nSurf.x;
                    }
                    float3 param_70 = here + float3(0.0f, 0.0f, slabDz);
                    float2 param_71 = p.xy - float2(0.0f, 40.0f * slabDz);
                    float param_72 = wallKey + (0.800000011920928955078125f * slabDz);
                    float param_73 = _12580;
                    float3 param_74;
                    float2 param_75;
                    float _12593 = matchArchWall(param_70, param_71, param_72, param_73, param_74, param_75);
                    matchedWallPos = param_74;
                    matchedWallN = param_75;
                    archWallMatch = _12593;
                    if (archWallMatch > 0.001000000047497451305389404296875f)
                    {
                        if (slabRim > 0.5f)
                        {
                            matchedWallPos.z = here.z;
                        }
                        archWallMatch *= (1.0f - smoothstep(upLo, upHi, upCheck));
                        float _12617;
                        if (slabRim > 0.5f)
                        {
                            _12617 = 0.0f;
                        }
                        else
                        {
                            _12617 = smoothstep(0.02999999932944774627685546875f, 0.100000001490116119384765625f, dot(here.xy - matchedWallPos.xy, matchedWallN));
                        }
                        float frontOfWall = _12617;
                        if (hasVoxels && (frontOfWall > 0.001000000047497451305389404296875f))
                        {
                            int2 param_76 = vSize;
                            int vAoRows = voxelAoRows(param_76);
                            int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
                            float vTopMarginHalf = float(64 + (256 * vAoRows));
                            int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
                            float2 lotSz = max(ambient_drift.zw, 1.0f.xx);
                            float3 param_77 = here;
                            int2 param_78 = vSize;
                            int param_79 = vHalfH;
                            float param_80 = vTopMarginHalf;
                            int2 param_81 = vSliceMax;
                            float2 param_82 = lotSz;
                            float param_83 = 0.07999999821186065673828125f;
                            float selfHull = frontOfWall * dualViewHullSolid(param_77, param_78, param_79, param_80, param_81, param_82, param_83);
                            archWallMatch *= (1.0f - smoothstep(0.180000007152557373046875f, 0.579999983310699462890625f, selfHull));
                        }
                    }
                }
            }
        }
        bool _12694 = ((!onSnow) && hasVertGrad) && (archWallMatch < 0.5f);
        bool _12700;
        if (_12694)
        {
            _12700 = centre.w < 0.25f;
        }
        else
        {
            _12700 = _12694;
        }
        bool _12707 = (_12700 && (onLevel2Floor < 0.25f)) && (riseHere > 108.0f);
        bool _12714;
        if (_12707)
        {
            float3 param_84 = here;
            _12714 = indoors(param_84) < 0.20000000298023223876953125f;
        }
        else
        {
            _12714 = _12707;
        }
        float _12715;
        if (_12714)
        {
            _12715 = (smoothstep(108.0f, 116.0f, riseHere) * smoothstep(0.319999992847442626953125f, 0.60000002384185791015625f, dot(normal, float3(0.0f, -0.866025388240814208984375f, 0.5f)))) * (1.0f - archWallMatch);
        }
        else
        {
            _12715 = 0.0f;
        }
        float highRoof = _12715;
        roofCalm = clamp(max(roofSnow, highRoof), 0.0f, 1.0f);
        float nUp = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
        float nToward = dot(nSurf, float3(0.0f, 0.5f, 0.866025388240814208984375f));
        float nRight = nSurf.x;
        nLot = float3((nToward + nRight) * 0.707106769084930419921875f, (nToward - nRight) * 0.707106769084930419921875f, nUp);
        float2 _12759;
        if (length(nLot.xy) > 0.1500000059604644775390625f)
        {
            _12759 = normalize(nLot.xy);
        }
        else
        {
            _12759 = 0.0f.xx;
        }
        horizN = _12759;
        float gableWall = 0.0f;
        bool _12774 = ((!onSnow) && hasVertGrad) && (archWallMatch < 0.9900000095367431640625f);
        bool _12780;
        if (_12774)
        {
            _12780 = centre.w < 0.25f;
        }
        else
        {
            _12780 = _12774;
        }
        bool _12793 = (((_12780 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f)) && (riseHere > 102.0f);
        bool _12800;
        if (_12793)
        {
            float3 param_85 = here;
            _12800 = indoors(param_85) < 0.20000000298023223876953125f;
        }
        else
        {
            _12800 = _12793;
        }
        if (_12800)
        {
            float upAbs = abs(nUp);
            bool _12807 = upAbs < 0.319999992847442626953125f;
            bool _12814;
            if (_12807)
            {
                _12814 = length(nLot.xy) > 0.5f;
            }
            else
            {
                _12814 = _12807;
            }
            if (_12814)
            {
                gableWall = (smoothstep(102.0f, 112.0f, riseHere) * (1.0f - smoothstep(0.180000007152557373046875f, 0.319999992847442626953125f, upAbs))) * (1.0f - archWallMatch);
                if (hasVoxels && (gableWall > 0.001000000047497451305389404296875f))
                {
                    int2 param_86 = vSize;
                    int vAoRows_1 = voxelAoRows(param_86);
                    int vHalfH_1 = ((vSize.x / 2) + 128) + (256 * vAoRows_1);
                    float vTopMarginHalf_1 = float(64 + (256 * vAoRows_1));
                    int2 vSliceMax_1 = int2(vSize.x - 1, vHalfH_1 - 1);
                    float2 lotSz_1 = max(ambient_drift.zw, 1.0f.xx);
                    float3 param_87 = here;
                    int2 param_88 = vSize;
                    int param_89 = vHalfH_1;
                    float param_90 = vTopMarginHalf_1;
                    int2 param_91 = vSliceMax_1;
                    float2 param_92 = lotSz_1;
                    float param_93 = 0.1599999964237213134765625f;
                    float gHull = dualViewHullSolid(param_87, param_88, param_89, param_90, param_91, param_92, param_93);
                    gableWall *= (1.0f - smoothstep(0.180000007152557373046875f, 0.579999983310699462890625f, gHull));
                }
            }
        }
        hereSurf = here;
        if (archWallMatch > 0.001000000047497451305389404296875f)
        {
            isVertical = ((archWallMatch * (1.0f - onFlatFloor)) * (1.0f - roofCalm)) * (1.0f - onDynamicSim);
            hereSurf = lerp(here, matchedWallPos, archWallMatch.xxx);
            horizN = matchedWallN;
            float3 wallViewN = normalize((float3(0.0f, 0.5f, 0.866025388240814208984375f) * ((matchedWallN.x + matchedWallN.y) * 0.707106769084930419921875f)) + float3((matchedWallN.x - matchedWallN.y) * 0.707106769084930419921875f, 0.0f, 0.0f));
            nSurf = normalize(lerp(nSurf, wallViewN, archWallMatch.xxx));
            nLot = float3(matchedWallN, 0.0f);
        }
        if (gableWall > 0.001000000047497451305389404296875f)
        {
            isVertical = max(isVertical, gableWall * (1.0f - roofCalm));
            nLot = normalize(lerp(nLot, float3(horizN, 0.0f), gableWall.xxx));
        }
        float3 sunView = normalize(ambient_light.xyz + float3(0.0f, 0.0f, 9.9999997473787516355514526367188e-05f));
        float faceLit = smoothstep(-0.07999999821186065673828125f, 0.2199999988079071044921875f, dot(nSurf, sunView));
        float sunHorizLen = length(ambient_sunLot.xy);
        float2 _12970;
        if (sunHorizLen > 9.9999997473787516355514526367188e-05f)
        {
            _12970 = ambient_sunLot.xy / sunHorizLen.xx;
        }
        else
        {
            _12970 = float2(1.0f, 0.0f);
        }
        float2 sunDirXY = _12970;
        float _12985;
        if (length(horizN) > 0.5f)
        {
            _12985 = smoothstep(0.0f, 0.20000000298023223876953125f, dot(horizN, sunDirXY));
        }
        else
        {
            _12985 = faceLit;
        }
        float vertFaceLit = _12985;
        surfFaceLit = lerp(faceLit, vertFaceLit, isVertical);
        selfShadow = lerp(1.0f, surfFaceLit, max(isVertical, roofCalm));
        if (selfShadow <= 0.00999999977648258209228515625f)
        {
            color = float4(0.0f, 0.0f, 0.0f, 0.039999999105930328369140625f);
            return;
        }
    }
    float3 param_94 = hereSurf;
    float param_95 = onFlatFloor;
    float2 param_96 = lerp(horizN, 0.0f.xx, onDynamicSim.xx);
    float3 wall = wallRay(param_94, param_95, param_96);
    if (wall.x <= 0.00999999977648258209228515625f)
    {
        color = float4(0.0f, 0.0f, 0.0f, clamp(wall.z / 7.5f, 0.039999999105930328369140625f, 1.0f));
        return;
    }
    int orient = int(ambient_clouds.z + 0.5f);
    float2 _13042;
    if ((orient & 1) == 0)
    {
        _13042 = ambient_drift.zw;
    }
    else
    {
        _13042 = ambient_drift.wz;
    }
    float2 camLotSz = max(_13042, 1.0f.xx);
    bool _13060 = (centre.w < 0.25f) && (onFlatFloor < 0.5f);
    bool _13093;
    if (_13060)
    {
        bool _13065 = hereSurf.x < 0.25f;
        bool _13072;
        if (!_13065)
        {
            _13072 = hereSurf.y < 0.25f;
        }
        else
        {
            _13072 = _13065;
        }
        bool _13082;
        if (!_13072)
        {
            _13082 = hereSurf.x > (camLotSz.x - 0.25f);
        }
        else
        {
            _13082 = _13072;
        }
        bool _13092;
        if (!_13082)
        {
            _13092 = hereSurf.y > (camLotSz.y - 0.25f);
        }
        else
        {
            _13092 = _13082;
        }
        _13093 = _13092;
    }
    else
    {
        _13093 = _13060;
    }
    bool onOffLotSprite = _13093;
    float scenerySelfGuard = onOffLotSprite ? 1.0499999523162841796875f : 0.0500000007450580596923828125f;
    float2 ignCoord = floor(gl_FragCoord.xy) - floor(floor(ambient_view.xy + 0.5f.xx) / ambScale.xx);
    float ignPhase = frac(52.98291778564453125f * frac(dot(ignCoord, float2(0.067110560834407806396484375f, 0.005837149918079376220703125f))));
    float ignAngle = frac(52.98291778564453125f * frac(dot(ignCoord + float2(17.0f, 31.0f), float2(0.067110560834407806396484375f, 0.005837149918079376220703125f))));
    float2 param_97 = hereSurf.xy;
    float param_98 = hereSurf.z;
    float hereRelZ = hereSurf.z - terrainBaseAt(param_97, param_98);
    float3 marchOrigin = (hereSurf + float3(horizN * (0.20000000298023223876953125f * isVertical), 0.0f)) + (nLot * (0.180000007152557373046875f * roofCalm));
    float marchStart = lerp(lerp(0.64999997615814208984375f, 0.180000007152557373046875f, roofCalm), 0.1599999964237213134765625f, isVertical);
    marchStart = lerp(marchStart, 0.0599999986588954925537109375f, onFlatFloor);
    float selfSimGuard = lerp(0.100000001490116119384765625f * (1.0f - onFlatFloor), 0.62000000476837158203125f, onDynamicSim);
    float canopyClearZ = hereRelZ + lerp(0.20000000298023223876953125f, -0.0500000007450580596923828125f, isVertical);
    float3 param_99 = marchOrigin;
    float param_100 = marchStart;
    float param_101 = canopyClearZ;
    float param_102 = scenerySelfGuard;
    float param_103 = ignPhase;
    float param_104 = ignAngle;
    int2 param_105 = vSize;
    int param_106 = storiesCount;
    float3 march = sunMarchFast(param_99, param_100, param_101, param_102, param_103, param_104, param_105, param_106);
    float lit = min(min(wall.x, march.x), selfShadow);
    float window = 0.0f;
    bool _13206 = wall.y > 0.001000000047497451305389404296875f;
    bool _13212;
    if (_13206)
    {
        _13212 = march.x > 0.001000000047497451305389404296875f;
    }
    else
    {
        _13212 = _13206;
    }
    if (_13212)
    {
        float2 insideOffset = horizN * (0.25f * isVertical);
        float3 param_107 = hereSurf + float3(insideOffset, 0.0f);
        float inside = indoors(param_107);
        window = ((inside * max(onFlatFloor, isVertical * surfFaceLit)) * wall.y) * march.x;
    }
    float wallOcc = 1.0f - wall.x;
    float marchOcc = 1.0f - march.x;
    float selfOcc = 1.0f - selfShadow;
    float bSum = (wallOcc * wall.z) + (marchOcc * march.z);
    float bW = (wallOcc + marchOcc) + selfOcc;
    float _13272;
    if (bW > 9.9999997473787516355514526367188e-05f)
    {
        _13272 = clamp((bSum / bW) / 7.5f, 0.039999999105930328369140625f, 1.0f);
    }
    else
    {
        _13272 = 0.0f;
    }
    float penumbra = _13272;
    float4 param_108 = float4(lit, window, march.x, penumbra);
    color = bytesToTarget(param_108);
    if (lit > 0.0f)
    {
        float3 param_109 = marchOrigin - snowOffset;
        float2 param_110 = pixel;
        float param_111 = marchStart;
        float param_112 = selfSimGuard;
        surface = packSunSurface(param_109, param_110, param_111, param_112);
    }
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.surface = surface;
    stage_output.color = color;
    return stage_output;
}
