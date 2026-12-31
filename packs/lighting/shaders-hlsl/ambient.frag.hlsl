static const float _9044[5] = { 0.0625f, 0.25f, 0.375f, 0.25f, 0.0625f };
static const float _9138[3] = { -8.5f, -3.5f, 2.0f };
static const float3 _9476[8] = { float3(0.2199999988079071044921875f, -0.100000001490116119384765625f, 0.039999999105930328369140625f), float3(0.23000000417232513427734375f, 0.100000001490116119384765625f, 0.039999999105930328369140625f), float3(0.25f, 0.0f, 0.14000000059604644775390625f), float3(0.319999992847442626953125f, 0.0f, 0.07999999821186065673828125f), float3(0.2800000011920928955078125f, 0.0f, 0.3400000035762786865234375f), float3(0.449999988079071044921875f, 0.0f, 0.5f), float3(0.300000011920928955078125f, -0.14000000059604644775390625f, -0.2199999988079071044921875f), float3(0.300000011920928955078125f, 0.14000000059604644775390625f, -0.2199999988079071044921875f) };
static const float _9573[8] = { 1.0f, 1.0f, 0.85000002384185791015625f, 0.60000002384185791015625f, 0.7200000286102294921875f, 0.5f, 0.62000000476837158203125f, 0.62000000476837158203125f };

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
    uint4 ambient_casterRows[64] : packoffset(c84);
    uint4 ambient_lampAxes[32] : packoffset(c148);
};

Texture2D<float4> depthMap : register(t0, space2);
SamplerState _depthMap_sampler : register(s0, space2);
Texture2D<float4> groundMap : register(t1, space2);
SamplerState _groundMap_sampler : register(s1, space2);
Texture2D<float4> indoorMap : register(t3, space2);
SamplerState _indoorMap_sampler : register(s3, space2);
Texture2D<float4> overheadMap : register(t6, space2);
SamplerState _overheadMap_sampler : register(s6, space2);
Texture2D<float4> voxelMap : register(t9, space2);
SamplerState _voxelMap_sampler : register(s9, space2);
Texture2D<float4> worldDepthMap : register(t7, space2);
SamplerState _worldDepthMap_sampler : register(s7, space2);
Texture2D<float4> worldBackDepthMap : register(t8, space2);
SamplerState _worldBackDepthMap_sampler : register(s8, space2);
Texture2D<float4> sunShadowMap : register(t13, space2);
SamplerState _sunShadowMap_sampler : register(s13, space2);
Texture2D<float4> heightMap : register(t2, space2);
SamplerState _heightMap_sampler : register(s2, space2);
Texture2D<float4> seasonalSurface : register(t5, space2);
SamplerState _seasonalSurface_sampler : register(s5, space2);
Texture2D<float4> bounceMap : register(t12, space2);
SamplerState _bounceMap_sampler : register(s12, space2);
Texture2D<float4> builtSurfaceMap : register(t15, space2);
SamplerState _builtSurfaceMap_sampler : register(s15, space2);
Texture2D<float4> simMaskMap : register(t10, space2);
SamplerState _simMaskMap_sampler : register(s10, space2);
Texture2D<float4> layerMap : register(t11, space2);
SamplerState _layerMap_sampler : register(s11, space2);
Texture2D<float4> contactMap : register(t4, space2);
SamplerState _contactMap_sampler : register(s4, space2);
Texture2D<float4> lampLightMap : register(t14, space2);
SamplerState _lampLightMap_sampler : register(s14, space2);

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

void noSurface()
{
    color = float4(0.5f, 0.5f, 0.5f, 1.0f);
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
    bool _770 = rawDepth >= 1.0f;
    bool _785;
    if (_770)
    {
        bool _774 = dR2 >= 1.0f;
        bool _784;
        if (!_774)
        {
            _784 = abs(dL2 - dR2) >= 0.00179999996908009052276611328125f;
        }
        else
        {
            _784 = _774;
        }
        _785 = _784;
    }
    else
    {
        _785 = _770;
    }
    if (_785)
    {
        return rawDepth;
    }
    float dU2 = min(depthMap.Load(int3(clamp(fullPx - int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx - int2(0, s2), int2(0, 0), limitPx), 0)).x);
    float dD2 = min(depthMap.Load(int3(clamp(fullPx + int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx + int2(0, s2), int2(0, 0), limitPx), 0)).x);
    if (rawDepth >= 1.0f)
    {
        bool _841 = max(dU2, dD2) < 1.0f;
        bool _849;
        if (_841)
        {
            _849 = abs(dU2 - dD2) < 0.00179999996908009052276611328125f;
        }
        else
        {
            _849 = _841;
        }
        if (_849)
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
    bool _932 = bridge < 1.0f;
    bool _940;
    if (_932)
    {
        _940 = (rawDepth - bridge) > 0.000349999987520277500152587890625f;
    }
    else
    {
        _940 = _932;
    }
    return _940 ? bridge : rawDepth;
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

float3 wrappedNormal(float3 n)
{
    return normalize(lerp(n, float3(0.0f, 0.0f, 1.0f), 0.25f.xxx));
}

int voxelAoRows(int2 oSize)
{
    int aoSize = max(1, (oSize.x / 4));
    return max(1, (((oSize.y - oSize.x) - 256) / (512 + aoSize)));
}

float3 lotPoint(float2 scene, float key, bool terrain, float2 frame)
{
    float2 local = scene - frame;
    float _437;
    if (terrain)
    {
        _437 = ((16.0f * key) - local.y) / 40.0f;
    }
    else
    {
        _437 = ((16.0f * key) - local.y) / 52.799999237060546875f;
    }
    float h = _437;
    float _461;
    if (terrain)
    {
        _461 = key;
    }
    else
    {
        _461 = key - (0.800000011920928955078125f * h);
    }
    float s = _461;
    float u = local.x / 32.0f;
    return float3(0.5f * (s + u), 0.5f * (s - u), h);
}

int indoorBandH(int2 size)
{
    if (size.x <= 1)
    {
        return 1;
    }
    int orient = int(ambient_clouds.z + 0.5f);
    int _1222;
    if ((orient & 1) == 0)
    {
        _1222 = int(ambient_drift.w + 0.5f);
    }
    else
    {
        _1222 = int(ambient_drift.z + 0.5f);
    }
    int hTiles = _1222;
    int margin = int(ambient_frame.w + 0.5f);
    int _1243;
    if (hTiles > 0)
    {
        _1243 = hTiles + (2 * margin);
    }
    else
    {
        _1243 = size.x;
    }
    return _1243;
}

int indoorStories(int2 size, int bandH)
{
    int _1259;
    if (size.x <= 1)
    {
        _1259 = 2;
    }
    else
    {
        _1259 = max(1, (size.y / (2 * bandH)));
    }
    return _1259;
}

int4 indoorData(int2 at, int row, int width, int bandH)
{
    bool _1293 = width <= 1;
    bool _1300;
    if (!_1293)
    {
        _1300 = at.x < 0;
    }
    else
    {
        _1300 = _1293;
    }
    bool _1307;
    if (!_1300)
    {
        _1307 = at.y < 0;
    }
    else
    {
        _1307 = _1300;
    }
    bool _1315;
    if (!_1307)
    {
        _1315 = at.x >= width;
    }
    else
    {
        _1315 = _1307;
    }
    bool _1323;
    if (!_1315)
    {
        _1323 = at.y >= bandH;
    }
    else
    {
        _1323 = _1315;
    }
    if (_1323)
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
    uint _1622_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1622_dummy_parameter));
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
    float _1650;
    if (code == 0)
    {
        _1650 = fallback;
    }
    else
    {
        _1650 = (ambient_contact.w + (float(row) * 2.9500000476837158203125f)) + (float(code - 1) / 8.0f);
    }
    return _1650;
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
    bool _2268 = built.w > 0.100000001490116119384765625f;
    bool _2275;
    if (!_2268)
    {
        _2275 = built.x < 0.5f;
    }
    else
    {
        _2275 = _2268;
    }
    if (_2275)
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
    float _1176;
    if (ground < 1.0f)
    {
        _1176 = (((0.62000000476837158203125f - ground) / 0.0030000000260770320892333984375f) + ambient_view.w) * 27.7128124237060546875f;
    }
    else
    {
        _1176 = -100000.0f;
    }
    return _1176;
}

float terrainBaseClamped(float2 _point, float fallback)
{
    float2 size = ambient_drift.zw;
    bool _2763 = size.x <= 0.0f;
    bool _2770;
    if (!_2763)
    {
        _2770 = size.y <= 0.0f;
    }
    else
    {
        _2770 = _2763;
    }
    if (_2770)
    {
        return fallback;
    }
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2783;
    if (orientation == 1)
    {
        _2783 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2797;
        if (orientation == 2)
        {
            _2797 = size - _point;
        }
        else
        {
            float2 _2806;
            if (orientation == 3)
            {
                _2806 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2806 = _point;
            }
            _2797 = _2806;
        }
        _2783 = _2797;
    }
    float2 source = _2783;
    uint _2825_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2825_dummy_parameter));
    bool _2832 = mapSize.y >= (mapSize.x * 2);
    bool _2838;
    if (_2832)
    {
        _2838 = mapSize.x > 1;
    }
    else
    {
        _2838 = _2832;
    }
    int2 _2839;
    if (_2838)
    {
        _2839 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2839 = mapSize;
    }
    int2 baseSize = _2839;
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
    float2 _2628;
    if (orientation == 1)
    {
        _2628 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2642;
        if (orientation == 2)
        {
            _2642 = size - _point;
        }
        else
        {
            float2 _2651;
            if (orientation == 3)
            {
                _2651 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2651 = _point;
            }
            _2642 = _2651;
        }
        _2628 = _2642;
    }
    float2 source = _2628;
    bool _2669 = any(bool2(source.x < 0.0f.xx.x, source.y < 0.0f.xx.y));
    bool _2677;
    if (!_2669)
    {
        _2677 = any(bool2(source.x >= size.x, source.y >= size.y));
    }
    else
    {
        _2677 = _2669;
    }
    if (_2677)
    {
        return fallback;
    }
    uint _2685_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2685_dummy_parameter));
    bool _2692 = mapSize.y >= (mapSize.x * 2);
    bool _2698;
    if (_2692)
    {
        _2698 = mapSize.x > 1;
    }
    else
    {
        _2698 = _2692;
    }
    int2 _2699;
    if (_2698)
    {
        _2699 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2699 = mapSize;
    }
    int2 baseSize = _2699;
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
    float _3942;
    if (slope > 0.100000001490116119384765625f)
    {
        _3942 = max(0.0f, (z - ground) / ((slope * 4.0f) / 3.0f));
    }
    else
    {
        _3942 = 0.0f;
    }
    return _3942;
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

float3 snowSurfaceOffset(float4 lift)
{
    float3 _1193;
    if (lift.z > 0.5f)
    {
        _1193 = float3(1.25f, 1.25f, 1.0f) * lift.y;
    }
    else
    {
        _1193 = 0.0f.xxx;
    }
    return _1193;
}

int indoorStories()
{
    uint _1276_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1276_dummy_parameter));
    int2 param = size;
    int2 param_1 = size;
    int param_2 = indoorBandH(param);
    return indoorStories(param_1, param_2);
}

float matchArchWall(float3 rawHere, float2 sceneXY, float rawKey, float nSurfX, out float3 outWallPos, out float2 outWallN)
{
    outWallPos = rawHere;
    outWallN = 0.0f.xx;
    uint _2912_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _2912_dummy_parameter));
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
    float _3056;
    int _3104;
    int _3111;
    int _3133;
    float _3154;
    float _3273;
    float _3294;
    float2 _3314;
    float2 _3321;
    float2 _3332;
    float2 _3348;
    float2 _3359;
    float2 _3366;
    bool _3523;
    float _3684;
    for (int cy = 0; cy <= 1; cy++)
    {
        for (int cx = 0; cx <= 1; cx++)
        {
            int2 cell = baseCell + int2(cx, cy);
            bool _3005 = cell.x < 0;
            bool _3012;
            if (!_3005)
            {
                _3012 = cell.y < 0;
            }
            else
            {
                _3012 = _3005;
            }
            bool _3021;
            if (!_3012)
            {
                _3021 = cell.x >= mSize.x;
            }
            else
            {
                _3021 = _3012;
            }
            bool _3029;
            if (!_3021)
            {
                _3029 = cell.y >= bandH;
            }
            else
            {
                _3029 = _3021;
            }
            if (_3029)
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
                _3056 = terrainBaseAt(param_11, param_12);
            }
            else
            {
                _3056 = ambient_contact.w + (float(baseCode - 1) / 8.0f);
            }
            float base0 = _3056;
            int rBase = clamp(int(floor((shifted.z - base0) / 2.9500000476837158203125f)), 0, stories - 1);
            int wBits = 0;
            for (int rOff = 0; rOff <= 2; rOff++)
            {
                if (rOff == 0)
                {
                    _3104 = rBase;
                }
                else
                {
                    if (rOff == 1)
                    {
                        _3111 = rBase - 1;
                    }
                    else
                    {
                        _3111 = rBase + 1;
                    }
                    _3104 = _3111;
                }
                int r = _3104;
                if ((r < 0) || (r >= stories))
                {
                    continue;
                }
                if (r == 0)
                {
                    _3133 = baseCode;
                }
                else
                {
                    int2 param_13 = cell;
                    int param_14 = 1;
                    int param_15 = r;
                    int2 param_16 = mSize;
                    int param_17 = bandH;
                    int param_18 = stories;
                    _3133 = maskCatFast(param_13, param_14, param_15, param_16, param_17, param_18);
                }
                int rowCode = _3133;
                if (rowCode == 0)
                {
                    _3154 = base0 + (float(r) * 2.9500000476837158203125f);
                }
                else
                {
                    _3154 = (ambient_contact.w + (float(r) * 2.9500000476837158203125f)) + (float(rowCode - 1) / 8.0f);
                }
                float floorZ = _3154;
                bool _3179 = shifted.z < (floorZ - 0.1599999964237213134765625f);
                bool _3190;
                if (!_3179)
                {
                    _3190 = shifted.z > ((floorZ + 2.9500000476837158203125f) + 0.07999999821186065673828125f);
                }
                else
                {
                    _3190 = _3179;
                }
                if (_3190)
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
                bool2 _3268 = (d <= 1).xx;
                float2 wn = float2(_3268.x ? float2(1.0f, 0.0f).x : float2(0.0f, 1.0f).x, _3268.y ? float2(1.0f, 0.0f).y : float2(0.0f, 1.0f).y);
                if (d <= 1)
                {
                    _3273 = clamp(atS.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _3273 = clamp(atS.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pS = _3273;
                if (d <= 1)
                {
                    _3294 = clamp(atR.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _3294 = clamp(atR.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pR = _3294;
                if (d == 0)
                {
                    _3314 = cMin;
                }
                else
                {
                    if (d == 1)
                    {
                        _3321 = float2(cMax.x, cMin.y);
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _3332 = cMin;
                        }
                        else
                        {
                            _3332 = float2(cMin.x, cMax.y);
                        }
                        _3321 = _3332;
                    }
                    _3314 = _3321;
                }
                float2 segA = _3314;
                if (d == 0)
                {
                    _3348 = float2(cMin.x, cMax.y);
                }
                else
                {
                    if (d == 1)
                    {
                        _3359 = cMax;
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _3366 = float2(cMax.x, cMin.y);
                        }
                        else
                        {
                            _3366 = cMax;
                        }
                        _3359 = _3366;
                    }
                    _3348 = _3359;
                }
                float2 segB = _3348;
                float2 clS = lerp(segA, segB, pS.xx);
                float2 clR = lerp(segA, segB, pR.xx);
                float dS = length(atS - clS);
                float dR = length(atR - clR);
                bool useR = (dot(atR - clR, wn) >= (-0.0199999995529651641845703125f)) && (dR < dS);
                float dist = useR ? dR : dS;
                float w = 1.0f - smoothstep(0.07999999821186065673828125f, 0.1599999964237213134765625f, dist);
                if (w > 0.0f)
                {
                    bool2 _3430 = useR.xx;
                    float2 closest = float2(_3430.x ? clR.x : clS.x, _3430.y ? clR.y : clS.y);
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
                            _3523 = (column > 0.0f) || (column < (-1.0f));
                        }
                        else
                        {
                            _3523 = (column < 0.0f) || (column > 1.0f);
                        }
                        bestOverhangs = _3523;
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
                    bool2 _3641 = useR_1.xx;
                    float2 closest_1 = float2(_3641.x ? clR_1.x : clS_1.x, _3641.y ? clR_1.y : clS_1.y);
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
                        _3684 = (camDelta_1 < (-0.20000000298023223876953125f)) ? 0.449999988079071044921875f : 0.14000000059604644775390625f;
                    }
                    else
                    {
                        _3684 = 0.0f;
                    }
                    float endPen_1 = _3684;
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
                    bool2 _3822 = useR_2.xx;
                    float2 closest_2 = float2(_3822.x ? clR_2.x : clS_2.x, _3822.y ? clR_2.y : clS_2.y);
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
    bool _1781 = max(n.x, n.y) > 0.89999997615814208984375f;
    bool _1792;
    if (_1781)
    {
        _1792 = max(abs(delta.x), abs(delta.y)) < 0.100000001490116119384765625f;
    }
    else
    {
        _1792 = _1781;
    }
    if (_1792)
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
    bool _4779 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _4789;
    if (!_4779)
    {
        _4789 = op0.x >= float(oSize.x);
    }
    else
    {
        _4789 = _4779;
    }
    bool _4798;
    if (!_4789)
    {
        _4798 = op0.y >= float(halfH);
    }
    else
    {
        _4798 = _4789;
    }
    if (_4798)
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
    bool _4862 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _4872;
    if (!_4862)
    {
        _4872 = op1.x >= float(oSize.x);
    }
    else
    {
        _4872 = _4862;
    }
    bool _4881;
    if (!_4872)
    {
        _4881 = op1.y >= float(halfH);
    }
    else
    {
        _4881 = _4872;
    }
    if (_4881)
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
    uint _2029_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _2029_dummy_parameter));
    int2 param = mSize;
    int bandH = indoorBandH(param);
    int2 param_1 = mSize;
    int param_2 = bandH;
    int stories = indoorStories(param_1, param_2);
    float2 cell = (lot.xy + ambient_frame.w.xx) - 0.5f.xx;
    int2 base = int2(floor(cell));
    float2 f = clamp(((frac(cell) - 0.5f.xx) / 0.20000000298023223876953125f.xx) + 0.5f.xx, 0.0f.xx, 1.0f.xx);
    float sum = 0.0f;
    float _2079;
    float _2092;
    float2 _2226;
    float2 _2232;
    for (int i = 0; i < 4; i++)
    {
        if ((i & 1) == 1)
        {
            _2079 = f.x;
        }
        else
        {
            _2079 = 1.0f - f.x;
        }
        if ((i >> 1) == 1)
        {
            _2092 = f.y;
        }
        else
        {
            _2092 = 1.0f - f.y;
        }
        float weight = _2079 * _2092;
        int2 at = base + int2(i & 1, i >> 1);
        int2 param_3 = at;
        int param_4 = 0;
        int param_5 = mSize.x;
        int param_6 = bandH;
        int4 data = indoorData(param_3, param_4, param_5, param_6);
        bool _2122 = i == 0;
        bool _2129;
        if (_2122)
        {
            int4 param_7 = data;
            _2129 = structureDistance(param_7) >= 2;
        }
        else
        {
            _2129 = _2122;
        }
        if (_2129)
        {
            return 0.0f;
        }
        int baseCode = data.y;
        bool _2137 = baseCode == 0;
        bool _2145;
        if (!_2137)
        {
            _2145 = (data.w & 2) == 0;
        }
        else
        {
            _2145 = _2137;
        }
        if (_2145)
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
            _2226 = float2(1.0f, -1.0f);
        }
        else
        {
            if (part == 2)
            {
                _2232 = float2(-1.0f, 1.0f);
            }
            else
            {
                bool2 _2238 = (part == 3).xx;
                _2232 = float2(_2238.x ? (-1.0f).xx.x : 1.0f.xx.x, _2238.y ? (-1.0f).xx.y : 1.0f.xx.y);
            }
            _2226 = _2232;
        }
        float2 toward = _2226;
        sum += (weight * smoothstep(-0.0599999986588954925537109375f, 0.0599999986588954925537109375f, dot(((lot.xy + ambient_frame.w.xx) - float2(at)) - 0.5f.xx, toward)));
    }
    return sum;
}

int cellRoom(int4 data, float2 localU)
{
    int room = data.x >> 1;
    int part = data.z & 7;
    if ((room == 0) || (part == 0))
    {
        return room;
    }
    float2 _1447;
    if (part == 1)
    {
        _1447 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _1455;
        if (part == 2)
        {
            _1455 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _1465 = (part == 3).xx;
            _1455 = float2(_1465.x ? (-1.0f).xx.x : 1.0f.xx.x, _1465.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _1447 = _1455;
    }
    float2 toward = _1447;
    return (dot(localU - 0.5f.xx, toward) >= 0.0f) ? room : 0;
}

int4 indoorCell(int2 at, int row)
{
    uint _1350_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1350_dummy_parameter));
    int2 param = size;
    int bandH = indoorBandH(param);
    bool _1356 = row < 0;
    bool _1367;
    if (!_1356)
    {
        int2 param_1 = size;
        int param_2 = bandH;
        _1367 = row >= indoorStories(param_1, param_2);
    }
    else
    {
        _1367 = _1356;
    }
    if (_1367)
    {
        return int4(0, 0, 0, 0);
    }
    int2 param_3 = at;
    int param_4 = row;
    int param_5 = size.x;
    int param_6 = bandH;
    return indoorData(param_3, param_4, param_5, param_6);
}

int effectiveRoomAt(int2 cell, int row, float2 localU)
{
    int2 param = cell;
    int param_1 = row;
    int4 param_2 = indoorCell(param, param_1);
    float2 param_3 = localU;
    return cellRoom(param_2, param_3);
}

float floorWallAO(float3 here)
{
    float2 at = here.xy + ambient_frame.w.xx;
    int2 cell = int2(floor(at));
    float2 u = frac(at);
    uint _7326_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _7326_dummy_parameter));
    int2 param = size;
    int band = indoorBandH(param);
    int2 param_1 = size;
    int param_2 = band;
    int stories = indoorStories(param_1, param_2);
    int2 param_3 = cell;
    int param_4 = 0;
    int param_5 = size.x;
    int param_6 = band;
    int4 data = indoorData(param_3, param_4, param_5, param_6);
    int4 param_7 = data;
    if (structureDistance(param_7) >= 2)
    {
        return 0.0f;
    }
    int param_8 = data.y;
    int param_9 = 0;
    float param_10 = here.z;
    float base = floorHeight(param_8, param_9, param_10);
    int row = clamp(int(floor(((here.z - base) + 0.1500000059604644775390625f) / 2.9500000476837158203125f)), 0, stories - 1);
    if (row > 0)
    {
        int2 param_11 = cell;
        int param_12 = row;
        int param_13 = size.x;
        int param_14 = band;
        data = indoorData(param_11, param_12, param_13, param_14);
    }
    int2 param_15 = cell;
    int param_16 = stories + row;
    int param_17 = size.x;
    int param_18 = band;
    int4 edges = indoorData(param_15, param_16, param_17, param_18);
    int wallEdges = edges.x;
    int fenceEdges = edges.y;
    int4 param_19 = data;
    float2 param_20 = u;
    int rHere = cellRoom(param_19, param_20);
    uint _7417_dummy_parameter;
    float2 gridSize = float2(int2(spvTextureSize(heightMap, uint(0), _7417_dummy_parameter)));
    float occ = 0.0f;
    float _7431;
    float _7439;
    float _7448;
    int2 _7546;
    int2 _7553;
    float2 _7567;
    float2 _7576;
    float2 _7585;
    float2 _7626;
    float2 _7635;
    float2 _7644;
    for (int d = 0; d < 4; d++)
    {
        if (d == 0)
        {
            _7431 = u.x;
        }
        else
        {
            if (d == 1)
            {
                _7439 = 1.0f - u.x;
            }
            else
            {
                if (d == 2)
                {
                    _7448 = u.y;
                }
                else
                {
                    _7448 = 1.0f - u.y;
                }
                _7439 = _7448;
            }
            _7431 = _7439;
        }
        float dist = _7431;
        if (dist >= 0.560000002384185791015625f)
        {
            continue;
        }
        int bit = 1 << d;
        if ((wallEdges & bit) != 0)
        {
            float crease = exp((-dist) / 0.0949999988079071044921875f) * (1.0f - smoothstep(0.2800000011920928955078125f, 0.560000002384185791015625f, dist));
            float soft = 1.0f - (dist / 0.560000002384185791015625f);
            soft *= soft;
            occ += ((0.579999983310699462890625f * crease) + (0.519999980926513671875f * soft));
            continue;
        }
        if ((fenceEdges & bit) != 0)
        {
            if (dist < 0.300000011920928955078125f)
            {
                float crease_1 = exp((-dist) / 0.07500000298023223876953125f) * (1.0f - smoothstep(0.1599999964237213134765625f, 0.300000011920928955078125f, dist));
                float soft_1 = 1.0f - (dist / 0.300000011920928955078125f);
                soft_1 *= soft_1;
                occ += (0.680000007152557373046875f * ((0.60000002384185791015625f * crease_1) + (0.4799999892711639404296875f * soft_1)));
            }
            continue;
        }
        if ((wallEdges == 0) && (fenceEdges == 0))
        {
            if (d == 0)
            {
                _7546 = int2(-1, 0);
            }
            else
            {
                if (d == 1)
                {
                    _7553 = int2(1, 0);
                }
                else
                {
                    bool2 _7560 = (d == 2).xx;
                    _7553 = int2(_7560.x ? int2(0, -1).x : int2(0, 1).x, _7560.y ? int2(0, -1).y : int2(0, 1).y);
                }
                _7546 = _7553;
            }
            int2 _step = _7546;
            if (d == 0)
            {
                _7567 = float2(0.9900000095367431640625f, u.y);
            }
            else
            {
                if (d == 1)
                {
                    _7576 = float2(0.00999999977648258209228515625f, u.y);
                }
                else
                {
                    if (d == 2)
                    {
                        _7585 = float2(u.x, 0.9900000095367431640625f);
                    }
                    else
                    {
                        _7585 = float2(u.x, 0.00999999977648258209228515625f);
                    }
                    _7576 = _7585;
                }
                _7567 = _7576;
            }
            float2 nbrU = _7567;
            int2 param_21 = cell + _step;
            int param_22 = row;
            float2 param_23 = nbrU;
            int rNbr = effectiveRoomAt(param_21, param_22, param_23);
            bool _7610 = rHere == rNbr;
            bool _7619;
            if (!_7610)
            {
                _7619 = (rHere == 0) && (rNbr == 0);
            }
            else
            {
                _7619 = _7610;
            }
            if (_7619)
            {
                continue;
            }
            if (d == 0)
            {
                _7626 = float2(0.0f, u.y);
            }
            else
            {
                if (d == 1)
                {
                    _7635 = float2(1.0f, u.y);
                }
                else
                {
                    if (d == 2)
                    {
                        _7644 = float2(u.x, 0.0f);
                    }
                    else
                    {
                        _7644 = float2(u.x, 1.0f);
                    }
                    _7635 = _7644;
                }
                _7626 = _7635;
            }
            float2 edgeLocal = _7626;
            float2 edgePos = float2(cell) + edgeLocal;
            float2 dirF = float2(_step);
            float hA = ((0.5f - heightMap.SampleLevel(_heightMap_sampler, ((edgePos + (dirF * 0.0500000007450580596923828125f)) * ambient_frame.z) / gridSize, 0.0f).x) * 128.0f) - here.z;
            float hB = ((0.5f - heightMap.SampleLevel(_heightMap_sampler, ((edgePos - (dirF * 0.0500000007450580596923828125f)) * ambient_frame.z) / gridSize, 0.0f).x) * 128.0f) - here.z;
            float wallPresent = smoothstep(0.07999999821186065673828125f, 0.2800000011920928955078125f, max(hA, hB));
            float crease_2 = exp((-dist) / 0.0949999988079071044921875f) * (1.0f - smoothstep(0.2800000011920928955078125f, 0.560000002384185791015625f, dist));
            float soft_2 = 1.0f - (dist / 0.560000002384185791015625f);
            soft_2 *= soft_2;
            occ += (((0.579999983310699462890625f * crease_2) + (0.519999980926513671875f * soft_2)) * wallPresent);
        }
    }
    if ((wallEdges & 48) != 0)
    {
        if ((wallEdges & 16) != 0)
        {
            float dist_1 = abs(u.x - u.y) * 0.707106769084930419921875f;
            if (dist_1 < 0.560000002384185791015625f)
            {
                float crease_3 = exp((-dist_1) / 0.0949999988079071044921875f) * (1.0f - smoothstep(0.2800000011920928955078125f, 0.560000002384185791015625f, dist_1));
                float soft_3 = 1.0f - (dist_1 / 0.560000002384185791015625f);
                occ += ((0.579999983310699462890625f * crease_3) + ((0.519999980926513671875f * soft_3) * soft_3));
            }
        }
        if ((wallEdges & 32) != 0)
        {
            float dist_2 = abs((u.x + u.y) - 1.0f) * 0.707106769084930419921875f;
            if (dist_2 < 0.560000002384185791015625f)
            {
                float crease_4 = exp((-dist_2) / 0.0949999988079071044921875f) * (1.0f - smoothstep(0.2800000011920928955078125f, 0.560000002384185791015625f, dist_2));
                float soft_4 = 1.0f - (dist_2 / 0.560000002384185791015625f);
                occ += ((0.579999983310699462890625f * crease_4) + ((0.519999980926513671875f * soft_4) * soft_4));
            }
        }
    }
    else
    {
        if ((fenceEdges & 48) != 0)
        {
            if ((fenceEdges & 16) != 0)
            {
                float dist_3 = abs(u.x - u.y) * 0.707106769084930419921875f;
                if (dist_3 < 0.300000011920928955078125f)
                {
                    float crease_5 = exp((-dist_3) / 0.07500000298023223876953125f) * (1.0f - smoothstep(0.1599999964237213134765625f, 0.300000011920928955078125f, dist_3));
                    float soft_5 = 1.0f - (dist_3 / 0.300000011920928955078125f);
                    occ += (0.680000007152557373046875f * ((0.60000002384185791015625f * crease_5) + ((0.4799999892711639404296875f * soft_5) * soft_5)));
                }
            }
            if ((fenceEdges & 32) != 0)
            {
                float dist_4 = abs((u.x + u.y) - 1.0f) * 0.707106769084930419921875f;
                if (dist_4 < 0.300000011920928955078125f)
                {
                    float crease_6 = exp((-dist_4) / 0.07500000298023223876953125f) * (1.0f - smoothstep(0.1599999964237213134765625f, 0.300000011920928955078125f, dist_4));
                    float soft_6 = 1.0f - (dist_4 / 0.300000011920928955078125f);
                    occ += (0.680000007152557373046875f * ((0.60000002384185791015625f * crease_6) + ((0.4799999892711639404296875f * soft_6) * soft_6)));
                }
            }
        }
        else
        {
            int part = data.z & 7;
            if (part != 0)
            {
                float _7917;
                if (part <= 2)
                {
                    _7917 = abs(u.x - u.y) * 0.707106769084930419921875f;
                }
                else
                {
                    _7917 = abs((u.x + u.y) - 1.0f) * 0.707106769084930419921875f;
                }
                float dist_5 = _7917;
                if (dist_5 < 0.560000002384185791015625f)
                {
                    float2 _7944;
                    if (part <= 2)
                    {
                        _7944 = (0.5f * (u.x + u.y)).xx;
                    }
                    else
                    {
                        _7944 = float2(0.5f * ((u.x - u.y) + 1.0f), 0.5f * ((u.y - u.x) + 1.0f));
                    }
                    float2 edgeLocal_1 = _7944;
                    float2 edgePos_1 = float2(cell) + edgeLocal_1;
                    float hD = ((0.5f - heightMap.SampleLevel(_heightMap_sampler, (edgePos_1 * ambient_frame.z) / gridSize, 0.0f).x) * 128.0f) - here.z;
                    float wallPresent_1 = smoothstep(0.07999999821186065673828125f, 0.2800000011920928955078125f, hD);
                    float crease_7 = exp((-dist_5) / 0.0949999988079071044921875f) * (1.0f - smoothstep(0.2800000011920928955078125f, 0.560000002384185791015625f, dist_5));
                    float soft_7 = 1.0f - (dist_5 / 0.560000002384185791015625f);
                    occ += (((0.579999983310699462890625f * crease_7) + ((0.519999980926513671875f * soft_7) * soft_7)) * wallPresent_1);
                }
            }
        }
    }
    return clamp(occ, 0.0f, 1.4500000476837158203125f);
}

int2 casterCell(float2 pixel, float2 size)
{
    return clamp(int2(pixel * (float2(128.0f, 64.0f) / size)), int2(0, 0), int2(127, 63));
}

bool coversCaster(float2 pixel, float2 size)
{
    float2 param = pixel;
    float2 param_1 = size;
    int2 cell = casterCell(param, param_1);
    return (ambient_casterRows[cell.y][cell.x >> 5] & (1u << uint(cell.x & 31))) != 0u;
}

float dynamicSimOccAt(float3 q, float pad)
{
    if (ambient_shadowView.w <= 0.5f)
    {
        return 0.0f;
    }
    float2 scene = float2(32.0f * (q.x - q.y), (16.0f * (q.x + q.y)) - (40.0f * q.z)) + ambient_frame.xy;
    uint _4525_dummy_parameter;
    float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _4525_dummy_parameter)));
    float2 wp = ambient_shadowView.xy + (scene * ambient_shadowView.z);
    bool _4538 = any(bool2(wp.x < 0.5f.xx.x, wp.y < 0.5f.xx.y));
    bool _4548;
    if (!_4538)
    {
        float2 _4545 = wSize - 0.5f.xx;
        _4548 = any(bool2(wp.x >= _4545.x, wp.y >= _4545.y));
    }
    else
    {
        _4548 = _4538;
    }
    if (_4548)
    {
        return 0.0f;
    }
    float2 uv = wp / wSize;
    float4 wFront = worldDepthMap.GatherRed(_worldDepthMap_sampler, uv);
    if (min(min(wFront.x, wFront.y), min(wFront.z, wFront.w)) >= 0.99989998340606689453125f)
    {
        return 0.0f;
    }
    float4 wBack = worldBackDepthMap.GatherRed(_worldBackDepthMap_sampler, uv);
    float key = (q.x + q.y) + (0.800000011920928955078125f * q.z);
    float4 valid = step(wFront, 0.99989998340606689453125f.xxxx) * step(9.9999997473787516355514526367188e-05f.xxxx, wBack);
    float4 fKey = (0.62000000476837158203125f.xxxx - wFront) / 0.0030000000260770320892333984375f.xxxx;
    float4 bKey = (0.62000000476837158203125f.xxxx - wBack) / 0.0030000000260770320892333984375f.xxxx;
    float4 inSim = (valid * smoothstep((-pad).xxxx, 0.039999999105930328369140625f.xxxx, fKey - key.xxxx)) * smoothstep((-pad).xxxx, 0.039999999105930328369140625f.xxxx, key.xxxx - bKey);
    float2 f = frac(wp - 0.5f.xx);
    return lerp(lerp(inSim.w, inSim.z, f.x), lerp(inSim.x, inSim.y, f.x), f.y);
}

float simFootAO(float3 here)
{
    if (ambient_shadowView.w <= 0.5f)
    {
        return 0.0f;
    }
    float3 qC = float3(here.xy, here.z + 0.054999999701976776123046875f);
    float2 sceneC = float2(32.0f * (qC.x - qC.y), (16.0f * (qC.x + qC.y)) - (40.0f * qC.z)) + ambient_frame.xy;
    float2 wpC = ambient_shadowView.xy + (sceneC * ambient_shadowView.z);
    bool _8911 = wpC.x < (ambient_dynShadowBounds.x - 8.0f);
    bool _8921;
    if (!_8911)
    {
        _8921 = wpC.y < (ambient_dynShadowBounds.y - 8.0f);
    }
    else
    {
        _8921 = _8911;
    }
    bool _8931;
    if (!_8921)
    {
        _8931 = wpC.x > (ambient_dynShadowBounds.z + 8.0f);
    }
    else
    {
        _8931 = _8921;
    }
    bool _8941;
    if (!_8931)
    {
        _8941 = wpC.y > (ambient_dynShadowBounds.w + 8.0f);
    }
    else
    {
        _8941 = _8931;
    }
    if (_8941)
    {
        return 0.0f;
    }
    uint _8948_dummy_parameter;
    float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _8948_dummy_parameter)));
    bool _8953 = any(bool2(wpC.x < 8.0f.xx.x, wpC.y < 8.0f.xx.y));
    bool _8963;
    if (!_8953)
    {
        float2 _8960 = wSize - 8.0f.xx;
        _8963 = any(bool2(wpC.x >= _8960.x, wpC.y >= _8960.y));
    }
    else
    {
        _8963 = _8953;
    }
    if (_8963)
    {
        return 0.0f;
    }
    float2 param = wpC;
    float2 param_1 = wSize;
    if (!coversCaster(param, param_1))
    {
        return 0.0f;
    }
    int2 ic = int2(floor(wpC));
    float dMin = worldDepthMap.Load(int3(ic, 0)).x;
    dMin = min(dMin, worldDepthMap.Load(int3(ic + int2(-6, -4), 0)).x);
    dMin = min(dMin, worldDepthMap.Load(int3(ic + int2(6, -4), 0)).x);
    dMin = min(dMin, worldDepthMap.Load(int3(ic + int2(-6, 4), 0)).x);
    dMin = min(dMin, worldDepthMap.Load(int3(ic + int2(6, 4), 0)).x);
    if (dMin >= 0.99989998340606689453125f)
    {
        return 0.0f;
    }
    float acc = 0.0f;
    for (int iy = -2; iy <= 2; iy++)
    {
        float wy = _9044[iy + 2];
        for (int ix = -2; ix <= 2; ix++)
        {
            float3 q = float3(here.xy + (float2(float(ix), float(iy)) * 0.0500000007450580596923828125f), here.z + 0.054999999701976776123046875f);
            float3 param_2 = q;
            float param_3 = 0.100000001490116119384765625f;
            acc += (dynamicSimOccAt(param_2, param_3) * (_9044[ix + 2] * wy));
        }
    }
    return clamp(1.0f - exp((-acc) * 2.599999904632568359375f), 0.0f, 1.0f);
}

float3 sampleBakedGroundAO(float2 lotXY, int levelRow, int2 oSize)
{
    int aoSize = oSize.x / 4;
    if ((aoSize <= 0) || (levelRow < 0))
    {
        return 0.0f.xxx;
    }
    int2 param = oSize;
    int aoRows = voxelAoRows(param);
    if ((levelRow >> 2) >= aoRows)
    {
        return 0.0f.xxx;
    }
    int halfH = ((oSize.x / 2) + 128) + (256 * aoRows);
    int yBase = (halfH * 2) + ((levelRow >> 2) * aoSize);
    if (oSize.y < (yBase + aoSize))
    {
        return 0.0f.xxx;
    }
    float2 p = (lotXY * 8.0f) - 0.5f.xx;
    bool _8717 = p.x < (-0.5f);
    bool _8724;
    if (!_8717)
    {
        _8724 = p.y < (-0.5f);
    }
    else
    {
        _8724 = _8717;
    }
    bool _8733;
    if (!_8724)
    {
        _8733 = p.x >= float(aoSize);
    }
    else
    {
        _8733 = _8724;
    }
    bool _8742;
    if (!_8733)
    {
        _8742 = p.y >= float(aoSize);
    }
    else
    {
        _8742 = _8733;
    }
    if (_8742)
    {
        return 0.0f.xxx;
    }
    int2 i0 = int2(floor(p));
    float2 f = clamp(p - float2(i0), 0.0f.xx, 1.0f.xx);
    int2 maxC = (aoSize - 1).xx;
    int2 c00 = clamp(i0, int2(0, 0), maxC);
    int2 c10 = clamp(i0 + int2(1, 0), int2(0, 0), maxC);
    int2 c01 = clamp(i0 + int2(0, 1), int2(0, 0), maxC);
    int2 c11 = clamp(i0 + int2(1, 1), int2(0, 0), maxC);
    int xOff = (levelRow & 3) * aoSize;
    float3 v00 = voxelMap.Load(int3(int2(xOff + c00.x, yBase + c00.y), 0)).xyz;
    float3 v10 = voxelMap.Load(int3(int2(xOff + c10.x, yBase + c10.y), 0)).xyz;
    float3 v01 = voxelMap.Load(int3(int2(xOff + c01.x, yBase + c01.y), 0)).xyz;
    float3 v11 = voxelMap.Load(int3(int2(xOff + c11.x, yBase + c11.y), 0)).xyz;
    return lerp(lerp(v00, v10, f.x.xxx), lerp(v01, v11, f.x.xxx), f.y.xxx);
}

float voxelGroundAO(float3 here, float simContact, int levelRow, int2 vSize, out float outContact)
{
    float2 param = here.xy;
    int param_1 = levelRow;
    int2 param_2 = vSize;
    float3 baked = sampleBakedGroundAO(param, param_1, param_2);
    float staticContact = clamp(baked.x * 0.7799999713897705078125f, 0.0f, 1.0f);
    float combinedContact = max(staticContact, simContact);
    outContact = staticContact + ((combinedContact - staticContact) * lerp(1.0f, 0.519999980926513671875f, staticContact));
    float staticHemi = clamp(baked.z, 0.0f, 1.0f);
    float combinedHemi = max(staticHemi, clamp(staticHemi + (simContact * 0.2800000011920928955078125f), 0.0f, 1.0f));
    return staticHemi + ((combinedHemi - staticHemi) * 0.519999980926513671875f);
}

float2 sceneOf(float3 q)
{
    return float2(32.0f * (q.x - q.y), (16.0f * (q.x + q.y)) - (40.0f * q.z)) + ambient_frame.xy;
}

float offLotGroundAO(float3 here, float scale, inout float outContact)
{
    int2 limit = int2(ambient_extent.xy) - int2(1, 1);
    float3 param = here;
    float2 snapScene = (floor(sceneOf(param) * 0.5f) * 2.0f) + 1.0f.xx;
    float bestC = 0.0f;
    float sumC = 0.0f;
    float bestH = 0.0f;
    float sumH = 0.0f;
    for (int r = 0; r < 3; r++)
    {
        float sy = ambient_view.y + ((snapScene.y + _9138[r]) * scale);
        bool _9149 = sy < 0.0f;
        bool _9158;
        if (!_9149)
        {
            _9158 = sy > float(limit.y);
        }
        else
        {
            _9158 = _9149;
        }
        if (_9158)
        {
            continue;
        }
        int iy = int(floor(sy));
        for (int c = -6; c <= 6; c++)
        {
            float sx = ambient_view.x + ((snapScene.x + (float(c) * 2.5f)) * scale);
            bool _9187 = sx < 0.0f;
            bool _9196;
            if (!_9187)
            {
                _9196 = sx > float(limit.x);
            }
            else
            {
                _9196 = _9187;
            }
            if (_9196)
            {
                continue;
            }
            int2 sp = int2(int(floor(sx)), iy);
            float qDepth = depthMap.Load(int3(sp, 0)).x;
            if (qDepth >= 1.0f)
            {
                continue;
            }
            float2 qScene = ((float2(sp) + 0.5f.xx) - ambient_view.xy) / scale.xx;
            float2 param_1 = qScene;
            float param_2 = (0.62000000476837158203125f - qDepth) / 0.0030000000260770320892333984375f;
            bool param_3 = false;
            float2 param_4 = ambient_frame.xy;
            float3 qLot = lotPoint(param_1, param_2, param_3, param_4);
            float dz = qLot.z - here.z;
            if ((dz < (-0.100000001490116119384765625f)) || (dz > 0.7200000286102294921875f))
            {
                continue;
            }
            float dxy = length(qLot.xy - here.xy);
            if (dxy > 0.4799999892711639404296875f)
            {
                continue;
            }
            float zW = smoothstep(-0.100000001490116119384765625f, 0.00999999977648258209228515625f, dz) * (1.0f - smoothstep(0.4199999868869781494140625f, 0.7200000286102294921875f, dz));
            float cHit = (1.0f - smoothstep(0.039999999105930328369140625f, 0.3400000035762786865234375f, dxy)) * zW;
            float hHit = (1.0f - smoothstep(0.0599999986588954925537109375f, 0.4799999892711639404296875f, dxy)) * zW;
            bestC = max(bestC, cHit);
            sumC += cHit;
            bestH = max(bestH, hHit);
            sumH += hHit;
        }
    }
    outContact = clamp((bestC * 0.62000000476837158203125f) + min(sumC * 0.02500000037252902984619140625f, 0.1599999964237213134765625f), 0.0f, 0.7599999904632568359375f);
    return clamp((bestH * 0.37999999523162841796875f) + min(sumH * 0.02199999988079071044921875f, 0.180000007152557373046875f), 0.0f, 0.560000002384185791015625f);
}

int storyRowAt(int2 cell, float z, float fallbackBase, float margin)
{
    int stories = indoorStories();
    int2 param = cell;
    int param_1 = 0;
    float param_2 = fallbackBase;
    float base0 = floorAt(param, param_1, param_2);
    return clamp(int(floor(((z - base0) + margin) / 2.9500000476837158203125f)), 0, stories - 1);
}

float wallCornerAO(float3 here, float2 horizN)
{
    float2 planePos = here.xy + ambient_frame.w.xx;
    float2 at = planePos + (horizN * 0.100000001490116119384765625f);
    int2 baseCell = int2(floor(at - 0.5f.xx));
    float occ = 0.0f;
    int2 _8284;
    int2 _8290;
    float2 _8317;
    float2 _8324;
    float2 _8335;
    float2 _8351;
    float2 _8362;
    float2 _8369;
    float2 _8403;
    for (int cy = 0; cy <= 1; cy++)
    {
        for (int cx = 0; cx <= 1; cx++)
        {
            int2 cell = baseCell + int2(cx, cy);
            int2 param = cell;
            float param_1 = here.z;
            float param_2 = here.z;
            float param_3 = 0.1500000059604644775390625f;
            int row = storyRowAt(param, param_1, param_2, param_3);
            int2 param_4 = cell;
            int param_5 = 3;
            int param_6 = row;
            int wallEdges = maskCatAt(param_4, param_5, param_6);
            if (wallEdges == 0)
            {
                continue;
            }
            float2 cMin = float2(cell);
            float2 cMax = cMin + 1.0f.xx;
            for (int d = 0; d < 4; d++)
            {
                if ((wallEdges & (1 << d)) == 0)
                {
                    continue;
                }
                if (d == 0)
                {
                    _8284 = int2(-1, 0);
                }
                else
                {
                    if (d == 1)
                    {
                        _8290 = int2(1, 0);
                    }
                    else
                    {
                        bool2 _8296 = (d == 2).xx;
                        _8290 = int2(_8296.x ? int2(0, -1).x : int2(0, 1).x, _8296.y ? int2(0, -1).y : int2(0, 1).y);
                    }
                    _8284 = _8290;
                }
                int2 _step = _8284;
                float perpWeight = 1.0f - smoothstep(0.7599999904632568359375f, 0.949999988079071044921875f, -dot(float2(_step), horizN));
                if (perpWeight <= 0.001000000047497451305389404296875f)
                {
                    continue;
                }
                if (d == 0)
                {
                    _8317 = cMin;
                }
                else
                {
                    if (d == 1)
                    {
                        _8324 = float2(cMax.x, cMin.y);
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _8335 = cMin;
                        }
                        else
                        {
                            _8335 = float2(cMin.x, cMax.y);
                        }
                        _8324 = _8335;
                    }
                    _8317 = _8324;
                }
                float2 segA = _8317;
                if (d == 0)
                {
                    _8351 = float2(cMin.x, cMax.y);
                }
                else
                {
                    if (d == 1)
                    {
                        _8362 = cMax;
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _8369 = float2(cMax.x, cMin.y);
                        }
                        else
                        {
                            _8369 = cMax;
                        }
                        _8362 = _8369;
                    }
                    _8351 = _8362;
                }
                float2 segB = _8351;
                float frontHemi = smoothstep(0.14000000059604644775390625f, 0.449999988079071044921875f, max(dot(segA - planePos, horizN), dot(segB - planePos, horizN)));
                if (frontHemi <= 0.001000000047497451305389404296875f)
                {
                    continue;
                }
                if (d <= 1)
                {
                    _8403 = float2(segA.x, clamp(at.y, cMin.y, cMax.y));
                }
                else
                {
                    _8403 = float2(clamp(at.x, cMin.x, cMax.x), segA.y);
                }
                float2 closest = _8403;
                float dist = length(at - closest);
                if (dist >= 0.4600000083446502685546875f)
                {
                    continue;
                }
                float t = 1.0f - (dist / 0.4600000083446502685546875f);
                float term = ((0.550000011920928955078125f * exp((-dist) / 0.0900000035762786865234375f)) * (1.0f - smoothstep(0.23999999463558197021484375f, 0.4600000083446502685546875f, dist))) + ((0.449999988079071044921875f * t) * t);
                occ = max(occ, (perpWeight * frontHemi) * term);
            }
            if ((wallEdges & 16) != 0)
            {
                float2 diagN = float2(-0.707106769084930419921875f, 0.707106769084930419921875f);
                float perpWeight_1 = 1.0f - smoothstep(0.800000011920928955078125f, 0.9700000286102294921875f, abs(dot(diagN, horizN)));
                float frontHemi_1 = smoothstep(0.14000000059604644775390625f, 0.449999988079071044921875f, max(dot(cMin - planePos, horizN), dot(cMax - planePos, horizN)));
                if ((perpWeight_1 * frontHemi_1) > 0.001000000047497451305389404296875f)
                {
                    float proj = clamp(0.5f * ((at.x - cMin.x) + (at.y - cMin.y)), 0.0f, 1.0f);
                    float dist_1 = length(at - (cMin + proj.xx));
                    if (dist_1 < 0.4600000083446502685546875f)
                    {
                        float t_1 = 1.0f - (dist_1 / 0.4600000083446502685546875f);
                        float term_1 = ((0.5f * exp((-dist_1) / 0.0900000035762786865234375f)) * (1.0f - smoothstep(0.23999999463558197021484375f, 0.4600000083446502685546875f, dist_1))) + ((0.4000000059604644775390625f * t_1) * t_1);
                        occ = max(occ, (perpWeight_1 * frontHemi_1) * term_1);
                    }
                }
            }
            if ((wallEdges & 32) != 0)
            {
                float2 diagN_1 = 0.707106769084930419921875f.xx;
                float perpWeight_2 = 1.0f - smoothstep(0.800000011920928955078125f, 0.9700000286102294921875f, abs(dot(diagN_1, horizN)));
                float2 segA_1 = float2(cMin.x, cMax.y);
                float2 segB_1 = float2(cMax.x, cMin.y);
                float frontHemi_2 = smoothstep(0.14000000059604644775390625f, 0.449999988079071044921875f, max(dot(segA_1 - planePos, horizN), dot(segB_1 - planePos, horizN)));
                if ((perpWeight_2 * frontHemi_2) > 0.001000000047497451305389404296875f)
                {
                    float proj_1 = clamp(0.5f * ((at.x - cMin.x) - (at.y - cMax.y)), 0.0f, 1.0f);
                    float dist_2 = length(at - float2(cMin.x + proj_1, cMax.y - proj_1));
                    if (dist_2 < 0.4600000083446502685546875f)
                    {
                        float t_2 = 1.0f - (dist_2 / 0.4600000083446502685546875f);
                        float term_2 = ((0.5f * exp((-dist_2) / 0.0900000035762786865234375f)) * (1.0f - smoothstep(0.23999999463558197021484375f, 0.4600000083446502685546875f, dist_2))) + ((0.4000000059604644775390625f * t_2) * t_2);
                        occ = max(occ, (perpWeight_2 * frontHemi_2) * term_2);
                    }
                }
            }
        }
    }
    return clamp(occ, 0.0f, 1.0f);
}

float foundationFenceAO(float3 here, float2 normal, float groundZ)
{
    float2 at = here.xy + ambient_frame.w.xx;
    int2 post = int2(floor(at + 0.5f.xx));
    float2 delta = at - float2(post);
    float depthShift = dot(delta, normal) / (normal.x + normal.y);
    float2 offset = delta - depthShift.xx;
    float dist = length(offset);
    if (dist >= 0.2599999904632568359375f)
    {
        return 0.0f;
    }
    bool diagonal = min(normal.x, normal.y) > 0.5f;
    int _1915;
    if (diagonal)
    {
        _1915 = 5;
    }
    else
    {
        _1915 = (normal.x > 0.5f) ? 4 : 1;
    }
    int outward = _1915;
    int2 param = post;
    int param_1 = 4;
    int param_2 = 0;
    int fences = maskCatAt(param, param_1, param_2);
    if ((fences & (outward | 16)) == 0)
    {
        return 0.0f;
    }
    int2 slab = int2(floor((float2(post) + offset) - (normal * 0.039999999105930328369140625f)));
    int2 param_3 = slab;
    int param_4 = 2;
    int param_5 = 0;
    if ((maskCatAt(param_3, param_4, param_5) & 8) == 0)
    {
        return 0.0f;
    }
    float z = here.z - (0.800000011920928955078125f * depthShift);
    int2 param_6 = slab;
    int param_7 = 0;
    float param_8 = groundZ;
    if (z > (floorAt(param_6, param_7, param_8) + 0.0199999995529651641845703125f))
    {
        return 0.0f;
    }
    int2 param_9 = post;
    int param_10 = 0;
    float param_11 = groundZ;
    float base = floorAt(param_9, param_10, param_11);
    float height = z - base;
    float coverage = smoothstep(-0.0599999986588954925537109375f, 0.0199999995529651641845703125f, height) * (1.0f - smoothstep(1.019999980926513671875f, 1.17999994754791259765625f, height));
    float soft = 1.0f - (dist / 0.2599999904632568359375f);
    return (coverage * ((0.36000001430511474609375f * exp((-dist) / 0.054999999701976776123046875f)) + ((0.23999999463558197021484375f * soft) * soft))) * (1.0f - smoothstep(0.1599999964237213134765625f, 0.2599999904632568359375f, dist));
}

float sampleHullSlice(float2 op, float key, int yOffset, int2 sliceMax, float pad)
{
    float2 p = op - 0.5f.xx;
    int2 i0 = int2(floor(p));
    float2 f = clamp(p - float2(i0), 0.0f.xx, 1.0f.xx);
    int2 c00 = clamp(i0, int2(0, 0), sliceMax);
    int2 c10 = clamp(i0 + int2(1, 0), int2(0, 0), sliceMax);
    int2 c01 = clamp(i0 + int2(0, 1), int2(0, 0), sliceMax);
    int2 c11 = clamp(i0 + int2(1, 1), int2(0, 0), sliceMax);
    int4 r00 = int4((voxelMap.Load(int3(int2(c00.x, c00.y + yOffset), 0)) * 255.0f) + 0.5f.xxxx);
    int4 r10 = int4((voxelMap.Load(int3(int2(c10.x, c10.y + yOffset), 0)) * 255.0f) + 0.5f.xxxx);
    int4 r01 = int4((voxelMap.Load(int3(int2(c01.x, c01.y + yOffset), 0)) * 255.0f) + 0.5f.xxxx);
    int4 r11 = int4((voxelMap.Load(int3(int2(c11.x, c11.y + yOffset), 0)) * 255.0f) + 0.5f.xxxx);
    int f00 = (r00.x * 256) + r00.y;
    int f10 = (r10.x * 256) + r10.y;
    int f01 = (r01.x * 256) + r01.y;
    int f11 = (r11.x * 256) + r11.y;
    if ((((f00 | f10) | f01) | f11) == 0)
    {
        return 0.0f;
    }
    float _4168;
    if (f00 == 0)
    {
        _4168 = 0.0f;
    }
    else
    {
        _4168 = smoothstep(-pad, 0.039999999105930328369140625f, ((float(f00) / 256.0f) - 16.0f) - key) * smoothstep(-pad, 0.039999999105930328369140625f, key - ((float((r00.z * 256) + r00.w) / 256.0f) - 16.0f));
    }
    float v00 = _4168;
    float _4200;
    if (f10 == 0)
    {
        _4200 = 0.0f;
    }
    else
    {
        _4200 = smoothstep(-pad, 0.039999999105930328369140625f, ((float(f10) / 256.0f) - 16.0f) - key) * smoothstep(-pad, 0.039999999105930328369140625f, key - ((float((r10.z * 256) + r10.w) / 256.0f) - 16.0f));
    }
    float v10 = _4200;
    float _4232;
    if (f01 == 0)
    {
        _4232 = 0.0f;
    }
    else
    {
        _4232 = smoothstep(-pad, 0.039999999105930328369140625f, ((float(f01) / 256.0f) - 16.0f) - key) * smoothstep(-pad, 0.039999999105930328369140625f, key - ((float((r01.z * 256) + r01.w) / 256.0f) - 16.0f));
    }
    float v01 = _4232;
    float _4264;
    if (f11 == 0)
    {
        _4264 = 0.0f;
    }
    else
    {
        _4264 = smoothstep(-pad, 0.039999999105930328369140625f, ((float(f11) / 256.0f) - 16.0f) - key) * smoothstep(-pad, 0.039999999105930328369140625f, key - ((float((r11.z * 256) + r11.w) / 256.0f) - 16.0f));
    }
    float v11 = _4264;
    return lerp(lerp(v00, v10, f.x), lerp(v01, v11, f.x), f.y);
}

float dualViewHullAtPrecomp(float3 q, int2 oSize, int halfH, float topMarginHalf, int2 sliceMax, float2 lotSz, float spreadPx)
{
    float pad = 0.180000007152557373046875f + (0.0199999995529651641845703125f * spreadPx);
    float2 op0 = float2(((q.x - q.y) + lotSz.x) * 16.0f, (((q.x + q.y) * 8.0f) - (q.z * 20.0f)) + topMarginHalf);
    bool _4356 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _4366;
    if (!_4356)
    {
        _4366 = op0.x >= float(oSize.x);
    }
    else
    {
        _4366 = _4356;
    }
    bool _4375;
    if (!_4366)
    {
        _4375 = op0.y >= float(halfH);
    }
    else
    {
        _4375 = _4366;
    }
    if (_4375)
    {
        return 0.0f;
    }
    float key0 = (q.x + q.y) + (0.800000011920928955078125f * q.z);
    float2 param = op0;
    float param_1 = key0;
    int param_2 = 0;
    int2 param_3 = sliceMax;
    float param_4 = pad;
    float in0 = sampleHullSlice(param, param_1, param_2, param_3, param_4);
    if (in0 <= 0.00999999977648258209228515625f)
    {
        return 0.0f;
    }
    float3 qB = float3(lotSz.y - q.y, q.x, q.z);
    float2 op1 = float2(((qB.x - qB.y) + lotSz.x) * 16.0f, (((qB.x + qB.y) * 8.0f) - (qB.z * 20.0f)) + topMarginHalf);
    bool _4442 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _4452;
    if (!_4442)
    {
        _4452 = op1.x >= float(oSize.x);
    }
    else
    {
        _4452 = _4442;
    }
    bool _4461;
    if (!_4452)
    {
        _4461 = op1.y >= float(halfH);
    }
    else
    {
        _4461 = _4452;
    }
    if (_4461)
    {
        return 0.0f;
    }
    float key1 = (qB.x + qB.y) + (0.800000011920928955078125f * qB.z);
    float2 param_5 = op1;
    float param_6 = key1;
    int param_7 = halfH;
    int2 param_8 = sliceMax;
    float param_9 = pad;
    float in1 = sampleHullSlice(param_5, param_6, param_7, param_8, param_9);
    return min(in0, in1);
}

float voxelWallAO(float3 here, float2 horizN, float floorZ, int2 vSize, int vHalfH, float vTopMarginHalf, int2 vSliceMax, float2 lotSz)
{
    float2 tang = float2(-horizN.y, horizN.x);
    float2 faceAt = (here.xy + ambient_frame.w.xx) + (horizN * 0.2199999988079071044921875f);
    int2 faceCell = int2(floor(faceAt));
    int2 param = faceCell;
    float param_1 = here.z;
    float param_2 = here.z;
    float param_3 = 0.1500000059604644775390625f;
    int wallRow = storyRowAt(param, param_1, param_2, param_3);
    int2 param_4 = faceCell;
    int param_5 = wallRow;
    float2 param_6 = frac(faceAt);
    int faceRoom = effectiveRoomAt(param_4, param_5, param_6);
    float ceilLim = (floorZ + 2.9500000476837158203125f) - 0.14000000059604644775390625f;
    float floorLim = floorZ + 0.119999997317790985107421875f;
    float sum = 0.0f;
    float wSum = 0.0f;
    float _9552;
    for (int i = 0; i < 8; i++)
    {
        float3 o = _9476[i];
        float qz = here.z + o.z;
        if (((i >= 4) && (i <= 5)) && (qz > ceilLim))
        {
            continue;
        }
        if ((i >= 6) && (qz < floorLim))
        {
            continue;
        }
        float3 q = float3((here.xy + (horizN * o.x)) + (tang * o.y), qz);
        float2 qAt = q.xy + ambient_frame.w.xx;
        int2 qCell = int2(floor(qAt));
        int2 param_7 = qCell;
        int param_8 = wallRow;
        float2 param_9 = frac(qAt);
        float sameRoom = float(effectiveRoomAt(param_7, param_8, param_9) == faceRoom);
        if (sameRoom > 0.5f)
        {
            float3 param_10 = q;
            int2 param_11 = vSize;
            int param_12 = vHalfH;
            float param_13 = vTopMarginHalf;
            int2 param_14 = vSliceMax;
            float2 param_15 = lotSz;
            float param_16 = 0.75f;
            _9552 = dualViewHullAtPrecomp(param_10, param_11, param_12, param_13, param_14, param_15, param_16);
        }
        else
        {
            _9552 = 0.0f;
        }
        float occ = _9552;
        sum += (occ * _9573[i]);
        wSum += _9573[i];
    }
    float raw = sum / max(wSum, 9.9999997473787516355514526367188e-05f);
    return clamp((raw - 0.0350000001490116119384765625f) * 1.32000005245208740234375f, 0.0f, 1.0f);
}

float simWallProximityAO(float3 here, float2 horizN)
{
    if (ambient_shadowView.w <= 0.5f)
    {
        return 0.0f;
    }
    float3 probe = float3(here.xy + (horizN * 0.2199999988079071044921875f), here.z);
    float3 param = probe;
    float2 sc = sceneOf(param);
    float2 wp = ambient_shadowView.xy + (sc * ambient_shadowView.z);
    bool _9637 = wp.x < (ambient_dynShadowBounds.x - 8.0f);
    bool _9647;
    if (!_9637)
    {
        _9647 = wp.y < (ambient_dynShadowBounds.y - 8.0f);
    }
    else
    {
        _9647 = _9637;
    }
    bool _9657;
    if (!_9647)
    {
        _9657 = wp.x > (ambient_dynShadowBounds.z + 8.0f);
    }
    else
    {
        _9657 = _9647;
    }
    bool _9667;
    if (!_9657)
    {
        _9667 = wp.y > (ambient_dynShadowBounds.w + 8.0f);
    }
    else
    {
        _9667 = _9657;
    }
    if (_9667)
    {
        return 0.0f;
    }
    uint _9674_dummy_parameter;
    float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _9674_dummy_parameter)));
    bool _9679 = any(bool2(wp.x < 6.0f.xx.x, wp.y < 6.0f.xx.y));
    bool _9689;
    if (!_9679)
    {
        float2 _9686 = wSize - 6.0f.xx;
        _9689 = any(bool2(wp.x >= _9686.x, wp.y >= _9686.y));
    }
    else
    {
        _9689 = _9679;
    }
    if (_9689)
    {
        return 0.0f;
    }
    float2 param_1 = wp;
    float2 param_2 = wSize;
    if (!coversCaster(param_1, param_2))
    {
        return 0.0f;
    }
    int2 ic = int2(floor(wp));
    float dMin = worldDepthMap.Load(int3(ic, 0)).x;
    dMin = min(dMin, worldDepthMap.Load(int3(ic + int2(-5, 0), 0)).x);
    dMin = min(dMin, worldDepthMap.Load(int3(ic + int2(5, 0), 0)).x);
    if (dMin >= 0.99989998340606689453125f)
    {
        return 0.0f;
    }
    float2 tang = float2(-horizN.y, horizN.x);
    float3 param_3 = float3(here.xy + (horizN * 0.14000000059604644775390625f), here.z);
    float param_4 = 0.14000000059604644775390625f;
    float o0 = dynamicSimOccAt(param_3, param_4);
    float3 param_5 = float3((here.xy + (horizN * 0.25f)) + (tang * 0.100000001490116119384765625f), here.z + 0.039999999105930328369140625f);
    float param_6 = 0.1500000059604644775390625f;
    float o1 = dynamicSimOccAt(param_5, param_6);
    float3 param_7 = float3((here.xy + (horizN * 0.25f)) - (tang * 0.100000001490116119384765625f), here.z + 0.039999999105930328369140625f);
    float param_8 = 0.1500000059604644775390625f;
    float o2 = dynamicSimOccAt(param_7, param_8);
    float3 param_9 = float3(here.xy + (horizN * 0.37999999523162841796875f), here.z - 0.0599999986588954925537109375f);
    float param_10 = 0.1599999964237213134765625f;
    float o3 = dynamicSimOccAt(param_9, param_10);
    return clamp((((0.37999999523162841796875f * o0) + (0.23999999463558197021484375f * o1)) + (0.23999999463558197021484375f * o2)) + (0.14000000059604644775390625f * o3), 0.0f, 1.0f);
}

float spriteWallProximityAO(float3 here, int row, float storySpriteZ)
{
    float2 at = here.xy + ambient_frame.w.xx;
    int2 cell = int2(floor(at));
    float2 u = frac(at);
    int2 param = cell;
    int param_1 = 3;
    int param_2 = row;
    int wEdges = maskCatAt(param, param_1, param_2);
    if (storySpriteZ > 0.319999992847442626953125f)
    {
        int upMask = (((wEdges & 64) != 0) ? 3 : 0) | (((wEdges & 128) != 0) ? 60 : 0);
        wEdges &= upMask;
    }
    wEdges &= 63;
    if (wEdges == 0)
    {
        return 0.0f;
    }
    float occ = 0.0f;
    float _8087;
    float _8095;
    float _8104;
    for (int d = 0; d < 4; d++)
    {
        if ((wEdges & (1 << d)) == 0)
        {
            continue;
        }
        if (d == 0)
        {
            _8087 = u.x;
        }
        else
        {
            if (d == 1)
            {
                _8095 = 1.0f - u.x;
            }
            else
            {
                if (d == 2)
                {
                    _8104 = u.y;
                }
                else
                {
                    _8104 = 1.0f - u.y;
                }
                _8095 = _8104;
            }
            _8087 = _8095;
        }
        float dist = _8087;
        if (dist >= 0.439999997615814208984375f)
        {
            continue;
        }
        float t = 1.0f - (dist / 0.439999997615814208984375f);
        occ += ((0.519999980926513671875f * t) * t);
    }
    if ((wEdges & 16) != 0)
    {
        float dist_1 = abs(u.x - u.y) * 0.707106769084930419921875f;
        if (dist_1 < 0.439999997615814208984375f)
        {
            float t_1 = 1.0f - (dist_1 / 0.439999997615814208984375f);
            occ += ((0.4600000083446502685546875f * t_1) * t_1);
        }
    }
    if ((wEdges & 32) != 0)
    {
        float dist_2 = abs((u.x + u.y) - 1.0f) * 0.707106769084930419921875f;
        if (dist_2 < 0.439999997615814208984375f)
        {
            float t_2 = 1.0f - (dist_2 / 0.439999997615814208984375f);
            occ += ((0.4600000083446502685546875f * t_2) * t_2);
        }
    }
    return clamp(occ, 0.0f, 1.0499999523162841796875f);
}

void dayPalette(float p, inout float3 sunCol, inout float3 shadeCol, inout float3 winCol)
{
    float t1 = smoothstep(0.07999999821186065673828125f, 0.2599999904632568359375f, p);
    float t2 = smoothstep(0.2800000011920928955078125f, 0.4799999892711639404296875f, p);
    float t3 = smoothstep(0.540000021457672119140625f, 0.7599999904632568359375f, p);
    float t4 = smoothstep(0.7599999904632568359375f, 0.930000007152557373046875f, p);
    sunCol = lerp(float3(1.2599999904632568359375f, 0.930000007152557373046875f, 0.7400000095367431640625f), float3(0.939999997615814208984375f, 1.0099999904632568359375f, 1.08000004291534423828125f), t1.xxx);
    sunCol = lerp(sunCol, float3(1.019999980926513671875f, 1.0099999904632568359375f, 0.959999978542327880859375f), t2.xxx);
    sunCol = lerp(sunCol, float3(1.13999998569488525390625f, 1.0f, 0.810000002384185791015625f), t3.xxx);
    sunCol = lerp(sunCol, float3(1.2999999523162841796875f, 0.88999998569488525390625f, 0.560000002384185791015625f), t4.xxx);
    shadeCol = lerp(float3(0.75f, 0.85000002384185791015625f, 1.25f), float3(0.800000011920928955078125f, 0.939999997615814208984375f, 1.2200000286102294921875f), t1.xxx);
    shadeCol = lerp(shadeCol, float3(0.839999973773956298828125f, 0.939999997615814208984375f, 1.17999994754791259765625f), t2.xxx);
    shadeCol = lerp(shadeCol, float3(0.790000021457672119140625f, 0.88999998569488525390625f, 1.21000003814697265625f), t3.xxx);
    shadeCol = lerp(shadeCol, float3(0.7200000286102294921875f, 0.800000011920928955078125f, 1.2599999904632568359375f), t4.xxx);
    winCol = lerp(float3(1.17999994754791259765625f, 0.819999992847442626953125f, 0.579999983310699462890625f), float3(0.959999978542327880859375f, 0.9900000095367431640625f, 1.03999996185302734375f), t1.xxx);
    winCol = lerp(winCol, float3(1.019999980926513671875f, 0.9700000286102294921875f, 0.87999999523162841796875f), t2.xxx);
    winCol = lerp(winCol, float3(1.10000002384185791015625f, 0.87999999523162841796875f, 0.60000002384185791015625f), t3.xxx);
    winCol = lerp(winCol, float3(1.2000000476837158203125f, 0.699999988079071044921875f, 0.36000001430511474609375f), t4.xxx);
}

float3 multiBounceAO(float ao, float3 alb)
{
    float3 a = (alb * 2.040400028228759765625f) - 0.3323999941349029541015625f.xxx;
    float3 b = (alb * (-4.79510021209716796875f)) + 0.6417000293731689453125f.xxx;
    float3 c = (alb * 2.755199909210205078125f) + 0.69029998779296875f.xxx;
    return max(ao.xxx, ((((a * ao) + b) * ao) + c) * ao);
}

float3 sampleStoryBounce(float2 lotXY, int levelRow, int stories, float2 camLotSz, int2 bSize)
{
    if (((bSize.x <= 1) || (levelRow < 0)) || (levelRow >= stories))
    {
        return 0.0f.xxx;
    }
    int cols = min(stories, 4);
    int rows = max(1, ((stories + 3) / 4));
    float sliceW = float(bSize.x) / float(cols);
    float sliceH = float(bSize.y) / float(rows);
    int colIdx = levelRow & 3;
    int rowIdx = levelRow >> 2;
    float2 localPx = clamp((lotXY / camLotSz) * float2(sliceW, sliceH), 0.5f.xx, float2(sliceW - 0.5f, sliceH - 0.5f));
    float2 uv = (float2(float(colIdx) * sliceW, float(rowIdx) * sliceH) + localPx) / float2(bSize);
    float4 tap = bounceMap.SampleLevel(_bounceMap_sampler, uv, 0.0f);
    float3 _9900;
    if (tap.w > 0.0199999995529651641845703125f)
    {
        _9900 = tap.xyz / max(tap.w, 0.0500000007450580596923828125f).xxx;
    }
    else
    {
        _9900 = 0.0f.xxx;
    }
    return _9900;
}

float3 gatherRoomBounceGI(float3 here, float2 horizN, float2 nLotXY, float isVertical, float onFlatFloor, float onDynamicSim, int storiesCount)
{
    uint _9917_dummy_parameter;
    int2 bSize = int2(spvTextureSize(bounceMap, uint(0), _9917_dummy_parameter));
    bool _9920 = bSize.x <= 1;
    bool _9928;
    if (!_9920)
    {
        _9928 = ambient_skyExtra.w <= 0.001000000047497451305389404296875f;
    }
    else
    {
        _9928 = _9920;
    }
    if (_9928)
    {
        return 0.0f.xxx;
    }
    int orient = int(ambient_clouds.z + 0.5f);
    float2 _9941;
    if ((orient & 1) == 0)
    {
        _9941 = ambient_drift.zw;
    }
    else
    {
        _9941 = ambient_drift.wz;
    }
    float2 camLotSz = max(_9941, 1.0f.xx);
    bool2 _9958 = (length(horizN) > 0.1500000059604644775390625f).xx;
    float2 surfFwd = normalize(lerp(0.707106769084930419921875f.xx, float2(_9958.x ? horizN.x : 0.707106769084930419921875f.xx.x, _9958.y ? horizN.y : 0.707106769084930419921875f.xx.y), isVertical.xx));
    float frontPush = lerp(0.300000011920928955078125f, 0.0f, max(onFlatFloor, onDynamicSim));
    float2 probeXY = here.xy + (surfFwd * frontPush);
    float2 atHere = probeXY + ambient_frame.w.xx;
    int2 cellHere = int2(floor(atHere));
    int2 param = cellHere;
    int param_1 = 0;
    int4 data = indoorCell(param, param_1);
    int param_2 = data.y;
    int param_3 = 0;
    float param_4 = here.z;
    float base = floorHeight(param_2, param_3, param_4);
    int levelRow = clamp(int(floor(((here.z - base) + 0.180000007152557373046875f) / 2.9500000476837158203125f)), 0, storiesCount - 1);
    int4 param_5 = data;
    bool clearFloor = structureDistance(param_5) >= 3;
    if (levelRow > 0)
    {
        int2 param_6 = cellHere;
        int param_7 = levelRow;
        data = indoorCell(param_6, param_7);
    }
    int4 param_8 = data;
    float2 param_9 = atHere - float2(cellHere);
    int roomHere = cellRoom(param_8, param_9);
    float2 tang = float2(-surfFwd.y, surfFwd.x);
    float2 off0;
    float2 off1;
    float2 off2;
    float2 off3;
    float2 off4;
    float w0;
    float4 w14;
    if (((onFlatFloor < 0.5f) && (onDynamicSim < 0.5f)) && (isVertical > 0.3499999940395355224609375f))
    {
        off0 = surfFwd * 0.3499999940395355224609375f;
        off1 = (surfFwd * 0.920000016689300537109375f) + (tang * 0.519999980926513671875f);
        off2 = (surfFwd * 0.920000016689300537109375f) - (tang * 0.519999980926513671875f);
        off3 = (surfFwd * 1.62000000476837158203125f) + (tang * 0.819999992847442626953125f);
        off4 = (surfFwd * 1.62000000476837158203125f) - (tang * 0.819999992847442626953125f);
        w0 = 0.2800000011920928955078125f;
        w14 = float4(0.2199999988079071044921875f, 0.2199999988079071044921875f, 0.14000000059604644775390625f, 0.14000000059604644775390625f);
    }
    else
    {
        if (onFlatFloor > 0.5f)
        {
            off0 = 0.0f.xx;
            off1 = float2(0.85000002384185791015625f, 0.3499999940395355224609375f);
            off2 = float2(-0.85000002384185791015625f, -0.3499999940395355224609375f);
            off3 = float2(-0.3499999940395355224609375f, 0.85000002384185791015625f);
            off4 = float2(0.3499999940395355224609375f, -0.85000002384185791015625f);
            w0 = 0.23999999463558197021484375f;
            w14 = 0.189999997615814208984375f.xxxx;
        }
        else
        {
            off0 = surfFwd * 0.2800000011920928955078125f;
            off1 = (surfFwd * 0.87999999523162841796875f) + (tang * 0.4799999892711639404296875f);
            off2 = (surfFwd * 0.87999999523162841796875f) - (tang * 0.4799999892711639404296875f);
            off3 = ((-surfFwd) * 0.550000011920928955078125f) + (tang * 0.550000011920928955078125f);
            off4 = ((-surfFwd) * 0.550000011920928955078125f) - (tang * 0.550000011920928955078125f);
            w0 = 0.300000011920928955078125f;
            w14 = float4(0.2199999988079071044921875f, 0.2199999988079071044921875f, 0.12999999523162841796875f, 0.12999999523162841796875f);
        }
    }
    float3 acc = 0.0f.xxx;
    float wSum = 0.0f;
    float2 _10135;
    float2 _10142;
    float2 _10149;
    float _10166;
    float _10173;
    float _10181;
    float _10189;
    for (int k = 0; k < 5; k++)
    {
        if (k == 0)
        {
            _10135 = off0;
        }
        else
        {
            if (k == 1)
            {
                _10142 = off1;
            }
            else
            {
                if (k == 2)
                {
                    _10149 = off2;
                }
                else
                {
                    bool2 _10158 = (k == 3).xx;
                    _10149 = float2(_10158.x ? off3.x : off4.x, _10158.y ? off3.y : off4.y);
                }
                _10142 = _10149;
            }
            _10135 = _10142;
        }
        float2 offK = _10135;
        if (k == 0)
        {
            _10166 = w0;
        }
        else
        {
            if (k == 1)
            {
                _10173 = w14.x;
            }
            else
            {
                if (k == 2)
                {
                    _10181 = w14.y;
                }
                else
                {
                    if (k == 3)
                    {
                        _10189 = w14.z;
                    }
                    else
                    {
                        _10189 = w14.w;
                    }
                    _10181 = _10189;
                }
                _10173 = _10181;
            }
            _10166 = _10173;
        }
        float wK = _10166;
        float2 qXY = probeXY + offK;
        bool _10207 = any(bool2(qXY.x < 0.0f.xx.x, qXY.y < 0.0f.xx.y));
        bool _10215;
        if (!_10207)
        {
            _10215 = any(bool2(qXY.x >= camLotSz.x, qXY.y >= camLotSz.y));
        }
        else
        {
            _10215 = _10207;
        }
        if (_10215)
        {
            continue;
        }
        float2 qAt = qXY + ambient_frame.w.xx;
        int2 qCell = int2(floor(qAt));
        bool _10230 = !clearFloor;
        bool _10245;
        if (_10230)
        {
            int2 param_10 = qCell;
            int param_11 = levelRow;
            float2 param_12 = qAt - float2(qCell);
            _10245 = effectiveRoomAt(param_10, param_11, param_12) != roomHere;
        }
        else
        {
            _10245 = _10230;
        }
        if (_10245)
        {
            continue;
        }
        float2 param_13 = qXY;
        int param_14 = levelRow;
        int param_15 = storiesCount;
        float2 param_16 = camLotSz;
        int2 param_17 = bSize;
        float3 b = sampleStoryBounce(param_13, param_14, param_15, param_16, param_17);
        acc += (b * wK);
        wSum += wK;
    }
    float3 _10273;
    if (wSum > 0.00999999977648258209228515625f)
    {
        _10273 = acc / wSum.xxx;
    }
    else
    {
        _10273 = 0.0f.xxx;
    }
    return _10273;
}

float2 lotSource(float2 camera)
{
    float2 size = ambient_drift.zw;
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2330;
    if (orientation == 1)
    {
        _2330 = float2(camera.y, size.y - camera.x);
    }
    else
    {
        float2 _2344;
        if (orientation == 2)
        {
            _2344 = size - camera;
        }
        else
        {
            float2 _2353;
            if (orientation == 3)
            {
                _2353 = float2(size.x - camera.y, camera.x);
            }
            else
            {
                _2353 = camera;
            }
            _2344 = _2353;
        }
        _2330 = _2344;
    }
    return _2330;
}

bool inCellPart(int part, float2 localU)
{
    if (part == 0)
    {
        return true;
    }
    float2 _2379;
    if (part == 1)
    {
        _2379 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _2385;
        if (part == 2)
        {
            _2385 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _2391 = (part == 3).xx;
            _2385 = float2(_2391.x ? (-1.0f).xx.x : 1.0f.xx.x, _2391.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _2379 = _2385;
    }
    float2 toward = _2379;
    return dot(localU - 0.5f.xx, toward) >= 0.0f;
}

bool pavedGround(float2 here)
{
    float2 param = here;
    float2 lot = lotSource(param);
    bool _5765 = any(bool2(lot.x < 1.0f.xx.x, lot.y < 1.0f.xx.y));
    bool _5777;
    if (!_5765)
    {
        float2 _5774 = ambient_drift.zw - 1.0f.xx;
        _5777 = any(bool2(lot.x >= _5774.x, lot.y >= _5774.y));
    }
    else
    {
        _5777 = _5765;
    }
    if (_5777)
    {
        float margin = ambient_drift.y;
        if (margin <= 0.0f)
        {
            return false;
        }
        int2 at = int2(floor(lot + margin.xx));
        bool _5797 = any(bool2(at.x < int2(0, 0).x, at.y < int2(0, 0).y));
        bool _5808;
        if (!_5797)
        {
            uint _5805_dummy_parameter;
            int2 _5805 = int2(spvTextureSize(seasonalSurface, uint(0), _5805_dummy_parameter));
            _5808 = any(bool2(at.x >= _5805.x, at.y >= _5805.y));
        }
        else
        {
            _5808 = _5797;
        }
        if (_5808)
        {
            return false;
        }
        int bits = int((seasonalSurface.Load(int3(at, 0)).x * 255.0f) + 0.5f);
        bool paved = (bits & 80) != 0;
        bool waterOrSidewalk = (bits & 160) != 0;
        return paved && (!waterOrSidewalk);
    }
    float2 at_1 = here + ambient_frame.w.xx;
    int2 param_1 = int2(floor(at_1));
    int param_2 = 2;
    int param_3 = 0;
    int floorBits = maskCatAt(param_1, param_2, param_3);
    bool _5853 = (floorBits & 176) == 16;
    bool _5863;
    if (_5853)
    {
        int param_4 = floorBits & 7;
        float2 param_5 = frac(at_1);
        _5863 = inCellPart(param_4, param_5);
    }
    else
    {
        _5863 = _5853;
    }
    return _5863;
}

float2 windowSource(float3 glass, int room, int row)
{
    float2 power = 0.0f.xx;
    float2 _5363;
    for (int i = 0; i < 64; i++)
    {
        if (i >= int(ambient_lamp.x))
        {
            break;
        }
        float4 lamp = ambient_lamps[i];
        float2 param = lamp.xy;
        float param_1 = lamp.z;
        bool param_2 = false;
        float2 param_3 = ambient_frame.xy;
        float3 pos = lotPoint(param, param_1, param_2, param_3);
        float2 at = pos.xy + ambient_frame.w.xx;
        int2 cell = int2(floor(at));
        float _distance = length(pos.xy - glass.xy);
        bool _5312 = _distance >= 7.0f;
        bool _5326;
        if (!_5312)
        {
            int2 param_4 = cell;
            int param_5 = row;
            float2 param_6 = frac(at);
            _5326 = effectiveRoomAt(param_4, param_5, param_6) != room;
        }
        else
        {
            _5326 = _5312;
        }
        if (_5326)
        {
            continue;
        }
        int2 param_7 = cell;
        int param_8 = row;
        float param_9 = glass.z - 1.5f;
        float z = pos.z - floorAt(param_7, param_8, param_9);
        if ((z < (-0.0500000007450580596923828125f)) || (z >= 2.9500000476837158203125f))
        {
            continue;
        }
        float hit = abs(lamp.w) * (1.0f - smoothstep(0.5f, 7.0f, _distance));
        if (lamp.w < 0.0f)
        {
            _5363 = float2(0.0f, hit);
        }
        else
        {
            _5363 = float2(hit, 0.0f);
        }
        power += _5363;
    }
    float total = power.x + power.y;
    return float2(1.0f - exp((-2.599999904632568359375f) * total), power.y / max(total, 9.9999997473787516355514526367188e-05f));
}

float windowVisibility(float3 here, float3 glass)
{
    float3 ray = glass - here;
    float span = length(ray.xy);
    if (span <= 0.3499999940395355224609375f)
    {
        return 1.0f;
    }
    float limit = 1.0f - (0.3499999940395355224609375f / span);
    float2 start = (here.xy + ambient_frame.w.xx) * ambient_frame.z;
    float2 delta = ray.xy * ambient_frame.z;
    uint _5647_dummy_parameter;
    float2 invSize = 1.0f.xx / float2(int2(spvTextureSize(heightMap, uint(0), _5647_dummy_parameter)));
    int steps = int(ceil(limit * max(abs(delta.x), abs(delta.y))));
    float blocked = 0.0f;
    for (int i = 0; i < steps; i++)
    {
        float t = (limit * (float(i) + 0.5f)) / float(steps);
        float2 texel = start + (delta * t);
        float4 tops = (0.5f.xxxx - heightMap.GatherRed(_heightMap_sampler, texel * invSize)) * 128.0f;
        float z = (here.z + (ray.z * t)) + 0.07999999821186065673828125f;
        float penumbra = 0.0599999986588954925537109375f + (0.7200000286102294921875f * t);
        float4 cover = smoothstep((z - penumbra).xxxx, (z + penumbra).xxxx, tops);
        float2 f = frac(texel - 0.5f.xx);
        float sampleCover = lerp(lerp(cover.w, cover.z, f.x), lerp(cover.x, cover.y, f.x), f.y);
        blocked = max(blocked, sampleCover);
        if (blocked > 0.99500000476837158203125f)
        {
            break;
        }
    }
    return 1.0f - blocked;
}

float2 windowGroundLight(float3 here, bool reflectGround, inout float reflection)
{
    reflection = 0.0f;
    float3 reflectedGlass = 0.0f.xxx;
    float2 at = here.xy + ambient_frame.w.xx;
    int2 cell = int2(floor(at));
    int2 param = cell;
    int param_1 = 0;
    float2 param_2 = frac(at);
    if (effectiveRoomAt(param, param_1, param_2) != 0)
    {
        return 0.0f.xx;
    }
    float2 best = 0.0f.xx;
    float3 glass = 0.0f.xxx;
    float2 halfPane = 0.0f.xx;
    uint _5895_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _5895_dummy_parameter));
    int2 param_3 = size;
    int bandH = indoorBandH(param_3);
    int2 param_4 = size;
    int param_5 = bandH;
    int stories = indoorStories(param_4, param_5);
    int2 scan = clamp(cell, int2(0, 0), int2(size.x, bandH) - int2(1, 1));
    int2 param_6 = scan;
    int param_7 = stories;
    int param_8 = size.x;
    int param_9 = bandH;
    int rows = indoorData(param_6, param_7, param_8, param_9).w;
    float2 normal;
    float2 _6060;
    float2 _6066;
    int room;
    float2 _6132;
    while (rows != 0)
    {
        int y = (scan.y + firstbitlow(rows)) - 3;
        rows &= (rows - 1);
        if (abs(y - cell.y) > 3)
        {
            continue;
        }
        int2 param_10 = int2(scan.x, y);
        int param_11 = stories;
        int param_12 = size.x;
        int param_13 = bandH;
        int columns = indoorData(param_10, param_11, param_12, param_13).z;
        while (columns != 0)
        {
            int x = (scan.x + firstbitlow(columns)) - 3;
            columns &= (columns - 1);
            if (abs(x - cell.x) > 3)
            {
                continue;
            }
            int2 tile = int2(x, y);
            int2 param_14 = tile;
            int param_15 = 4;
            int param_16 = 0;
            int edges = maskCatAt(param_14, param_15, param_16) & 192;
            int2 param_17 = tile;
            int param_18 = 0;
            int param_19 = size.x;
            int param_20 = bandH;
            int4 data = indoorData(param_17, param_18, param_19, param_20);
            int code = data.x;
            for (int axis = 0; axis < 3; axis++)
            {
                float2 center = float2(tile) + 0.5f.xx;
                if (axis == 2)
                {
                    if (((code & 1) == 0) || (code < 2))
                    {
                        continue;
                    }
                    int part = data.z & 7;
                    if (part == 0)
                    {
                        continue;
                    }
                    if (part == 1)
                    {
                        _6060 = float2(-1.0f, 1.0f);
                    }
                    else
                    {
                        if (part == 2)
                        {
                            _6066 = float2(1.0f, -1.0f);
                        }
                        else
                        {
                            bool2 _6072 = (part == 3).xx;
                            _6066 = float2(_6072.x ? 1.0f.xx.x : (-1.0f).xx.x, _6072.y ? 1.0f.xx.y : (-1.0f).xx.y);
                        }
                        _6060 = _6066;
                    }
                    normal = _6060 * 0.707107007503509521484375f;
                    room = code >> 1;
                }
                else
                {
                    if ((edges & ((axis == 0) ? 64 : 128)) == 0)
                    {
                        continue;
                    }
                    bool2 _6093 = (axis == 0).xx;
                    float2 stepDir = float2(_6093.x ? float2(1.0f, 0.0f).x : float2(0.0f, 1.0f).x, _6093.y ? float2(1.0f, 0.0f).y : float2(0.0f, 1.0f).y);
                    center -= (stepDir * 0.5f);
                    int4 param_21 = data;
                    float2 param_22 = 0.5f.xx - (stepDir * 0.4900000095367431640625f);
                    int a = cellRoom(param_21, param_22);
                    int2 param_23 = tile - int2(stepDir);
                    int param_24 = 0;
                    float2 param_25 = 0.5f.xx + (stepDir * 0.4900000095367431640625f);
                    int b = effectiveRoomAt(param_23, param_24, param_25);
                    if ((a == 0) == (b == 0))
                    {
                        continue;
                    }
                    if (a == 0)
                    {
                        _6132 = stepDir;
                    }
                    else
                    {
                        _6132 = -stepDir;
                    }
                    normal = _6132;
                    room = max(a, b);
                }
                float depth = dot(at - center, normal);
                float side = abs(dot(at - center, float2(-normal.y, normal.x)));
                float width = (axis == 2) ? 0.540000021457672119140625f : 0.4000000059604644775390625f;
                int2 inner = int2(floor(center - (normal * 0.25f)));
                int2 param_26 = inner;
                int param_27 = 0;
                float param_28 = ambient_contact.w + 0.0f;
                float base = floorAt(param_26, param_27, param_28);
                float mirror = 0.0f;
                float travel = 0.0f;
                if ((depth <= 0.0f) || (depth >= 3.0f))
                {
                    continue;
                }
                float weight = smoothstep(0.07999999821186065673828125f, 0.85000002384185791015625f, depth) * (1.0f - smoothstep(0.60000002384185791015625f, 3.0f, depth));
                weight *= (1.0f - smoothstep(width - 0.1599999964237213134765625f, (width + 0.119999997317790985107421875f) + (depth * 0.37999999523162841796875f), side));
                float facing = normal.x + normal.y;
                if (reflectGround && (facing > 0.5f))
                {
                    travel = depth / facing;
                    float h = (here.z + (0.800000011920928955078125f * travel)) - base;
                    float u = abs(dot((at - travel.xx) - center, float2(-normal.y, normal.x)));
                    float blur = 0.180000007152557373046875f + (0.100000001490116119384765625f * travel);
                    mirror = (((1.0f - smoothstep(width - blur, width + blur, u)) * smoothstep(0.430000007152557373046875f, 0.9700000286102294921875f, h)) * (1.0f - smoothstep(1.87000000476837158203125f, 2.4300000667572021484375f, h))) * (1.0f - smoothstep(2.400000095367431640625f, 3.0f, depth));
                }
                bool _6283 = weight <= best.x;
                bool _6289;
                if (_6283)
                {
                    _6289 = mirror <= reflection;
                }
                else
                {
                    _6289 = _6283;
                }
                if (_6289)
                {
                    continue;
                }
                float3 candidate = float3(center - ambient_frame.w.xx, base + 1.5f);
                float3 param_29 = candidate;
                int param_30 = room;
                int param_31 = 0;
                float2 source = windowSource(param_29, param_30, param_31);
                if ((mirror * source.x) > reflection)
                {
                    reflection = mirror * source.x;
                    reflectedGlass = here + float3(-travel, -travel, 0.800000011920928955078125f * travel);
                }
                if ((weight * source.x) > best.x)
                {
                    best = float2(weight * source.x, source.y);
                    glass = candidate;
                    halfPane = float2(-normal.y, normal.x) * (0.699999988079071044921875f * width);
                }
            }
        }
    }
    if (reflection > 0.0f)
    {
        float3 param_32 = here;
        float3 param_33 = reflectedGlass;
        reflection *= windowVisibility(param_32, param_33);
    }
    if (best.x <= 0.0f)
    {
        return best;
    }
    float3 offset = float3(halfPane, 0.0f);
    float3 param_34 = here;
    float3 param_35 = glass;
    float3 param_36 = here;
    float3 param_37 = glass - offset;
    float3 param_38 = here;
    float3 param_39 = glass + offset;
    best.x *= ((0.5f * windowVisibility(param_34, param_35)) + (0.25f * (windowVisibility(param_36, param_37) + windowVisibility(param_38, param_39))));
    return best;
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
    bool _1506 = u.x < 0.2199999988079071044921875f;
    bool _1513;
    if (_1506)
    {
        _1513 = (here & 64) != 0;
    }
    else
    {
        _1513 = _1506;
    }
    if (_1513)
    {
        return true;
    }
    bool _1520 = u.y < 0.2199999988079071044921875f;
    bool _1527;
    if (_1520)
    {
        _1527 = (here & 128) != 0;
    }
    else
    {
        _1527 = _1520;
    }
    if (_1527)
    {
        return true;
    }
    bool _1534 = u.x > 0.7799999713897705078125f;
    bool _1553;
    if (_1534)
    {
        int2 param_6 = at + int2(1, 0);
        int param_7 = 4;
        int param_8 = row;
        int2 param_9 = size;
        int param_10 = bandH;
        int param_11 = stories;
        _1553 = (maskCatFast(param_6, param_7, param_8, param_9, param_10, param_11) & 64) != 0;
    }
    else
    {
        _1553 = _1534;
    }
    if (_1553)
    {
        return true;
    }
    bool _1559 = u.y > 0.7799999713897705078125f;
    bool _1578;
    if (_1559)
    {
        int2 param_12 = at + int2(0, 1);
        int param_13 = 4;
        int param_14 = row;
        int2 param_15 = size;
        int param_16 = bandH;
        int param_17 = stories;
        _1578 = (maskCatFast(param_12, param_13, param_14, param_15, param_16, param_17) & 128) != 0;
    }
    else
    {
        _1578 = _1559;
    }
    if (_1578)
    {
        return true;
    }
    bool _1588 = abs(u.x - u.y) >= 0.2199999988079071044921875f;
    bool _1599;
    if (_1588)
    {
        _1599 = abs((u.x + u.y) - 1.0f) >= 0.2199999988079071044921875f;
    }
    else
    {
        _1599 = _1588;
    }
    if (_1599)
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

float paneEdge(int2 pixel, int2 limit, float depth, float reach)
{
    int2 dx = int2(max(1, int(round(reach))), 0);
    int2 dy = int2(0, max(1, int(round(1.35000002384185791015625f * reach))));
    float left = depthMap.Load(int3(max((pixel - dx), int2(0, 0)), 0)).x;
    float right = depthMap.Load(int3(min((pixel + dx), limit), 0)).x;
    float above = depthMap.Load(int3(max((pixel - dy), int2(0, 0)), 0)).x;
    float below = depthMap.Load(int3(min((pixel + dy), limit), 0)).x;
    float3 gap = smoothstep(0.000600000028498470783233642578125f.xxx, 0.00150000001303851604461669921875f.xxx, float3(max(left, right), above, below) - depth.xxx);
    return max(0.7200000286102294921875f * gap.x, max(gap.y, 0.439999997615814208984375f * gap.z));
}

float windowRim(float3 here, int2 pixel, int2 limit)
{
    float2 at = here.xy + ambient_frame.w.xx;
    int2 cell = int2(floor(at));
    uint _5489_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _5489_dummy_parameter));
    int2 param = cell;
    float param_1 = here.z;
    float param_2 = ambient_contact.w;
    float param_3 = 0.0f;
    int row = storyRowAt(param, param_1, param_2, param_3);
    int2 param_4 = size;
    int2 param_5 = cell;
    float2 param_6 = frac(at);
    int param_7 = row;
    int2 param_8 = size;
    int param_9 = indoorBandH(param_4);
    int param_10 = indoorStories();
    if (!nearWindow(param_5, param_6, param_7, param_8, param_9, param_10))
    {
        return 0.0f;
    }
    float2 inner = at - 0.20000000298023223876953125f.xx;
    float2 outer = at + 0.20000000298023223876953125f.xx;
    int2 param_11 = int2(floor(inner));
    int param_12 = row;
    float2 param_13 = frac(inner);
    int room = effectiveRoomAt(param_11, param_12, param_13);
    bool _5541 = room == 0;
    bool _5556;
    if (!_5541)
    {
        int2 param_14 = int2(floor(outer));
        int param_15 = row;
        float2 param_16 = frac(outer);
        _5556 = effectiveRoomAt(param_14, param_15, param_16) != 0;
    }
    else
    {
        _5556 = _5541;
    }
    if (_5556)
    {
        return 0.0f;
    }
    float depth = depthMap.Load(int3(pixel, 0)).x;
    int2 param_17 = pixel;
    int2 param_18 = limit;
    float param_19 = depth;
    float param_20 = 0.699999988079071044921875f * ambient_view.z;
    int2 param_21 = pixel;
    int2 param_22 = limit;
    float param_23 = depth;
    float param_24 = 1.5f * ambient_view.z;
    float edge = (0.64999997615814208984375f * paneEdge(param_17, param_18, param_19, param_20)) + (0.3499999940395355224609375f * paneEdge(param_21, param_22, param_23, param_24));
    if (edge <= 0.0f)
    {
        return 0.0f;
    }
    float3 param_25 = here;
    int param_26 = room;
    int param_27 = row;
    return edge * windowSource(param_25, param_26, param_27).x;
}

float architecturalExposure(float3 _point)
{
    float2 size = ambient_drift.zw;
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2415;
    if (orientation == 1)
    {
        _2415 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2429;
        if (orientation == 2)
        {
            _2429 = size - _point.xy;
        }
        else
        {
            float2 _2439;
            if (orientation == 3)
            {
                _2439 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2439 = _point.xy;
            }
            _2429 = _2439;
        }
        _2415 = _2429;
    }
    float2 source = _2415;
    bool _2459 = any(bool2(source.x < 0.0f.xx.x, source.y < 0.0f.xx.y));
    bool _2467;
    if (!_2459)
    {
        _2467 = any(bool2(source.x >= size.x, source.y >= size.y));
    }
    else
    {
        _2467 = _2459;
    }
    if (_2467)
    {
        return 1.0f;
    }
    uint _2475_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2475_dummy_parameter));
    bool _2482 = mapSize.y >= (mapSize.x * 2);
    bool _2488;
    if (_2482)
    {
        _2488 = mapSize.x > 1;
    }
    else
    {
        _2488 = _2482;
    }
    bool hasBand1 = _2488;
    int2 _2491;
    if (hasBand1)
    {
        _2491 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2491 = mapSize;
    }
    int2 baseSize = _2491;
    float2 texelsPerTile = float2(baseSize) / max(size, 1.0f.xx);
    int2 at = int2(floor(source * texelsPerTile));
    if (any(bool2(at.x >= baseSize.x, at.y >= baseSize.y)))
    {
        return 1.0f;
    }
    int4 data = int4((overheadMap.Load(int3(at, 0)) * 255.0f) + 0.5f.xxxx);
    if (data.w == 0)
    {
        return 1.0f;
    }
    float base = float(((data.y * 256) + data.z) - 32768) / 256.0f;
    int story = int(floor(((_point.z - base) + 0.100000001490116119384765625f) / 2.9500000476837158203125f));
    if (story < 0)
    {
        return 1.0f;
    }
    if (hasBand1)
    {
        if (story > 15)
        {
            return 1.0f;
        }
        int4 b1 = int4((overheadMap.Load(int3(int2(at.x, at.y + baseSize.y), 0)) * 255.0f) + 0.5f.xxxx);
        int covered16 = b1.x | (b1.y << 8);
        return ((covered16 & (1 << story)) != 0) ? 0.0f : 1.0f;
    }
    if (story > 4)
    {
        return 1.0f;
    }
    return ((data.x & (1 << story)) != 0) ? 0.0f : 1.0f;
}

bool isRainRoofPixel(float2 pixel, float3 p0, float3 here, float3 nSurf)
{
    float2 param = here.xy;
    float param_1 = here.z;
    float roofBase = terrainBaseAt(param, param_1);
    if ((here.z - roofBase) <= 3.0f)
    {
        return false;
    }
    float surfFacing = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
    if (surfFacing <= 0.23999999463558197021484375f)
    {
        return false;
    }
    float3 param_2 = here + float3(0.0f, 0.0f, 0.449999988079071044921875f);
    if (architecturalExposure(param_2) <= 0.5f)
    {
        return false;
    }
    float2 maxPx = ambient_extent.xy - 0.5f.xx;
    float rP = max(2.0f, 6.5f * ambient_view.z);
    float wP = max(0.800000011920928955078125f, 1.5f * ambient_view.z);
    float2 dir;
    for (int i = 0; i < 12; i++)
    {
        if (i < 8)
        {
            float a = float(i) * 0.785398185253143310546875f;
            dir = float2(cos(a), sin(a));
        }
        else
        {
            float sx = ((i == 8) || (i == 9)) ? 0.89442718029022216796875f : (-0.89442718029022216796875f);
            float sy = ((i == 8) || (i == 10)) ? 0.447213590145111083984375f : (-0.447213590145111083984375f);
            dir = float2(sx, sy);
        }
        float2 perp = float2(-dir.y, dir.x);
        float2 pML = clamp((pixel + (dir * (0.5f * rP))) + (perp * (0.5f * wP)), 0.5f.xx, maxPx);
        float2 pMR = clamp((pixel + (dir * (0.5f * rP))) - (perp * (0.5f * wP)), 0.5f.xx, maxPx);
        float2 pT = clamp(pixel + (dir * rP), 0.5f.xx, maxPx);
        float2 pL = clamp((pixel + (dir * rP)) + (perp * wP), 0.5f.xx, maxPx);
        float2 pR = clamp((pixel + (dir * rP)) - (perp * wP), 0.5f.xx, maxPx);
        bool _6628 = length(pT - pixel) < (0.699999988079071044921875f * rP);
        bool _6639;
        if (!_6628)
        {
            _6639 = length(pL - pR) < (0.75f * wP);
        }
        else
        {
            _6639 = _6628;
        }
        if (_6639)
        {
            continue;
        }
        float2 param_3 = pML;
        float4 qML = positionAt(param_3);
        float2 param_4 = pMR;
        float4 qMR = positionAt(param_4);
        float2 param_5 = pT;
        float4 qT = positionAt(param_5);
        float2 param_6 = pL;
        float4 qL = positionAt(param_6);
        float2 param_7 = pR;
        float4 qR = positionAt(param_7);
        bool _6665 = qML.w < 0.25f;
        bool _6676;
        if (_6665)
        {
            _6676 = abs(qML.z - p0.z) < 14.0f;
        }
        else
        {
            _6676 = _6665;
        }
        bool _6682;
        if (_6676)
        {
            _6682 = qMR.w < 0.25f;
        }
        else
        {
            _6682 = _6676;
        }
        bool _6692;
        if (_6682)
        {
            _6692 = abs(qMR.z - p0.z) < 14.0f;
        }
        else
        {
            _6692 = _6682;
        }
        bool _6698;
        if (_6692)
        {
            _6698 = qT.w < 0.25f;
        }
        else
        {
            _6698 = _6692;
        }
        bool _6709;
        if (_6698)
        {
            _6709 = abs(qT.z - p0.z) < 22.0f;
        }
        else
        {
            _6709 = _6698;
        }
        bool _6715;
        if (_6709)
        {
            _6715 = qL.w < 0.25f;
        }
        else
        {
            _6715 = _6709;
        }
        bool _6725;
        if (_6715)
        {
            _6725 = abs(qL.z - p0.z) < 22.0f;
        }
        else
        {
            _6725 = _6715;
        }
        bool _6731;
        if (_6725)
        {
            _6731 = qR.w < 0.25f;
        }
        else
        {
            _6731 = _6725;
        }
        bool _6741;
        if (_6731)
        {
            _6741 = abs(qR.z - p0.z) < 22.0f;
        }
        else
        {
            _6741 = _6731;
        }
        bool _6752;
        if (_6741)
        {
            _6752 = abs(qL.z - qR.z) < 7.5f;
        }
        else
        {
            _6752 = _6741;
        }
        if (_6752)
        {
            float3 cr = cross(qL.xyz - p0, qR.xyz - p0);
            float crLen = length(cr);
            if (crLen > 1.0f)
            {
                float3 nW = cr / crLen.xxx;
                if (nW.z < 0.0f)
                {
                    nW = -nW;
                }
                float wFacing = dot(nW, float3(0.0f, -0.866025388240814208984375f, 0.5f));
                bool _6791 = (wFacing > 0.319999992847442626953125f) && (wFacing < 0.89999997615814208984375f);
                bool _6797;
                if (_6791)
                {
                    _6797 = nW.z > 0.3499999940395355224609375f;
                }
                else
                {
                    _6797 = _6791;
                }
                bool _6804;
                if (_6797)
                {
                    _6804 = abs(nW.x) > 0.1500000059604644775390625f;
                }
                else
                {
                    _6804 = _6797;
                }
                if (_6804)
                {
                    float errML = abs(dot(qML.xyz - p0, nW)) / nW.z;
                    float errMR = abs(dot(qMR.xyz - p0, nW)) / nW.z;
                    float errT = abs(dot(qT.xyz - p0, nW)) / nW.z;
                    if (((errML < 0.550000011920928955078125f) && (errMR < 0.550000011920928955078125f)) && (errT < 0.550000011920928955078125f))
                    {
                        return true;
                    }
                }
            }
        }
    }
    if (surfFacing >= 0.910000026226043701171875f)
    {
        float rF = max(6.0f, 22.0f * ambient_view.z);
        float wF = max(3.0f, 10.0f * ambient_view.z);
        for (int i_1 = 0; i_1 < 8; i_1++)
        {
            float a_1 = float(i_1) * 0.785398185253143310546875f;
            float2 dir_1 = float2(cos(a_1), sin(a_1));
            float2 perp_1 = float2(-dir_1.y, dir_1.x);
            float2 pML_1 = (pixel + (dir_1 * (0.5f * rF))) + (perp_1 * (0.5f * wF));
            float2 pMR_1 = (pixel + (dir_1 * (0.5f * rF))) - (perp_1 * (0.5f * wF));
            float2 pT_1 = pixel + (dir_1 * rF);
            float2 pL_1 = (pixel + (dir_1 * rF)) + (perp_1 * wF);
            float2 pR_1 = (pixel + (dir_1 * rF)) - (perp_1 * wF);
            bool _6945 = any(bool2(pML_1.x < 0.5f.xx.x, pML_1.y < 0.5f.xx.y));
            bool _6953;
            if (!_6945)
            {
                _6953 = any(bool2(pML_1.x > maxPx.x, pML_1.y > maxPx.y));
            }
            else
            {
                _6953 = _6945;
            }
            bool _6960;
            if (!_6953)
            {
                _6960 = any(bool2(pMR_1.x < 0.5f.xx.x, pMR_1.y < 0.5f.xx.y));
            }
            else
            {
                _6960 = _6953;
            }
            bool _6968;
            if (!_6960)
            {
                _6968 = any(bool2(pMR_1.x > maxPx.x, pMR_1.y > maxPx.y));
            }
            else
            {
                _6968 = _6960;
            }
            bool _6975;
            if (!_6968)
            {
                _6975 = any(bool2(pT_1.x < 0.5f.xx.x, pT_1.y < 0.5f.xx.y));
            }
            else
            {
                _6975 = _6968;
            }
            bool _6983;
            if (!_6975)
            {
                _6983 = any(bool2(pT_1.x > maxPx.x, pT_1.y > maxPx.y));
            }
            else
            {
                _6983 = _6975;
            }
            bool _6990;
            if (!_6983)
            {
                _6990 = any(bool2(pL_1.x < 0.5f.xx.x, pL_1.y < 0.5f.xx.y));
            }
            else
            {
                _6990 = _6983;
            }
            bool _6998;
            if (!_6990)
            {
                _6998 = any(bool2(pL_1.x > maxPx.x, pL_1.y > maxPx.y));
            }
            else
            {
                _6998 = _6990;
            }
            bool _7005;
            if (!_6998)
            {
                _7005 = any(bool2(pR_1.x < 0.5f.xx.x, pR_1.y < 0.5f.xx.y));
            }
            else
            {
                _7005 = _6998;
            }
            bool _7013;
            if (!_7005)
            {
                _7013 = any(bool2(pR_1.x > maxPx.x, pR_1.y > maxPx.y));
            }
            else
            {
                _7013 = _7005;
            }
            if (_7013)
            {
                continue;
            }
            float2 param_8 = pML_1;
            float4 qML_1 = positionAt(param_8);
            float2 param_9 = pMR_1;
            float4 qMR_1 = positionAt(param_9);
            float2 param_10 = pT_1;
            float4 qT_1 = positionAt(param_10);
            float2 param_11 = pL_1;
            float4 qL_1 = positionAt(param_11);
            float2 param_12 = pR_1;
            float4 qR_1 = positionAt(param_12);
            bool _7039 = qML_1.w < 0.25f;
            bool _7050;
            if (_7039)
            {
                _7050 = abs(qML_1.z - p0.z) < 28.0f;
            }
            else
            {
                _7050 = _7039;
            }
            bool _7056;
            if (_7050)
            {
                _7056 = qMR_1.w < 0.25f;
            }
            else
            {
                _7056 = _7050;
            }
            bool _7066;
            if (_7056)
            {
                _7066 = abs(qMR_1.z - p0.z) < 28.0f;
            }
            else
            {
                _7066 = _7056;
            }
            bool _7072;
            if (_7066)
            {
                _7072 = qT_1.w < 0.25f;
            }
            else
            {
                _7072 = _7066;
            }
            bool _7083;
            if (_7072)
            {
                _7083 = abs(qT_1.z - p0.z) < 48.0f;
            }
            else
            {
                _7083 = _7072;
            }
            bool _7089;
            if (_7083)
            {
                _7089 = qL_1.w < 0.25f;
            }
            else
            {
                _7089 = _7083;
            }
            bool _7099;
            if (_7089)
            {
                _7099 = abs(qL_1.z - p0.z) < 48.0f;
            }
            else
            {
                _7099 = _7089;
            }
            bool _7105;
            if (_7099)
            {
                _7105 = qR_1.w < 0.25f;
            }
            else
            {
                _7105 = _7099;
            }
            bool _7115;
            if (_7105)
            {
                _7115 = abs(qR_1.z - p0.z) < 48.0f;
            }
            else
            {
                _7115 = _7105;
            }
            bool _7125;
            if (_7115)
            {
                _7125 = abs(qL_1.z - qR_1.z) < 20.0f;
            }
            else
            {
                _7125 = _7115;
            }
            if (_7125)
            {
                float3 cr_1 = cross(qL_1.xyz - p0, qR_1.xyz - p0);
                float crLen_1 = length(cr_1);
                if (crLen_1 > 1.0f)
                {
                    float3 nW_1 = cr_1 / crLen_1.xxx;
                    if (nW_1.z < 0.0f)
                    {
                        nW_1 = -nW_1;
                    }
                    float wFacing_1 = dot(nW_1, float3(0.0f, -0.866025388240814208984375f, 0.5f));
                    bool _7162 = wFacing_1 >= 0.920000016689300537109375f;
                    bool _7168;
                    if (_7162)
                    {
                        _7168 = nW_1.z > 0.3499999940395355224609375f;
                    }
                    else
                    {
                        _7168 = _7162;
                    }
                    if (_7168)
                    {
                        float errML_1 = abs(dot(qML_1.xyz - p0, nW_1)) / nW_1.z;
                        float errMR_1 = abs(dot(qMR_1.xyz - p0, nW_1)) / nW_1.z;
                        float errT_1 = abs(dot(qT_1.xyz - p0, nW_1)) / nW_1.z;
                        if (((errML_1 < 0.800000011920928955078125f) && (errMR_1 < 0.800000011920928955078125f)) && (errT_1 < 0.800000011920928955078125f))
                        {
                            return true;
                        }
                    }
                }
            }
        }
    }
    return false;
}

float hash12(float2 q)
{
    float3 r = frac(q.xyx * 0.103100001811981201171875f);
    r += dot(r, r.yzx + 33.3300018310546875f.xxx).xxx;
    return frac((r.x + r.y) * r.z);
}

float smoothNoise(float2 q)
{
    float2 i = floor(q);
    float2 f = frac(q);
    f = ((f * f) * f) * ((f * ((f * 6.0f) - 15.0f.xx)) + 10.0f.xx);
    float2 param = i;
    float2 param_1 = i + float2(1.0f, 0.0f);
    float2 param_2 = i + float2(0.0f, 1.0f);
    float2 param_3 = i + 1.0f.xx;
    return lerp(lerp(hash12(param), hash12(param_1), f.x), lerp(hash12(param_2), hash12(param_3), f.x), f.y);
}

float3 wetWindowLight(float2 here, float3 albedo, float reflection)
{
    float2 wave = float2(here.x - here.y, here.x + here.y);
    float2 param = wave * float2(2.400000095367431640625f, 6.0f);
    float2 param_1 = wave * float2(1.10000002384185791015625f, 2.7000000476837158203125f);
    float sheen = (0.36000001430511474609375f + (0.839999973773956298828125f * smoothNoise(param))) + (0.319999992847442626953125f * smoothNoise(param_1));
    return (float3(0.185000002384185791015625f, 0.100000001490116119384765625f, 0.04500000178813934326171875f) * (reflection * sheen)) / max(albedo, 0.07999999821186065673828125f.xxx);
}

float3 outdoorAir(float3 light, float3 albedo, float3 here, float height, float sun, float amount)
{
    float season = ambient_drift.x;
    float day = 1.0f - ambient_weather.w;
    float3 grade = 1.0f.xxx;
    float3 mist = float3(0.589999973773956298828125f, 0.680000007152557373046875f, 0.7799999713897705078125f);
    if (season >= 0.0f)
    {
        if (season < 0.5f)
        {
            grade = float3(1.0099999904632568359375f, 1.059999942779541015625f, 1.0299999713897705078125f);
            mist = float3(0.660000026226043701171875f, 0.769999980926513671875f, 0.7200000286102294921875f);
        }
        else
        {
            if (season < 1.5f)
            {
                grade = lerp(float3(0.980000019073486328125f, 1.0f, 1.059999942779541015625f), float3(1.07000005245208740234375f, 1.019999980926513671875f, 0.959999978542327880859375f), sun.xxx);
            }
            else
            {
                if (season < 2.5f)
                {
                    grade = float3(1.12000000476837158203125f, 1.0099999904632568359375f, 0.89999997615814208984375f);
                    mist = float3(0.85000002384185791015625f, 0.689999997615814208984375f, 0.5299999713897705078125f);
                }
                else
                {
                    grade = float3(0.939999997615814208984375f, 1.0f, 1.09000003337860107421875f);
                    mist = float3(0.62000000476837158203125f, 0.7400000095367431640625f, 0.89999997615814208984375f);
                }
            }
        }
    }
    float dawn = 1.0f - smoothstep(0.039999999105930328369140625f, 0.300000011920928955078125f, ambient_tone.w);
    float damp = max(ambient_weather.x, ambient_weather.y);
    float density = (((0.02500000037252902984619140625f * dawn) * day) + (0.01899999938905239105224609375f * damp)) + (0.0040000001899898052215576171875f * ambient_clouds.x);
    float3 graded = light * lerp(1.0f.xxx, grade, day.xxx);
    if (density > 9.9999997473787516355514526367188e-05f)
    {
        float2 param = here.xy;
        float2 source = lotSource(param);
        float2 param_1 = source * 0.14000000059604644775390625f;
        float veil = (density * (0.319999992847442626953125f + (0.680000007152557373046875f * smoothNoise(param_1)))) * (1.0f - smoothstep(0.0f, 3.2000000476837158203125f, height));
        mist = lerp(float3(0.064999997615814208984375f, 0.085000000894069671630859375f, 0.12999999523162841796875f), mist, day.xxx);
        graded = lerp(graded, mist / max(albedo, 0.02199999988079071044921875f.xxx), veil.xxx);
    }
    return lerp(light, graded, amount.xxx);
}

float shaftStrength()
{
    return (((((1.12000000476837158203125f * ambient_clouds.y) * smoothstep(0.100000001490116119384765625f, 0.449999988079071044921875f, ambient_contact.z)) * (1.0f - smoothstep(0.25f, 0.85000002384185791015625f, ambient_clouds.x))) * (1.0f - smoothstep(0.0500000007450580596923828125f, 0.5f, ambient_weather.x))) * (1.0f - smoothstep(0.25f, 0.819999992847442626953125f, ambient_weather.w))) * smoothstep(0.3499999940395355224609375f, 0.85000002384185791015625f, ambient_view.z);
}

float2 shadowProjection()
{
    float2 slope = ambient_sunLot.xy / max(ambient_sunLot.z, 0.180000007152557373046875f).xx;
    return float2(32.0f * (slope.x - slope.y), (16.0f * (slope.x + slope.y)) - 40.0f) * (ambient_view.z / ambient_extent.w);
}

float windowShaft(float3 here, float floorZ, int row)
{
    float z = max(here.z - floorZ, 0.0f);
    float span = 2.25f - z;
    if (span < 0.07999999821186065673828125f)
    {
        return 0.0f;
    }
    float2 projection = shadowProjection();
    float2 start = gl_FragCoord.xy - (projection * z);
    uint _5004_dummy_parameter;
    float2 size = float2(int2(spvTextureSize(sunShadowMap, uint(0), _5004_dummy_parameter)));
    float2 at = here.xy + ambient_frame.w.xx;
    int2 param = int2(floor(at));
    int param_1 = row;
    float2 param_2 = frac(at);
    int room = effectiveRoomAt(param, param_1, param_2);
    if (room == 0)
    {
        return 0.0f;
    }
    float sum = 0.0f;
    for (int i = 0; i < 12; i++)
    {
        float rise = (float(i) + 0.5f) * (span / 12.0f);
        float2 _point = at + (1.25f * rise).xx;
        int2 param_3 = int2(floor(_point));
        int param_4 = row;
        float2 param_5 = frac(_point);
        if (effectiveRoomAt(param_3, param_4, param_5) != room)
        {
            break;
        }
        float2 tap = start - (projection * rise);
        bool _5076 = any(bool2(tap.x < 0.5f.xx.x, tap.y < 0.5f.xx.y));
        bool _5086;
        if (!_5076)
        {
            float2 _5083 = size - 0.5f.xx;
            _5086 = any(bool2(tap.x > _5083.x, tap.y > _5083.y));
        }
        else
        {
            _5086 = _5076;
        }
        if (_5086)
        {
            break;
        }
        float window = sunShadowMap.SampleLevel(_sunShadowMap_sampler, tap / size, 0.0f).y;
        sum += (window * (1.0f - smoothstep(1.4500000476837158203125f, 2.25f, rise + z)));
    }
    return min(1.0f, sum * (span / 9.0f));
}

void frag_main()
{
    float _10288;
    if (ambient_extent.w > 0.5f)
    {
        _10288 = ambient_extent.w;
    }
    else
    {
        _10288 = 1.0f;
    }
    float ambScale = _10288;
    float2 param = floor(gl_FragCoord.xy);
    float param_1 = ambScale;
    float2 rawPx = termPixel(param, param_1);
    bool _10309 = rawPx.x >= (ambient_extent.x + ambScale);
    bool _10320;
    if (!_10309)
    {
        _10320 = rawPx.y >= (ambient_extent.y + ambScale);
    }
    else
    {
        _10320 = _10309;
    }
    if (_10320)
    {
        noSurface();
        return;
    }
    int2 limitPx = max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0));
    int2 fullPx = clamp(int2(floor(rawPx)), int2(0, 0), limitPx);
    float2 pixel = float2(fullPx) + 0.5f.xx;
    float2 param_2 = pixel;
    float4 centre = positionAt(param_2);
    if (centre.w > 0.75f)
    {
        noSurface();
        return;
    }
    float scale = ambient_view.z;
    bool _10361 = ambient_drift.y <= 0.0f;
    bool _10369;
    if (_10361)
    {
        uint _10366_dummy_parameter;
        _10369 = int2(spvTextureSize(seasonalSurface, uint(0), _10366_dummy_parameter)).x > 1;
    }
    else
    {
        _10369 = _10361;
    }
    float4 _10370;
    if (_10369)
    {
        _10370 = seasonalSurface.Load(int3(fullPx, 0));
    }
    else
    {
        _10370 = 0.0f.xxxx;
    }
    float4 lift = _10370;
    bool onSnow = lift.z > 0.5f;
    float4 built = builtSurfaceMap.Load(int3(fullPx, 0));
    int kind = int((built.w * 4.0f) + 0.5f);
    int2 param_3 = fullPx;
    int2 param_4 = limitPx;
    int param_5 = kind;
    bool param_6 = onSnow;
    float4 param_7 = centre;
    float _10407 = receiverDepth(param_3, param_4, param_5, param_6, param_7);
    centre = param_7;
    float closedCentreDepth = _10407;
    int builtKind = ((centre.w < 0.25f) && (!onSnow)) ? kind : 0;
    float3 p = centre.xyz;
    float3 pSmooth = p;
    bool hasVertGrad = true;
    bool _10427 = centre.w < 0.25f;
    bool _10436;
    if (_10427)
    {
        uint _10433_dummy_parameter;
        _10436 = int2(spvTextureSize(simMaskMap, uint(0), _10433_dummy_parameter)).x > 1;
    }
    else
    {
        _10436 = _10427;
    }
    float4 _10437;
    if (_10436)
    {
        _10437 = simMaskMap.Load(int3(fullPx, 0));
    }
    else
    {
        _10437 = 0.0f.xxxx;
    }
    float4 sim = _10437;
    float onAvatarMask = sim.x;
    float3 nSurf;
    float3 normal;
    float gradJump;
    if (onAvatarMask > 0.5f)
    {
        float3 n = (sim.yzw * 2.0f) - 1.0f.xxx;
        nSurf = normalize(((float3(0.0f, -0.866025388240814208984375f, 0.5f) * n.z) + (float3(0.0f, 0.5f, 0.866025388240814208984375f) * ((n.x + n.y) * 0.707106769084930419921875f))) + float3((n.x - n.y) * 0.707106769084930419921875f, 0.0f, 0.0f));
        normal = nSurf;
        gradJump = 0.0f;
    }
    else
    {
        if (builtKind == 1)
        {
            nSurf = float3(0.0f, -0.866025388240814208984375f, 0.5f);
            float3 param_8 = nSurf;
            normal = wrappedNormal(param_8);
            gradJump = 0.0f;
        }
        else
        {
            bool isSprite = centre.w < 0.25f;
            float _10500;
            if (isSprite)
            {
                _10500 = clamp(2.599999904632568359375f * scale, max(2.599999904632568359375f, ambScale * 1.35000002384185791015625f), max(5.5f, 2.599999904632568359375f * scale));
            }
            else
            {
                _10500 = clamp(1.75f * scale, max(1.75f, ambScale), max(4.0f, 1.75f * scale));
            }
            float _step = _10500;
            float maxCont = max(3.5f, (1.35000002384185791015625f * _step) / max(scale, 0.25f));
            float2 param_9 = pixel - float2(_step, 0.0f);
            float4 leftP = positionAt(param_9);
            float2 param_10 = pixel + float2(_step, 0.0f);
            float4 rightP = positionAt(param_10);
            float2 param_11 = pixel - float2(0.0f, _step);
            float4 upP = positionAt(param_11);
            float2 param_12 = pixel + float2(0.0f, _step);
            float4 downP = positionAt(param_12);
            float3 left = leftP.xyz;
            float3 right = rightP.xyz;
            float3 up = upP.xyz;
            float3 down = downP.xyz;
            bool _10575 = leftP.w < 0.75f;
            bool _10583;
            if (_10575)
            {
                _10583 = (leftP.w < 0.25f) == isSprite;
            }
            else
            {
                _10583 = _10575;
            }
            bool _10594;
            if (_10583)
            {
                _10594 = abs(p.z - left.z) < maxCont;
            }
            else
            {
                _10594 = _10583;
            }
            bool lOk = _10594;
            bool _10598 = rightP.w < 0.75f;
            bool _10606;
            if (_10598)
            {
                _10606 = (rightP.w < 0.25f) == isSprite;
            }
            else
            {
                _10606 = _10598;
            }
            bool _10617;
            if (_10606)
            {
                _10617 = abs(right.z - p.z) < maxCont;
            }
            else
            {
                _10617 = _10606;
            }
            bool rOk = _10617;
            bool _10621 = upP.w < 0.75f;
            bool _10629;
            if (_10621)
            {
                _10629 = (upP.w < 0.25f) == isSprite;
            }
            else
            {
                _10629 = _10621;
            }
            bool _10640;
            if (_10629)
            {
                _10640 = abs(p.z - up.z) < maxCont;
            }
            else
            {
                _10640 = _10629;
            }
            bool uOk = _10640;
            bool _10644 = downP.w < 0.75f;
            bool _10652;
            if (_10644)
            {
                _10652 = (downP.w < 0.25f) == isSprite;
            }
            else
            {
                _10652 = _10644;
            }
            bool _10663;
            if (_10652)
            {
                _10663 = abs(down.z - p.z) < maxCont;
            }
            else
            {
                _10663 = _10652;
            }
            bool dOk = _10663;
            float creaseTol = max(2.2000000476837158203125f, (0.550000011920928955078125f * _step) / max(scale, 0.25f));
            float dLx = p.z - left.z;
            float dRx = right.z - p.z;
            float dUy = p.z - up.z;
            float dDy = down.z - p.z;
            bool _10699 = lOk && rOk;
            bool _10708;
            if (_10699)
            {
                _10708 = abs(dRx - dLx) < creaseTol;
            }
            else
            {
                _10708 = _10699;
            }
            bool _10715;
            if (_10708)
            {
                _10715 = (dRx * dLx) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _10715 = _10708;
            }
            bool xSmooth = _10715;
            bool _10719 = uOk && dOk;
            bool _10728;
            if (_10719)
            {
                _10728 = abs(dDy - dUy) < creaseTol;
            }
            else
            {
                _10728 = _10719;
            }
            bool _10735;
            if (_10728)
            {
                _10735 = (dDy * dUy) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _10735 = _10728;
            }
            bool ySmooth = _10735;
            float dxSpan = _step;
            float dySpan = _step;
            float3 _10742;
            if (xSmooth)
            {
                _10742 = (right - left) * 0.5f;
            }
            else
            {
                float3 _10751;
                if (lOk)
                {
                    _10751 = p - left;
                }
                else
                {
                    float3 _10759;
                    if (rOk)
                    {
                        _10759 = right - p;
                    }
                    else
                    {
                        _10759 = float3(_step / max(scale, 0.25f), 0.0f, 0.0f);
                    }
                    _10751 = _10759;
                }
                _10742 = _10751;
            }
            float3 dx = _10742;
            float3 _10776;
            if (ySmooth)
            {
                _10776 = (down - up) * 0.5f;
            }
            else
            {
                float3 _10785;
                if (uOk)
                {
                    _10785 = p - up;
                }
                else
                {
                    float3 _10793;
                    if (dOk)
                    {
                        _10793 = down - p;
                    }
                    else
                    {
                        _10793 = float3(0.0f, _step / max(scale, 0.25f), 0.0f);
                    }
                    _10785 = _10793;
                }
                _10776 = _10785;
            }
            float3 dy = _10776;
            float fineStep = max(1.0f, ambScale);
            bool _10815 = (!lOk) && (!rOk);
            bool _10822;
            if (_10815)
            {
                _10822 = _step > (fineStep + 0.5f);
            }
            else
            {
                _10822 = _10815;
            }
            if (_10822)
            {
                float fineMaxCont = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_13 = pixel - float2(fineStep, 0.0f);
                float4 lfP = positionAt(param_13);
                float2 param_14 = pixel + float2(fineStep, 0.0f);
                float4 rfP = positionAt(param_14);
                bool _10850 = lfP.w < 0.75f;
                bool _10858;
                if (_10850)
                {
                    _10858 = (lfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _10858 = _10850;
                }
                bool _10869;
                if (_10858)
                {
                    _10869 = abs(p.z - lfP.z) < fineMaxCont;
                }
                else
                {
                    _10869 = _10858;
                }
                bool lfOk = _10869;
                bool _10873 = rfP.w < 0.75f;
                bool _10881;
                if (_10873)
                {
                    _10881 = (rfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _10881 = _10873;
                }
                bool _10892;
                if (_10881)
                {
                    _10892 = abs(rfP.z - p.z) < fineMaxCont;
                }
                else
                {
                    _10892 = _10881;
                }
                bool rfOk = _10892;
                if (lfOk || rfOk)
                {
                    dxSpan = fineStep;
                    float3 _10902;
                    if (lfOk && rfOk)
                    {
                        _10902 = (rfP.xyz - lfP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _10913;
                        if (lfOk)
                        {
                            _10913 = p - lfP.xyz;
                        }
                        else
                        {
                            _10913 = rfP.xyz - p;
                        }
                        _10902 = _10913;
                    }
                    dx = _10902;
                }
            }
            hasVertGrad = uOk || dOk;
            bool _10934 = (!uOk) && (!dOk);
            bool _10941;
            if (_10934)
            {
                _10941 = _step > (fineStep + 0.5f);
            }
            else
            {
                _10941 = _10934;
            }
            if (_10941)
            {
                float fineMaxCont_1 = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_15 = pixel - float2(0.0f, fineStep);
                float4 ufP = positionAt(param_15);
                float2 param_16 = pixel + float2(0.0f, fineStep);
                float4 dfP = positionAt(param_16);
                bool _10968 = ufP.w < 0.75f;
                bool _10976;
                if (_10968)
                {
                    _10976 = (ufP.w < 0.25f) == isSprite;
                }
                else
                {
                    _10976 = _10968;
                }
                bool _10987;
                if (_10976)
                {
                    _10987 = abs(p.z - ufP.z) < fineMaxCont_1;
                }
                else
                {
                    _10987 = _10976;
                }
                bool ufOk = _10987;
                bool _10991 = dfP.w < 0.75f;
                bool _10999;
                if (_10991)
                {
                    _10999 = (dfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _10999 = _10991;
                }
                bool _11010;
                if (_10999)
                {
                    _11010 = abs(dfP.z - p.z) < fineMaxCont_1;
                }
                else
                {
                    _11010 = _10999;
                }
                bool dfOk = _11010;
                hasVertGrad = ufOk || dfOk;
                if (hasVertGrad)
                {
                    dySpan = fineStep;
                    float3 _11021;
                    if (ufOk && dfOk)
                    {
                        _11021 = (dfP.xyz - ufP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _11032;
                        if (ufOk)
                        {
                            _11032 = p - ufP.xyz;
                        }
                        else
                        {
                            _11032 = dfP.xyz - p;
                        }
                        _11021 = _11032;
                    }
                    dy = _11021;
                }
            }
            if (isSprite)
            {
                float step2 = _step * 2.0f;
                float maxCont2 = max(6.0f, (1.5499999523162841796875f * step2) / max(scale, 0.25f));
                float2 param_17 = pixel - float2(step2, 0.0f);
                float4 l2P = positionAt(param_17);
                float2 param_18 = pixel + float2(step2, 0.0f);
                float4 r2P = positionAt(param_18);
                float2 param_19 = pixel - float2(0.0f, step2);
                float4 u2P = positionAt(param_19);
                float2 param_20 = pixel + float2(0.0f, step2);
                float4 d2P = positionAt(param_20);
                float3 l2 = l2P.xyz;
                float3 r2 = r2P.xyz;
                float3 u2 = u2P.xyz;
                float3 d2 = d2P.xyz;
                bool _11107;
                if (lOk)
                {
                    _11107 = l2P.w < 0.25f;
                }
                else
                {
                    _11107 = lOk;
                }
                bool _11118;
                if (_11107)
                {
                    _11118 = abs(left.z - l2.z) < maxCont;
                }
                else
                {
                    _11118 = _11107;
                }
                bool _11129;
                if (_11118)
                {
                    _11129 = abs(p.z - l2.z) < maxCont2;
                }
                else
                {
                    _11129 = _11118;
                }
                bool _11146;
                if (_11129)
                {
                    _11146 = abs((p.z - left.z) - (left.z - l2.z)) < creaseTol;
                }
                else
                {
                    _11146 = _11129;
                }
                bool l2Ok = _11146;
                bool _11154;
                if (rOk)
                {
                    _11154 = r2P.w < 0.25f;
                }
                else
                {
                    _11154 = rOk;
                }
                bool _11165;
                if (_11154)
                {
                    _11165 = abs(r2.z - right.z) < maxCont;
                }
                else
                {
                    _11165 = _11154;
                }
                bool _11176;
                if (_11165)
                {
                    _11176 = abs(r2.z - p.z) < maxCont2;
                }
                else
                {
                    _11176 = _11165;
                }
                bool _11193;
                if (_11176)
                {
                    _11193 = abs((r2.z - right.z) - (right.z - p.z)) < creaseTol;
                }
                else
                {
                    _11193 = _11176;
                }
                bool r2Ok = _11193;
                bool _11201;
                if (uOk)
                {
                    _11201 = u2P.w < 0.25f;
                }
                else
                {
                    _11201 = uOk;
                }
                bool _11212;
                if (_11201)
                {
                    _11212 = abs(up.z - u2.z) < maxCont;
                }
                else
                {
                    _11212 = _11201;
                }
                bool _11223;
                if (_11212)
                {
                    _11223 = abs(p.z - u2.z) < maxCont2;
                }
                else
                {
                    _11223 = _11212;
                }
                bool _11240;
                if (_11223)
                {
                    _11240 = abs((p.z - up.z) - (up.z - u2.z)) < creaseTol;
                }
                else
                {
                    _11240 = _11223;
                }
                bool u2Ok = _11240;
                bool _11248;
                if (dOk)
                {
                    _11248 = d2P.w < 0.25f;
                }
                else
                {
                    _11248 = dOk;
                }
                bool _11259;
                if (_11248)
                {
                    _11259 = abs(d2.z - down.z) < maxCont;
                }
                else
                {
                    _11259 = _11248;
                }
                bool _11270;
                if (_11259)
                {
                    _11270 = abs(d2.z - p.z) < maxCont2;
                }
                else
                {
                    _11270 = _11259;
                }
                bool _11287;
                if (_11270)
                {
                    _11287 = abs((d2.z - down.z) - (down.z - p.z)) < creaseTol;
                }
                else
                {
                    _11287 = _11270;
                }
                bool d2Ok = _11287;
                if ((xSmooth && l2Ok) && r2Ok)
                {
                    dx = (r2 - l2) * 0.25f;
                }
                else
                {
                    if (((!xSmooth) && lOk) && rOk)
                    {
                        float _11310;
                        if (l2Ok)
                        {
                            _11310 = abs((p.z - left.z) - (left.z - l2.z));
                        }
                        else
                        {
                            _11310 = 10000.0f;
                        }
                        float errL = _11310;
                        float _11330;
                        if (r2Ok)
                        {
                            _11330 = abs((r2.z - right.z) - (right.z - p.z));
                        }
                        else
                        {
                            _11330 = 10000.0f;
                        }
                        float errR = _11330;
                        float3 _11350;
                        if (errR < errL)
                        {
                            float3 _11354;
                            if (r2Ok)
                            {
                                _11354 = (r2 - p) * 0.5f;
                            }
                            else
                            {
                                _11354 = right - p;
                            }
                            _11350 = _11354;
                        }
                        else
                        {
                            float3 _11368;
                            if (l2Ok)
                            {
                                _11368 = (p - l2) * 0.5f;
                            }
                            else
                            {
                                _11368 = p - left;
                            }
                            _11350 = _11368;
                        }
                        dx = _11350;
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
                        float _11403;
                        if (u2Ok)
                        {
                            _11403 = abs((p.z - up.z) - (up.z - u2.z));
                        }
                        else
                        {
                            _11403 = 10000.0f;
                        }
                        float errU = _11403;
                        float _11422;
                        if (d2Ok)
                        {
                            _11422 = abs((d2.z - down.z) - (down.z - p.z));
                        }
                        else
                        {
                            _11422 = 10000.0f;
                        }
                        float errD = _11422;
                        float3 _11442;
                        if (errD < errU)
                        {
                            float3 _11446;
                            if (d2Ok)
                            {
                                _11446 = (d2 - p) * 0.5f;
                            }
                            else
                            {
                                _11446 = down - p;
                            }
                            _11442 = _11446;
                        }
                        else
                        {
                            float3 _11460;
                            if (u2Ok)
                            {
                                _11460 = (p - u2) * 0.5f;
                            }
                            else
                            {
                                _11460 = p - up;
                            }
                            _11442 = _11460;
                        }
                        dy = _11442;
                    }
                }
                float zSum = p.z * 2.0f;
                float zW = 2.0f;
                bool _11485;
                if (lOk)
                {
                    _11485 = xSmooth || (!rOk);
                }
                else
                {
                    _11485 = lOk;
                }
                bool _11495;
                if (_11485)
                {
                    _11495 = abs(left.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _11495 = _11485;
                }
                if (_11495)
                {
                    zSum += left.z;
                    zW += 1.0f;
                }
                bool _11511;
                if (rOk)
                {
                    _11511 = xSmooth || (!lOk);
                }
                else
                {
                    _11511 = rOk;
                }
                bool _11521;
                if (_11511)
                {
                    _11521 = abs(right.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _11521 = _11511;
                }
                if (_11521)
                {
                    zSum += right.z;
                    zW += 1.0f;
                }
                bool _11537;
                if (uOk)
                {
                    _11537 = ySmooth || (!dOk);
                }
                else
                {
                    _11537 = uOk;
                }
                bool _11547;
                if (_11537)
                {
                    _11547 = abs(up.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _11547 = _11537;
                }
                if (_11547)
                {
                    zSum += up.z;
                    zW += 1.0f;
                }
                bool _11563;
                if (dOk)
                {
                    _11563 = ySmooth || (!uOk);
                }
                else
                {
                    _11563 = dOk;
                }
                bool _11573;
                if (_11563)
                {
                    _11573 = abs(down.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _11573 = _11563;
                }
                if (_11573)
                {
                    zSum += down.z;
                    zW += 1.0f;
                }
                bool _11584 = xSmooth && l2Ok;
                bool _11595;
                if (_11584)
                {
                    _11595 = abs(l2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _11595 = _11584;
                }
                if (_11595)
                {
                    zSum += (l2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _11607 = xSmooth && r2Ok;
                bool _11617;
                if (_11607)
                {
                    _11617 = abs(r2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _11617 = _11607;
                }
                if (_11617)
                {
                    zSum += (r2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _11629 = ySmooth && u2Ok;
                bool _11639;
                if (_11629)
                {
                    _11639 = abs(u2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _11639 = _11629;
                }
                if (_11639)
                {
                    zSum += (u2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _11651 = ySmooth && d2Ok;
                bool _11661;
                if (_11651)
                {
                    _11661 = abs(d2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _11661 = _11651;
                }
                if (_11661)
                {
                    zSum += (d2.z * 0.5f);
                    zW += 0.5f;
                }
                pSmooth.z = zSum / zW;
            }
            float3 rawCross = cross(dy, dx);
            float rawLen = length(rawCross);
            float3 _11686;
            if (rawLen > 9.9999997473787516355514526367188e-06f)
            {
                _11686 = rawCross / rawLen.xxx;
            }
            else
            {
                _11686 = float3(0.0f, 0.0f, 1.0f);
            }
            float3 n_1 = _11686;
            if (n_1.z < 0.0f)
            {
                n_1 = -n_1;
            }
            nSurf = n_1;
            gradJump = max(abs(dx.z) / max(dxSpan / scale, 0.5f), abs(dy.z) / max(dySpan / scale, 0.5f));
            float3 _11723;
            if (centre.w > 0.25f)
            {
                _11723 = n_1;
            }
            else
            {
                float3 param_21 = n_1;
                _11723 = wrappedNormal(param_21);
            }
            normal = _11723;
        }
    }
    uint _11735_dummy_parameter;
    int2 vSize = int2(spvTextureSize(voxelMap, uint(0), _11735_dummy_parameter));
    bool hasVoxels = vSize.x > 1;
    int _11742;
    if (hasVoxels)
    {
        int2 param_22 = vSize;
        _11742 = voxelAoRows(param_22);
    }
    else
    {
        _11742 = 1;
    }
    int vAoRows = _11742;
    int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
    float vTopMarginHalf = float(64 + (256 * vAoRows));
    int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
    float2 lotSz = max(ambient_drift.zw, 1.0f.xx);
    float occlusion = 1.0f;
    float3 bentNormal = normal;
    bool hasObjectGTAO = false;
    bool worldSpaceAO = true;
    float _11784;
    if (centre.w < 0.25f)
    {
        _11784 = (0.62000000476837158203125f - closedCentreDepth) / 0.0030000000260770320892333984375f;
    }
    else
    {
        _11784 = ((0.62000000476837158203125f - groundMap.Load(int3(fullPx, 0)).x) / 0.0030000000260770320892333984375f) + ambient_view.w;
    }
    float key = _11784;
    float2 param_23 = p.xy;
    float param_24 = key;
    bool param_25 = centre.w > 0.25f;
    float2 param_26 = ambient_frame.xy;
    float3 here = lotPoint(param_23, param_24, param_25, param_26);
    if (centre.w < 0.25f)
    {
        float3 param_27 = here;
        float4 param_28 = built;
        here = roomPoint(param_27, param_28);
    }
    float riseHere;
    if (centre.w > 0.25f)
    {
        riseHere = 0.0f;
    }
    else
    {
        bool _11836 = ambient_sunLot.w > 0.0f;
        bool _11844;
        if (_11836)
        {
            uint _11841_dummy_parameter;
            _11844 = int2(spvTextureSize(overheadMap, uint(0), _11841_dummy_parameter)).x > 1;
        }
        else
        {
            _11844 = _11836;
        }
        if (_11844)
        {
            float2 param_29 = pixel;
            float gAtHere = groundAt(param_29);
            float _11854;
            if (gAtHere > (-10000.0f))
            {
                float2 param_30 = p.xy;
                float param_31 = gAtHere / 27.7128124237060546875f;
                bool param_32 = true;
                float2 param_33 = ambient_frame.xy;
                _11854 = lotPoint(param_30, param_31, param_32, param_33).z;
            }
            else
            {
                float2 param_34 = here.xy;
                float param_35 = ambient_contact.w;
                _11854 = terrainBaseClamped(param_34, param_35);
            }
            float fallbackBaseZ = _11854;
            float2 param_36 = here.xy;
            float param_37 = fallbackBaseZ;
            float groundBaseZ = terrainBaseAt(param_36, param_37);
            riseHere = max(0.0f, here.z - groundBaseZ) * 40.0f;
        }
        else
        {
            float2 param_38 = pixel;
            bool _11896 = groundAt(param_38) < (-10000.0f);
            bool _11905;
            if (!_11896)
            {
                float2 param_39 = pixel + float2(0.0f, 4.0f);
                _11905 = groundAt(param_39) < (-10000.0f);
            }
            else
            {
                _11905 = _11896;
            }
            float _11906;
            if (_11905)
            {
                _11906 = max(20.0f, (here.z - ambient_contact.w) * 40.0f);
            }
            else
            {
                float2 param_40 = pixel;
                float param_41 = p.z;
                _11906 = riseAt(param_40, param_41);
            }
            riseHere = _11906;
        }
    }
    float _11934;
    if ((centre.w > 0.25f) || (riseHere >= 6.0f))
    {
        _11934 = 1.0f;
    }
    else
    {
        float2 param_42 = pixel;
        float param_43 = here.z;
        float param_44 = scale;
        _11934 = spriteFlatness(param_42, param_43, param_44);
    }
    float onGround = (1.0f - smoothstep(2.0f, 6.0f, riseHere)) * _11934;
    float4 param_45 = lift;
    float3 snowOffset = snowSurfaceOffset(param_45);
    if (onSnow)
    {
        here += snowOffset;
        onGround = 1.0f;
        occlusion = 1.0f;
        if (centre.w < 0.25f)
        {
            bentNormal = float3(0.0f, -0.866025388240814208984375f, 0.5f);
            normal = float3(0.0f, -0.866025388240814208984375f, 0.5f);
            nSurf = float3(0.0f, -0.866025388240814208984375f, 0.5f);
        }
    }
    int2 hereCell = int2(floor(here.xy + ambient_frame.w.xx));
    int storiesCount = indoorStories();
    int2 param_46 = hereCell;
    int param_47 = 0;
    float param_48 = here.z;
    float hereBase0 = floorAt(param_46, param_47, param_48);
    int candUpperRow = clamp(int(floor(((here.z - hereBase0) / 2.9500000476837158203125f) + 0.5f)), 1, max(1, (storiesCount - 1)));
    float _11999;
    if (candUpperRow < storiesCount)
    {
        int2 param_49 = hereCell;
        int param_50 = candUpperRow;
        float param_51 = -100.0f;
        _11999 = floorAt(param_49, param_50, param_51);
    }
    else
    {
        _11999 = -100.0f;
    }
    float floor2Z = _11999;
    float _12015;
    if (floor2Z > (-50.0f))
    {
        _12015 = (1.0f - smoothstep(0.07999999821186065673828125f, 0.2199999988079071044921875f, abs(here.z - floor2Z))) * smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
    }
    else
    {
        _12015 = 0.0f;
    }
    float onLevel2Floor = _12015;
    float _12034;
    if (floor2Z > (-50.0f))
    {
        _12034 = floor2Z;
    }
    else
    {
        float _12042;
        if (candUpperRow < storiesCount)
        {
            _12042 = hereBase0 + (float(candUpperRow) * 2.9500000476837158203125f);
        }
        else
        {
            _12042 = -100.0f;
        }
        _12034 = _12042;
    }
    float seamZ = _12034;
    float rimKeyShift = smoothstep(0.449999988079071044921875f, 0.75f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f))) * 0.100000001490116119384765625f;
    bool _12060 = builtKind == 1;
    bool _12069;
    if (_12060)
    {
        int2 param_52 = hereCell;
        int param_53 = 1;
        int param_54 = 0;
        _12069 = maskCatAt(param_52, param_53, param_54) != 0;
    }
    else
    {
        _12069 = _12060;
    }
    bool _12078;
    if (_12069)
    {
        _12078 = abs(here.z - hereBase0) < 0.1500000059604644775390625f;
    }
    else
    {
        _12078 = _12069;
    }
    float _12079;
    if (_12078)
    {
        _12079 = smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
    }
    else
    {
        _12079 = 0.0f;
    }
    float onRaisedFloor = _12079;
    onGround = max(onGround, onRaisedFloor);
    float slabRim = 0.0f;
    float slabDz = 0.0f;
    bool _12099 = ((builtKind == 0) || (builtKind == 1)) && (!onSnow);
    bool _12105;
    if (_12099)
    {
        _12105 = centre.w < 0.25f;
    }
    else
    {
        _12105 = _12099;
    }
    bool _12108 = _12105 && (seamZ > (-50.0f));
    bool _12116;
    if (_12108)
    {
        _12116 = here.z >= (seamZ - 0.0599999986588954925537109375f);
    }
    else
    {
        _12116 = _12108;
    }
    bool _12124;
    if (_12116)
    {
        _12124 = here.z <= (seamZ + 0.23999999463558197021484375f);
    }
    else
    {
        _12124 = _12116;
    }
    if (_12124)
    {
        float rimStep = max(max(4.0f, ambScale * 1.75f), ((max(0.0f, here.z - seamZ) * 40.0f) + 6.5f) * scale);
        float2 param_55 = pixel + float2(0.0f, rimStep);
        float4 belowP = positionAt(param_55);
        bool dropsBelow = belowP.w >= 0.25f;
        if (!dropsBelow)
        {
            float2 param_56 = belowP.xy;
            float param_57 = belowP.z / 27.7128124237060546875f;
            bool param_58 = false;
            float2 param_59 = ambient_frame.xy;
            float3 belowLot = lotPoint(param_56, param_57, param_58, param_59);
            dropsBelow = belowLot.z < (seamZ - 0.070000000298023223876953125f);
        }
        if (dropsBelow)
        {
            float testDz = max(0.0f, (seamZ + 0.180000007152557373046875f) - here.z);
            float3 param_60 = here + float3(0.0f, 0.0f, testDz);
            float2 param_61 = p.xy - float2(0.0f, 40.0f * testDz);
            float param_62 = (key - rimKeyShift) + (0.800000011920928955078125f * testDz);
            float param_63 = 0.0f;
            float3 param_64;
            float2 param_65;
            float _12211 = matchArchWall(param_60, param_61, param_62, param_63, param_64, param_65);
            float3 tmpPos = param_64;
            float2 tmpN = param_65;
            float rimWall = _12211;
            if (rimWall > 0.5f)
            {
                slabRim = 1.0f;
                slabDz = testDz;
            }
        }
    }
    onLevel2Floor *= (1.0f - slabRim);
    float onFlatFloor = max(onGround, onLevel2Floor);
    float onDynamicSim = onAvatarMask;
    uint _12231_dummy_parameter;
    bool _12238 = ((int2(spvTextureSize(simMaskMap, uint(0), _12231_dummy_parameter)).x <= 1) && (onDynamicSim < 0.9900000095367431640625f)) && hasVoxels;
    bool _12244;
    if (_12238)
    {
        _12244 = ambient_shadowView.w > 0.5f;
    }
    else
    {
        _12244 = _12238;
    }
    bool _12250;
    if (_12244)
    {
        _12250 = centre.w < 0.25f;
    }
    else
    {
        _12250 = _12244;
    }
    if (_12250)
    {
        float2 wpSelf = ambient_shadowView.xy + (p.xy * ambient_shadowView.z);
        bool _12267 = wpSelf.x >= ambient_dynShadowBounds.x;
        bool _12275;
        if (_12267)
        {
            _12275 = wpSelf.y >= ambient_dynShadowBounds.y;
        }
        else
        {
            _12275 = _12267;
        }
        bool _12283;
        if (_12275)
        {
            _12283 = wpSelf.x <= ambient_dynShadowBounds.z;
        }
        else
        {
            _12283 = _12275;
        }
        bool _12291;
        if (_12283)
        {
            _12291 = wpSelf.y <= ambient_dynShadowBounds.w;
        }
        else
        {
            _12291 = _12283;
        }
        if (_12291)
        {
            uint _12297_dummy_parameter;
            float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _12297_dummy_parameter)));
            bool _12301 = all(bool2(wpSelf.x >= 0.0f.xx.x, wpSelf.y >= 0.0f.xx.y));
            bool _12308;
            if (_12301)
            {
                _12308 = all(bool2(wpSelf.x < wSize.x, wpSelf.y < wSize.y));
            }
            else
            {
                _12308 = _12301;
            }
            if (_12308)
            {
                float wSelf = worldDepthMap.Load(int3(clamp(int2(floor(wpSelf)), int2(0, 0), int2(wSize) - int2(1, 1)), 0)).x;
                bool _12325 = wSelf < 0.99989998340606689453125f;
                bool _12335;
                if (_12325)
                {
                    _12335 = abs(((0.62000000476837158203125f - wSelf) / 0.0030000000260770320892333984375f) - key) < 0.07999999821186065673828125f;
                }
                else
                {
                    _12335 = _12325;
                }
                if (_12335)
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
    if (((onDynamicSim < 0.5f) && worldSpaceAO) && (builtKind == 2))
    {
        onLevel2Floor = 0.0f;
        onFlatFloor = 0.0f;
        matchedWallN = normalize((built.xy * 2.0f) - 1.0f.xx);
        float2 param_66 = p.xy;
        float param_67 = key;
        float2 param_68 = matchedWallN;
        matchedWallPos = builtWallPoint(param_66, param_67, param_68);
        archWallMatch = 1.0f;
    }
    else
    {
        bool _12370 = builtKind == 0;
        bool _12379;
        if (!_12370)
        {
            _12379 = (builtKind == 1) && (slabRim > 0.5f);
        }
        else
        {
            _12379 = _12370;
        }
        bool _12384 = (_12379 && worldSpaceAO) && (!onSnow);
        bool _12390;
        if (_12384)
        {
            _12390 = centre.w < 0.25f;
        }
        else
        {
            _12390 = _12384;
        }
        if (((_12390 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f))
        {
            float _12407;
            if (hasVertGrad && (slabRim < 0.5f))
            {
                _12407 = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
            }
            else
            {
                _12407 = 0.0f;
            }
            float upCheck = _12407;
            float wallStoryRel = max(0.0f, (here.z - hereBase0) - (floor(max(0.0f, (here.z - hereBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f) * 2.9500000476837158203125f));
            float midWallBand = smoothstep(0.4600000083446502685546875f, 0.60000002384185791015625f, wallStoryRel) * (1.0f - smoothstep(2.6700000762939453125f, 2.809999942779541015625f, wallStoryRel));
            float upLo = lerp(0.2800000011920928955078125f, 0.560000002384185791015625f, midWallBand);
            float upHi = lerp(0.439999997615814208984375f, 0.7200000286102294921875f, midWallBand);
            if (upCheck < upHi)
            {
                float wallKey = key - (slabRim * rimKeyShift);
                float _12472;
                if (slabRim > 0.5f)
                {
                    _12472 = 0.0f;
                }
                else
                {
                    _12472 = nSurf.x;
                }
                float3 param_69 = here + float3(0.0f, 0.0f, slabDz);
                float2 param_70 = p.xy - float2(0.0f, 40.0f * slabDz);
                float param_71 = wallKey + (0.800000011920928955078125f * slabDz);
                float param_72 = _12472;
                float3 param_73;
                float2 param_74;
                float _12485 = matchArchWall(param_69, param_70, param_71, param_72, param_73, param_74);
                matchedWallPos = param_73;
                matchedWallN = param_74;
                archWallMatch = _12485;
                if (archWallMatch > 0.001000000047497451305389404296875f)
                {
                    if (slabRim > 0.5f)
                    {
                        matchedWallPos.z = here.z;
                    }
                    archWallMatch *= (1.0f - smoothstep(upLo, upHi, upCheck));
                    float _12509;
                    if (slabRim > 0.5f)
                    {
                        _12509 = 0.0f;
                    }
                    else
                    {
                        _12509 = smoothstep(0.02999999932944774627685546875f, 0.100000001490116119384765625f, dot(here.xy - matchedWallPos.xy, matchedWallN));
                    }
                    float frontOfWall = _12509;
                    if (hasVoxels && (frontOfWall > 0.001000000047497451305389404296875f))
                    {
                        float3 param_75 = here;
                        int2 param_76 = vSize;
                        int param_77 = vHalfH;
                        float param_78 = vTopMarginHalf;
                        int2 param_79 = vSliceMax;
                        float2 param_80 = lotSz;
                        float param_81 = 0.07999999821186065673828125f;
                        float selfHull = frontOfWall * dualViewHullSolid(param_75, param_76, param_77, param_78, param_79, param_80, param_81);
                        archWallMatch *= (1.0f - smoothstep(0.180000007152557373046875f, 0.579999983310699462890625f, selfHull));
                    }
                }
            }
        }
    }
    bool _12558 = ((!onSnow) && hasVertGrad) && (archWallMatch < 0.5f);
    bool _12564;
    if (_12558)
    {
        _12564 = centre.w < 0.25f;
    }
    else
    {
        _12564 = _12558;
    }
    bool _12567 = _12564 && (onLevel2Floor < 0.25f);
    bool _12573;
    if (_12567)
    {
        _12573 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _12573 = _12567;
    }
    bool _12577 = _12573 && (riseHere > 108.0f);
    bool _12584;
    if (_12577)
    {
        float3 param_82 = here;
        _12584 = indoors(param_82) < 0.20000000298023223876953125f;
    }
    else
    {
        _12584 = _12577;
    }
    float _12585;
    if (_12584)
    {
        _12585 = (smoothstep(108.0f, 116.0f, riseHere) * smoothstep(0.319999992847442626953125f, 0.60000002384185791015625f, dot(normal, float3(0.0f, -0.866025388240814208984375f, 0.5f)))) * (1.0f - archWallMatch);
    }
    else
    {
        _12585 = 0.0f;
    }
    float highRoof = _12585;
    float roofCalm = clamp(max(roofSnow, highRoof), 0.0f, 1.0f);
    if (roofCalm > 0.00999999977648258209228515625f)
    {
        occlusion = lerp(occlusion, 1.0f - ((1.0f - occlusion) * 0.14000000059604644775390625f), roofCalm);
    }
    if (worldSpaceAO && (onLevel2Floor > 0.00999999977648258209228515625f))
    {
        occlusion = lerp(occlusion, 1.0f, onLevel2Floor);
    }
    float nUp = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
    float nToward = dot(nSurf, float3(0.0f, 0.5f, 0.866025388240814208984375f));
    float nRight = nSurf.x;
    float3 nLot = float3((nToward + nRight) * 0.707106769084930419921875f, (nToward - nRight) * 0.707106769084930419921875f, nUp);
    float2 _12650;
    if (length(nLot.xy) > 0.1500000059604644775390625f)
    {
        _12650 = normalize(nLot.xy);
    }
    else
    {
        _12650 = 0.0f.xx;
    }
    float2 horizN = _12650;
    float gableWall = 0.0f;
    bool _12667 = ((worldSpaceAO && (!onSnow)) && hasVertGrad) && (archWallMatch < 0.9900000095367431640625f);
    bool _12673;
    if (_12667)
    {
        _12673 = centre.w < 0.25f;
    }
    else
    {
        _12673 = _12667;
    }
    bool _12682 = ((_12673 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f);
    bool _12688;
    if (_12682)
    {
        _12688 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _12688 = _12682;
    }
    bool _12692 = _12688 && (riseHere > 102.0f);
    bool _12699;
    if (_12692)
    {
        float3 param_83 = here;
        _12699 = indoors(param_83) < 0.20000000298023223876953125f;
    }
    else
    {
        _12699 = _12692;
    }
    if (_12699)
    {
        float upAbs = abs(nUp);
        bool _12706 = upAbs < 0.319999992847442626953125f;
        bool _12713;
        if (_12706)
        {
            _12713 = length(nLot.xy) > 0.5f;
        }
        else
        {
            _12713 = _12706;
        }
        if (_12713)
        {
            gableWall = (smoothstep(102.0f, 112.0f, riseHere) * (1.0f - smoothstep(0.180000007152557373046875f, 0.319999992847442626953125f, upAbs))) * (1.0f - archWallMatch);
            if (hasVoxels && (gableWall > 0.001000000047497451305389404296875f))
            {
                float3 param_84 = here;
                int2 param_85 = vSize;
                int param_86 = vHalfH;
                float param_87 = vTopMarginHalf;
                int2 param_88 = vSliceMax;
                float2 param_89 = lotSz;
                float param_90 = 0.1599999964237213134765625f;
                float gHull = dualViewHullSolid(param_84, param_85, param_86, param_87, param_88, param_89, param_90);
                gableWall *= (1.0f - smoothstep(0.180000007152557373046875f, 0.579999983310699462890625f, gHull));
            }
        }
    }
    float isVertical = 0.0f;
    float3 hereSurf = here;
    if (worldSpaceAO)
    {
        if (archWallMatch > 0.001000000047497451305389404296875f)
        {
            isVertical = ((archWallMatch * (1.0f - onFlatFloor)) * (1.0f - roofCalm)) * (1.0f - onDynamicSim);
            hereSurf = lerp(here, matchedWallPos, archWallMatch.xxx);
            horizN = matchedWallN;
            float3 wallViewN = normalize((float3(0.0f, 0.5f, 0.866025388240814208984375f) * ((matchedWallN.x + matchedWallN.y) * 0.707106769084930419921875f)) + float3((matchedWallN.x - matchedWallN.y) * 0.707106769084930419921875f, 0.0f, 0.0f));
            nSurf = normalize(lerp(nSurf, wallViewN, archWallMatch.xxx));
            float3 param_91 = wallViewN;
            normal = normalize(lerp(normal, wrappedNormal(param_91), archWallMatch.xxx));
            nUp = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
            nLot = float3(matchedWallN, 0.0f);
        }
        if (gableWall > 0.001000000047497451305389404296875f)
        {
            isVertical = max(isVertical, gableWall * (1.0f - roofCalm));
            nLot = normalize(lerp(nLot, float3(horizN, 0.0f), gableWall.xxx));
        }
    }
    else
    {
        isVertical = ((((1.0f - onFlatFloor) * (1.0f - smoothstep(0.2199999988079071044921875f, 0.4199999868869781494140625f, abs(nUp)))) * (1.0f - roofCalm)) * (1.0f - smoothstep(2.5f, 4.5f, gradJump))) * (1.0f - onDynamicSim);
    }
    float inside = 0.0f;
    if (ambient_sunLot.w > 0.0f)
    {
        float2 insideOffset = horizN * (0.25f * isVertical);
        float3 param_92 = hereSurf + float3(insideOffset, 0.0f);
        inside = indoors(param_92);
    }
    float isObjectSprite = (((float(centre.w < 0.25f) * (1.0f - onFlatFloor)) * (1.0f - isVertical)) * (1.0f - roofCalm)) * (1.0f - onDynamicSim);
    float4 layers = layerMap.Load(int3(int2(gl_FragCoord.xy), 0));
    float wallFloor = 0.0f;
    bool _12901 = (onFlatFloor > 0.5f) && worldSpaceAO;
    bool _12918;
    if (_12901)
    {
        bool _12906 = ambient_params.y > 0.001000000047497451305389404296875f;
        bool _12917;
        if (!_12906)
        {
            bool _12916;
            if (onSnow)
            {
                _12916 = ambient_contact.y > 0.0f;
            }
            else
            {
                _12916 = onSnow;
            }
            _12917 = _12916;
        }
        else
        {
            _12917 = _12906;
        }
        _12918 = _12917;
    }
    else
    {
        _12918 = _12901;
    }
    if (_12918)
    {
        float3 param_93 = here;
        wallFloor = floorWallAO(param_93);
        bool _12925 = !onSnow;
        bool _12931;
        if (_12925)
        {
            _12931 = ambient_params.y > 0.001000000047497451305389404296875f;
        }
        else
        {
            _12931 = _12925;
        }
        if (_12931)
        {
            occlusion *= (1.0f - ((0.4199999868869781494140625f * clamp(ambient_params.y, 0.0f, 1.0f)) * clamp(wallFloor, 0.0f, 1.35000002384185791015625f)));
        }
    }
    float simContact = 0.0f;
    float contact = 1.0f;
    if (worldSpaceAO)
    {
        bool _12959 = (((centre.w > 0.25f) || onSnow) || (onLevel2Floor > 0.5f)) || (onRaisedFloor > 0.5f);
        bool _12979;
        if (_12959)
        {
            bool _12964 = ambient_contact.y > 0.0f;
            bool _12978;
            if (!_12964)
            {
                bool _12971 = (!onSnow) && hasVoxels;
                bool _12977;
                if (_12971)
                {
                    _12977 = ambient_params.y > 0.001000000047497451305389404296875f;
                }
                else
                {
                    _12977 = _12971;
                }
                _12978 = _12977;
            }
            else
            {
                _12978 = _12964;
            }
            _12979 = _12978;
        }
        else
        {
            _12979 = _12959;
        }
        if (_12979)
        {
            float3 param_94 = here - snowOffset;
            simContact = simFootAO(param_94);
            if (hasVoxels)
            {
                int levelRow = (onLevel2Floor > 0.5f) ? candUpperRow : 0;
                float voxelContact = 0.0f;
                float3 param_95 = here;
                float param_96 = simContact;
                int param_97 = levelRow;
                int2 param_98 = vSize;
                float param_99;
                float _13006 = voxelGroundAO(param_95, param_96, param_97, param_98, param_99);
                voxelContact = param_99;
                float voxelHemi = _13006;
                float borderDist = min(min(here.x, lotSz.x - here.x), min(here.y, lotSz.y - here.y));
                if ((onLevel2Floor <= 0.5f) && (borderDist < 0.3499999940395355224609375f))
                {
                    float wOff = 1.0f - smoothstep(-0.0500000007450580596923828125f, 0.3499999940395355224609375f, borderDist);
                    float offContact = 0.0f;
                    float3 param_100 = here;
                    float param_101 = scale;
                    float param_102;
                    float _13044 = offLotGroundAO(param_100, param_101, param_102);
                    offContact = param_102;
                    float offHemi = _13044;
                    voxelContact = max(voxelContact, offContact * wOff);
                    voxelHemi = max(voxelHemi, offHemi * wOff);
                }
                bool _13057 = !onSnow;
                bool _13063;
                if (_13057)
                {
                    _13063 = ambient_params.y > 0.001000000047497451305389404296875f;
                }
                else
                {
                    _13063 = _13057;
                }
                if (_13063)
                {
                    float voxelVis = 1.0f - ((0.89999997615814208984375f * clamp(ambient_params.y, 0.0f, 1.0f)) * voxelHemi);
                    occlusion = max(occlusion * voxelVis, 0.300000011920928955078125f);
                }
                if (ambient_contact.y > 0.0f)
                {
                    float combinedContact = voxelContact;
                    if (onSnow)
                    {
                        combinedContact = max(combinedContact, 0.550000011920928955078125f * clamp(wallFloor, 0.0f, 1.0f));
                    }
                    contact = 1.0f - (ambient_contact.y * clamp(combinedContact, 0.0f, 1.0f));
                }
            }
            else
            {
                if (ambient_contact.y > 0.0f)
                {
                    float detail = ambient_frame.z;
                    uint _13112_dummy_parameter;
                    int2 footSize = int2(spvTextureSize(contactMap, uint(0), _13112_dummy_parameter));
                    float2 invFootSize = 1.0f.xx / float2(footSize);
                    float2 at = (here.xy + ambient_frame.w.xx) * detail;
                    float best = 0.0f;
                    float sum = 0.0f;
                    int2 base = int2(floor(at - 1.5f.xx));
                    float _13225;
                    float _13233;
                    float _13241;
                    int2 _13260;
                    int2 _13266;
                    for (int qy = 0; qy < 4; qy += 2)
                    {
                        for (int qx = 0; qx < 4; qx += 2)
                        {
                            int2 qb = base + int2(qx, qy);
                            bool _13160 = (qb.x + 1) < 0;
                            bool _13168;
                            if (!_13160)
                            {
                                _13168 = (qb.y + 1) < 0;
                            }
                            else
                            {
                                _13168 = _13160;
                            }
                            bool _13177;
                            if (!_13168)
                            {
                                _13177 = qb.x >= footSize.x;
                            }
                            else
                            {
                                _13177 = _13168;
                            }
                            bool _13186;
                            if (!_13177)
                            {
                                _13186 = qb.y >= footSize.y;
                            }
                            else
                            {
                                _13186 = _13177;
                            }
                            if (_13186)
                            {
                                continue;
                            }
                            float4 g = contactMap.GatherRed(_contactMap_sampler, (float2(qb) + 1.0f.xx) * invFootSize);
                            if (min(min(g.x, g.y), min(g.z, g.w)) >= 1.0f)
                            {
                                continue;
                            }
                            for (int k = 0; k < 4; k++)
                            {
                                if (k == 0)
                                {
                                    _13225 = g.x;
                                }
                                else
                                {
                                    if (k == 1)
                                    {
                                        _13233 = g.y;
                                    }
                                    else
                                    {
                                        if (k == 2)
                                        {
                                            _13241 = g.z;
                                        }
                                        else
                                        {
                                            _13241 = g.w;
                                        }
                                        _13233 = _13241;
                                    }
                                    _13225 = _13233;
                                }
                                float stored = _13225;
                                if (stored >= 1.0f)
                                {
                                    continue;
                                }
                                if (k == 0)
                                {
                                    _13260 = int2(0, 1);
                                }
                                else
                                {
                                    if (k == 1)
                                    {
                                        _13266 = int2(1, 1);
                                    }
                                    else
                                    {
                                        bool2 _13272 = (k == 2).xx;
                                        _13266 = int2(_13272.x ? int2(1, 0).x : int2(0, 0).x, _13272.y ? int2(1, 0).y : int2(0, 0).y);
                                    }
                                    _13260 = _13266;
                                }
                                int2 qo = _13260;
                                int2 texel = qb + qo;
                                bool _13282 = any(bool2(texel.x < int2(0, 0).x, texel.y < int2(0, 0).y));
                                bool _13290;
                                if (!_13282)
                                {
                                    _13290 = any(bool2(texel.x >= footSize.x, texel.y >= footSize.y));
                                }
                                else
                                {
                                    _13290 = _13282;
                                }
                                if (_13290)
                                {
                                    continue;
                                }
                                float footZ = (0.5f - stored) * 128.0f;
                                if (abs(footZ - here.z) > 0.25f)
                                {
                                    continue;
                                }
                                float near = max(0.0f, 1.0f - (length(((float2(texel) + 0.5f.xx) - at) / detail.xx) / 0.2199999988079071044921875f));
                                float w = pow(near, 1.35000002384185791015625f);
                                best = max(best, w);
                                sum += w;
                            }
                        }
                    }
                    float feet = max(clamp((0.819999992847442626953125f * best) + (0.0350000001490116119384765625f * sum), 0.0f, 1.0f), simContact);
                    uint _13348_dummy_parameter;
                    float2 gridSize = float2(int2(spvTextureSize(heightMap, uint(0), _13348_dummy_parameter)));
                    float2 hCenter = (here.xy + ambient_frame.w.xx) * ambient_frame.z;
                    float over = ((0.5f - heightMap.SampleLevel(_heightMap_sampler, hCenter / gridSize, 0.0f).x) * 128.0f) - here.z;
                    float under = smoothstep(0.20000000298023223876953125f, 0.4000000059604644775390625f, over) * (1.0f - smoothstep(2.0f, 2.599999904632568359375f, over));
                    contact = 1.0f - (ambient_contact.y * clamp(feet + (0.3499999940395355224609375f * under), 0.0f, 1.0f));
                }
            }
        }
    }
    else
    {
        bool _13390 = onGround > 0.0f;
        bool _13396;
        if (_13390)
        {
            _13396 = ambient_contact.y > 0.0f;
        }
        else
        {
            _13396 = _13390;
        }
        if (_13396)
        {
            float contactRadius = ambient_contact.x;
            float2 footHere = p.xy + float2(0.0f, riseHere);
            float covered = 0.0f;
            for (int d = 0; d < 8; d++)
            {
                float phi = (((float(d) + 0.5f) * 2.0f) * 3.1415927410125732421875f) / 8.0f;
                float2 direction = float2(cos(phi), sin(phi));
                float dirShift = 0.20000000298023223876953125f + (0.25f * float(d & 1));
                float best_1 = 0.0f;
                for (int i = 1; i <= 3; i++)
                {
                    float t = (float(i) - dirShift) / 3.0f;
                    float2 samplePixel = pixel + (((direction * contactRadius) * t) * scale);
                    bool _13464 = any(bool2(samplePixel.x < 0.0f.xx.x, samplePixel.y < 0.0f.xx.y));
                    bool _13473;
                    if (!_13464)
                    {
                        _13473 = samplePixel.x >= ambient_extent.x;
                    }
                    else
                    {
                        _13473 = _13464;
                    }
                    bool _13482;
                    if (!_13473)
                    {
                        _13482 = samplePixel.y >= ambient_extent.y;
                    }
                    else
                    {
                        _13482 = _13473;
                    }
                    if (_13482)
                    {
                        break;
                    }
                    float2 param_103 = samplePixel;
                    float4 q = positionAt(param_103);
                    if (q.w > 0.75f)
                    {
                        continue;
                    }
                    float2 param_104 = samplePixel;
                    float param_105 = q.z;
                    float rise = riseAt(param_104, param_105);
                    float height = (rise - riseHere) / 0.866025388240814208984375f;
                    float along = length(((q.xy + float2(0.0f, rise)) - footHere) * float2(1.0f, 2.0f));
                    if ((height < 1.0f) || (along > contactRadius))
                    {
                        continue;
                    }
                    float near_1 = 1.0f - (along / contactRadius);
                    best_1 = max(best_1, (height / ((height + (0.5f * along)) + 2.0f)) * near_1);
                }
                covered += best_1;
            }
            contact = 1.0f - ((ambient_contact.y * onGround) * clamp((covered / 8.0f) * 4.0f, 0.0f, 1.0f));
        }
    }
    if (onDynamicSim > 0.00999999977648258209228515625f)
    {
        occlusion = lerp(occlusion, 1.0f - ((1.0f - occlusion) * 0.20000000298023223876953125f), onDynamicSim);
    }
    float2 param_106 = hereSurf.xy;
    float param_107 = hereSurf.z;
    float hereRelZ = hereSurf.z - terrainBaseAt(param_106, param_107);
    float vertSkyLift = 1.0f;
    bool _13591 = ((isVertical > 0.00999999977648258209228515625f) && (!onSnow)) && (onDynamicSim < 0.5f);
    bool _13597;
    if (_13591)
    {
        _13597 = ambient_params.y > 0.001000000047497451305389404296875f;
    }
    else
    {
        _13597 = _13591;
    }
    if (_13597)
    {
        float3 _13607;
        if ((centre.w < 0.25f) && (!worldSpaceAO))
        {
            float2 param_108 = p.xy;
            float param_109 = pSmooth.z / 27.7128124237060546875f;
            bool param_110 = false;
            float2 param_111 = ambient_frame.xy;
            _13607 = lotPoint(param_108, param_109, param_110, param_111);
        }
        else
        {
            _13607 = hereSurf;
        }
        float3 hereWall = _13607;
        float2 param_112 = hereWall.xy;
        float param_113 = hereWall.z;
        float wallRelZ = hereWall.z - terrainBaseAt(param_112, param_113);
        float aoStr = clamp(ambient_params.y, 0.0f, 1.0f) * isVertical;
        float zWall = max(0.0f, wallRelZ);
        float storyIdx = floor(max(0.0f, wallRelZ + 0.0500000007450580596923828125f) / 2.9500000476837158203125f);
        float storyRelZ = max(0.0f, wallRelZ - (storyIdx * 2.9500000476837158203125f));
        float zNorm = zWall / 2.9500000476837158203125f;
        float ramp = zNorm / (0.699999988079071044921875f + zNorm);
        float rawVertGrad = lerp(0.540000021457672119140625f, 1.2000000476837158203125f, ramp);
        vertSkyLift = lerp(1.0f, rawVertGrad, aoStr);
        float groundCrease = exp((-zWall) / 0.10999999940395355224609375f) * (1.0f - smoothstep(0.2599999904632568359375f, 0.519999980926513671875f, zWall));
        float upperFloorCrease = ((step(0.5f, storyIdx) * inside) * exp((-storyRelZ) / 0.0900000035762786865234375f)) * (1.0f - smoothstep(0.20000000298023223876953125f, 0.4199999868869781494140625f, storyRelZ));
        float baseAO = 1.0f - (aoStr * clamp((0.2199999988079071044921875f * groundCrease) + (0.14000000059604644775390625f * upperFloorCrease), 0.0f, 0.319999992847442626953125f));
        float _13708;
        if (worldSpaceAO)
        {
            float3 param_114 = hereWall;
            float2 param_115 = horizN;
            _13708 = wallCornerAO(param_114, param_115);
        }
        else
        {
            _13708 = 0.0f;
        }
        float cornerOcc = _13708;
        if (worldSpaceAO && (builtKind == 2))
        {
            float3 param_116 = here;
            float2 param_117 = horizN;
            float param_118 = hereWall.z - wallRelZ;
            cornerOcc = max(cornerOcc, foundationFenceAO(param_116, param_117, param_118));
        }
        float cornerAO = 1.0f - ((0.3400000035762786865234375f * aoStr) * cornerOcc);
        float wallFloorZ = (hereWall.z - wallRelZ) + (storyIdx * 2.9500000476837158203125f);
        float _13754;
        if (hasVoxels && worldSpaceAO)
        {
            float3 param_119 = hereWall;
            float2 param_120 = horizN;
            float param_121 = wallFloorZ;
            int2 param_122 = vSize;
            int param_123 = vHalfH;
            float param_124 = vTopMarginHalf;
            int2 param_125 = vSliceMax;
            float2 param_126 = lotSz;
            _13754 = voxelWallAO(param_119, param_120, param_121, param_122, param_123, param_124, param_125, param_126) * (1.0f - (0.7200000286102294921875f * cornerOcc));
        }
        else
        {
            _13754 = 0.0f;
        }
        float staticWallOcc = _13754;
        float _13782;
        if (worldSpaceAO)
        {
            float3 param_127 = hereWall;
            float2 param_128 = horizN;
            _13782 = simWallProximityAO(param_127, param_128) * (1.0f - (0.64999997615814208984375f * cornerOcc));
        }
        else
        {
            _13782 = 0.0f;
        }
        float simWallOcc = _13782;
        float combinedWallOcc = max(staticWallOcc, simWallOcc);
        float vWallOcc = staticWallOcc + ((combinedWallOcc - staticWallOcc) * 0.5f);
        float vWallAO = 1.0f - ((0.439999997615814208984375f * aoStr) * vWallOcc);
        occlusion = lerp(occlusion, 1.0f, (0.7200000286102294921875f * isVertical) * cornerOcc);
        occlusion = max(((occlusion * baseAO) * cornerAO) * vWallAO, 0.2199999988079071044921875f);
    }
    bool _13833 = ((!onSnow) && (isObjectSprite > 0.00999999977648258209228515625f)) && worldSpaceAO;
    bool _13839;
    if (_13833)
    {
        _13839 = ambient_params.y > 0.001000000047497451305389404296875f;
    }
    else
    {
        _13839 = _13833;
    }
    if (_13839)
    {
        float aoParam = clamp(ambient_params.y, 0.0f, 1.0f);
        float creviceOcc = (1.0f - (2.0f * frac(layers.w))) * isObjectSprite;
        float2 fineScene = (pixel - ambient_view.xy) / max(scale, 0.25f).xx;
        float2 param_129 = fineScene;
        float param_130 = pSmooth.z / 27.7128124237060546875f;
        bool param_131 = false;
        float2 param_132 = ambient_frame.xy;
        float3 hereObj = lotPoint(param_129, param_130, param_131, param_132);
        float2 param_133 = hereObj.xy;
        float param_134 = hereObj.z;
        float hereObjRelZ = hereObj.z - terrainBaseAt(param_133, param_134);
        float zProp = max(0.0f, hereObjRelZ);
        float propNorm = zProp / 2.9500000476837158203125f;
        float propGrad = lerp(0.939999997615814208984375f, 1.019999980926513671875f, propNorm / (0.550000011920928955078125f + propNorm));
        vertSkyLift *= lerp(1.0f, propGrad, aoParam * isObjectSprite);
        float storySpriteZ = max(0.0f, hereObjRelZ - (floor(max(0.0f, hereObjRelZ + 0.0500000007450580596923828125f) / 2.9500000476837158203125f) * 2.9500000476837158203125f));
        int spriteRow = clamp(int(floor((hereObjRelZ + 0.1500000059604644775390625f) / 2.9500000476837158203125f)), 0, storiesCount - 1);
        float worldSpriteOcc = 0.0f;
        if (storySpriteZ < 0.2800000011920928955078125f)
        {
            float selfBase = 0.60000002384185791015625f;
            bool _13939;
            if (hasVoxels)
            {
                _13939 = all(bool2(hereObj.xy.x >= 0.0f.xx.x, hereObj.xy.y >= 0.0f.xx.y));
            }
            else
            {
                _13939 = hasVoxels;
            }
            bool _13947;
            if (_13939)
            {
                _13947 = all(bool2(hereObj.xy.x < lotSz.x, hereObj.xy.y < lotSz.y));
            }
            else
            {
                _13947 = _13939;
            }
            if (_13947)
            {
                float2 param_135 = hereObj.xy;
                int param_136 = spriteRow;
                int2 param_137 = vSize;
                float3 selfGround = sampleBakedGroundAO(param_135, param_136, param_137);
                selfBase = clamp((0.23999999463558197021484375f + (selfGround.x * 0.579999983310699462890625f)) + (selfGround.y * 0.36000001430511474609375f), 0.0f, 1.0f);
            }
            float rootFade = 1.0f - smoothstep(0.0199999995529651641845703125f, 0.2599999904632568359375f, storySpriteZ);
            worldSpriteOcc += ((0.25f * selfBase) * rootFade);
        }
        float3 param_138 = hereObj;
        int param_139 = spriteRow;
        float param_140 = storySpriteZ;
        float wallCrevice = spriteWallProximityAO(param_138, param_139, param_140) * (1.0f - smoothstep(2.599999904632568359375f, 2.9500000476837158203125f, storySpriteZ));
        worldSpriteOcc += (0.25f * wallCrevice);
        worldSpriteOcc = clamp(worldSpriteOcc, 0.0f, 0.439999997615814208984375f) * isObjectSprite;
        float combinedObjOcc = 1.0f - ((1.0f - creviceOcc) * (1.0f - (worldSpriteOcc * (1.0f - (0.449999988079071044921875f * creviceOcc)))));
        occlusion = max(occlusion * (1.0f - (aoParam * combinedObjOcc)), 0.2199999988079071044921875f);
    }
    float lit = 1.0f;
    float window = 0.0f;
    bool _14020 = ambient_sunLot.w > 0.0f;
    bool _14026;
    if (_14020)
    {
        _14026 = ambient_params.z > 0.001000000047497451305389404296875f;
    }
    else
    {
        _14026 = _14020;
    }
    bool _14034;
    if (_14026)
    {
        uint _14031_dummy_parameter;
        _14034 = int2(spvTextureSize(sunShadowMap, uint(0), _14031_dummy_parameter)).x > 1;
    }
    else
    {
        _14034 = _14026;
    }
    if (_14034)
    {
        float4 sunTap = sunShadowMap.Load(int3(int2(gl_FragCoord.xy), 0));
        lit = sunTap.x;
        window = sunTap.y;
    }
    float boltLit = lit;
    if (ambient_tone.z > 0.5f)
    {
        lit = 1.0f;
    }
    float shadowStr = clamp(((ambient_params.z * lerp(1.0f, 0.680000007152557373046875f, inside)) * (1.0f + ((0.2800000011920928955078125f * isVertical) * (1.0f - (0.550000011920928955078125f * inside))))) * lerp(1.0f, 0.7200000286102294921875f, roofCalm), 0.0f, 0.85000002384185791015625f);
    float shadow = lerp(1.0f, lit, shadowStr);
    int lampCount = int(ambient_lamp.x);
    float4 lamps = lampLightMap.Load(int3(int2(gl_FragCoord.xy), 0));
    float3 totalLamps = lamps.xyz;
    float maxNearBulb = lamps.w;
    float fireLuma = floor(layers.w) * 0.0625f;
    float nightFactor = clamp(ambient_weather.w, 0.0f, 1.0f);
    float lowSun = 1.0f - smoothstep(0.119999997317790985107421875f, 0.519999980926513671875f, ambient_sunLot.z);
    float _14113;
    if (ambient_tone.w >= 0.0f)
    {
        _14113 = clamp(ambient_tone.w, 0.0f, 1.0f);
    }
    else
    {
        _14113 = 0.5f + (0.449999988079071044921875f * lowSun);
    }
    float dayProgress = _14113;
    float param_141 = dayProgress;
    float3 param_142;
    float3 param_143;
    float3 param_144;
    dayPalette(param_141, param_142, param_143, param_144);
    float3 warmSun = param_142;
    float3 coolShade = param_143;
    float3 dayWindowColor = param_144;
    float3 moonWindowColor = float3(0.680000007152557373046875f, 0.819999992847442626953125f, 1.17999994754791259765625f);
    float3 windowColor = lerp(dayWindowColor, moonWindowColor, smoothstep(0.550000011920928955078125f, 0.89999997615814208984375f, nightFactor).xxx);
    float outdoor = 1.0f - inside;
    float sunWeight = lerp(1.0f, 0.699999988079071044921875f, inside);
    float3 sunViewDir = normalize(ambient_light.xyz + float3(0.0f, 0.0f, 9.9999997473787516355514526367188e-05f));
    float keyWrap = dot(normal, sunViewDir);
    float _14164;
    if (hasObjectGTAO)
    {
        _14164 = lerp(1.0f, smoothstep(-0.4199999868869781494140625f, 0.519999980926513671875f, dot(bentNormal, sunViewDir)), 0.4199999868869781494140625f * isObjectSprite);
    }
    else
    {
        _14164 = 1.0f;
    }
    float bentSunOcc = _14164;
    float shadowActive = clamp(ambient_params.z * 1.7999999523162841796875f, 0.0f, 1.0f) * (1.0f - (0.800000011920928955078125f * nightFactor));
    float dirShade = 1.0f + ((((((((keyWrap * 0.20000000298023223876953125f) - 0.039999999105930328369140625f) * lerp(1.0f, 0.550000011920928955078125f, inside)) * lit) * shadowActive) * (1.0f - (0.449999988079071044921875f * onFlatFloor))) * (1.0f - onDynamicSim)) * (1.0f - (0.87999999523162841796875f * isObjectSprite)));
    dirShade *= lerp(1.0f, bentSunOcc, shadowActive * lit);
    float deBakeWeight = smoothstep(0.0199999995529651641845703125f, 0.100000001490116119384765625f, ambient_params.z) * (1.0f - (0.85000002384185791015625f * nightFactor));
    float wallDeBake = exp((((-0.4199999868869781494140625f) * clamp(nSurf.x, -0.699999988079071044921875f, 0.699999988079071044921875f)) * isVertical) * deBakeWeight);
    dirShade *= wallDeBake;
    float sunBloom = 1.0f + ((((0.119999997317790985107421875f * (1.0f - nightFactor)) * lit) * sunWeight) * shadowActive);
    float bentUp = clamp((dot(lerp(bentNormal, float3(0.0f, -0.866025388240814208984375f, 0.5f), (0.5f * isObjectSprite).xxx), float3(0.0f, -0.866025388240814208984375f, 0.5f)) * 0.5f) + 0.5f, 0.0f, 1.0f);
    float3 skyFill = float3(0.839999973773956298828125f, 0.930000007152557373046875f, 1.13999998569488525390625f);
    float3 groundBounce = float3(1.12000000476837158203125f, 1.0299999713897705078125f, 0.86000001430511474609375f);
    float3 hemiGI = lerp(groundBounce, skyFill, bentUp.xxx);
    hemiGI /= dot(hemiGI, float3(0.2125999927520751953125f, 0.715200006961822509765625f, 0.072200000286102294921875f)).xxx;
    float skyVisibility = lerp(1.0f, lit, smoothstep(0.001000000047497451305389404296875f, 0.07500000298023223876953125f, ambient_params.z));
    float giStrength = (((((1.0f - nightFactor) * (1.0f - (skyVisibility * 0.550000011920928955078125f))) * lerp(0.319999992847442626953125f, 0.1599999964237213134765625f, inside)) * (1.0f - (0.64999997615814208984375f * onFlatFloor))) * (1.0f - (0.75f * isVertical))) * (1.0f - (0.699999988079071044921875f * isObjectSprite));
    float3 bounceAlbedo = 0.2800000011920928955078125f.xxx;
    float3 surfaceColor = 0.3499999940395355224609375f.xxx;
    bool hasSceneAlbedo = false;
    bool _14313 = !onSnow;
    bool _14319;
    if (_14313)
    {
        _14319 = layers.x >= 0.0f;
    }
    else
    {
        _14319 = _14313;
    }
    if (_14319)
    {
        surfaceColor = layers.xyz;
        float3 rawAlb = clamp(surfaceColor, 0.02999999932944774627685546875f.xxx, 0.87999999523162841796875f.xxx);
        float rawLum = max(dot(rawAlb, float3(0.2125999927520751953125f, 0.715200006961822509765625f, 0.072200000286102294921875f)), 9.9999997473787516355514526367188e-05f);
        bounceAlbedo = clamp(rawAlb * (lerp(0.3400000035762786865234375f, rawLum, 0.4600000083446502685546875f) / rawLum), 0.0500000007450580596923828125f.xxx, 0.7599999904632568359375f.xxx);
        hasSceneAlbedo = true;
    }
    float3 _14351;
    if (((!onSnow) && hasSceneAlbedo) && (occlusion < 0.999000012874603271484375f))
    {
        float param_145 = occlusion;
        float3 param_146 = bounceAlbedo;
        _14351 = lerp(occlusion.xxx, multiBounceAO(param_145, param_146), lerp(0.63999998569488525390625f, 0.2599999904632568359375f, isObjectSprite).xxx);
    }
    else
    {
        _14351 = occlusion.xxx;
    }
    float3 mbOcc = _14351;
    bool _14377 = ((builtKind != 3) && (!onSnow)) && worldSpaceAO;
    bool _14383;
    if (_14377)
    {
        _14383 = ambient_params.y > 0.001000000047497451305389404296875f;
    }
    else
    {
        _14383 = _14377;
    }
    float3 _14384;
    if (_14383)
    {
        float3 param_147 = hereSurf;
        float2 param_148 = horizN;
        float2 param_149 = nLot.xy;
        float param_150 = isVertical;
        float param_151 = onFlatFloor;
        float param_152 = onDynamicSim;
        int param_153 = storiesCount;
        _14384 = gatherRoomBounceGI(param_147, param_148, param_149, param_150, param_151, param_152, param_153);
    }
    else
    {
        _14384 = 0.0f.xxx;
    }
    float3 roomBounceGI = _14384;
    float bounceShadeMask = (1.0f - ((0.680000007152557373046875f * lit) * clamp(shadowStr * 1.60000002384185791015625f, 0.0f, 1.0f))) * lerp(0.2199999988079071044921875f, 1.0f, inside);
    float3 giTerm = (roomBounceGI * ((0.300000011920928955078125f * clamp(ambient_params.y, 0.0f, 1.2000000476837158203125f)) * bounceShadeMask)) * lerp(1.0f.xxx, mbOcc, 0.449999988079071044921875f.xxx);
    float effVertGrad = lerp(lerp(vertSkyLift, lerp(vertSkyLift, 1.0299999713897705078125f, 0.2199999988079071044921875f), lit * shadowActive), 1.0f, 0.64999997615814208984375f * maxNearBulb);
    float3 envBase = lerp(1.0f.xxx, hemiGI, giStrength.xxx) * (((dirShade * effVertGrad) * sunBloom) * ambient_lamp.w);
    float3 skyTerm = envBase * (1.0f - shadowStr);
    float3 sunTerm = envBase * (shadowStr * lit);
    float3 sunPatch = lerp(float3(1.41999995708465576171875f, 1.230000019073486328125f, 0.949999988079071044921875f), 1.0f.xxx, nightFactor.xxx);
    float3 windowTerm = (windowColor * ((0.2199999988079071044921875f * ambient_contact.z) * window)) * sunPatch;
    float3 ambOcc = lerp(mbOcc * contact, 1.0f.xxx, maxNearBulb.xxx);
    float roomFill = 0.85000002384185791015625f * inside;
    float sunOccCouple = max(max(lerp(0.07999999821186065673828125f, 0.37999999523162841796875f, isVertical), 0.680000007152557373046875f * isObjectSprite), roomFill);
    float3 sunMicroOcc = lerp(lerp(1.0f.xxx, mbOcc, sunOccCouple.xxx) * lerp(1.0f, contact, max(0.2599999904632568359375f, roomFill)), 1.0f.xxx, maxNearBulb.xxx);
    float3 lampOcc = lerp(lerp(1.0f.xxx, mbOcc, 0.519999980926513671875f.xxx) * lerp(1.0f, contact, 0.579999983310699462890625f), 1.0f.xxx, maxNearBulb.xxx);
    float3 light = ((((ambOcc * skyTerm) + (sunMicroOcc * sunTerm)) + windowTerm) + (lampOcc * totalLamps)) + giTerm;
    light *= (1.0f - (min(1.4500000476837158203125f * ambient_contact.y, 0.5f) * simContact));
    float daylight = 1.0f - nightFactor;
    float3 sunTint = lerp(coolShade, warmSun, skyVisibility.xxx);
    sunTint /= dot(sunTint, float3(0.2125999927520751953125f, 0.715200006961822509765625f, 0.072200000286102294921875f)).xxx;
    float fireShare = fireLuma / ((ambient_lamp.w + fireLuma) + 9.9999997473787516355514526367188e-05f);
    float3 tint = lerp(1.0f.xxx, sunTint, (((clamp(ambient_tone.x, 0.0f, 1.35000002384185791015625f) * daylight) * lerp(1.0f, 0.64999997615814208984375f, inside)) * (1.0f - (0.85000002384185791015625f * fireShare))).xxx);
    float _14590;
    if (dayProgress < 0.5f)
    {
        _14590 = smoothstep(0.550000011920928955078125f, 0.800000011920928955078125f, nightFactor) * (1.0f - smoothstep(0.85000002384185791015625f, 0.980000019073486328125f, nightFactor));
    }
    else
    {
        _14590 = smoothstep(0.2800000011920928955078125f, 0.579999983310699462890625f, nightFactor) * (1.0f - smoothstep(0.7200000286102294921875f, 0.959999978542327880859375f, nightFactor));
    }
    float twilight = _14590;
    float3 blueHour = float3(0.863165557384490966796875f, 0.99945485591888427734375f, 1.40832269191741943359375f);
    float lampShare = dot(totalLamps, float3(0.2125999927520751953125f, 0.715200006961822509765625f, 0.072200000286102294921875f)) / ((ambient_lamp.w + dot(totalLamps, float3(0.2125999927520751953125f, 0.715200006961822509765625f, 0.072200000286102294921875f))) + 9.9999997473787516355514526367188e-05f);
    tint = lerp(tint, blueHour, ((((twilight * lerp(1.0f, 0.3499999940395355224609375f, inside)) * ambient_tone.x) * 0.699999988079071044921875f) * (1.0f - lampShare)).xxx);
    float3 moonLit = float3(0.62999999523162841796875f, 0.910000026226043701171875f, 1.7200000286102294921875f);
    float3 moonShade = float3(0.5099999904632568359375f, 0.810000002384185791015625f, 1.7799999713897705078125f);
    float3 moon = lerp(moonShade, moonLit, skyVisibility.xxx);
    tint = lerp(tint, moon, (((nightFactor * lerp(1.0f, 0.4199999868869781494140625f, inside)) * 0.87999999523162841796875f) * (1.0f - lampShare)).xxx);
    light *= tint;
    float _14670;
    if (ambient_skyExtra.x > 0.5f)
    {
        _14670 = 0.0f;
    }
    else
    {
        _14670 = ambient_weather.y * outdoor;
    }
    float rawWet = _14670;
    bool _14681 = rawWet > 0.0f;
    bool _14687;
    if (_14681)
    {
        _14687 = ambient_clouds.y > 0.5f;
    }
    else
    {
        _14687 = _14681;
    }
    bool _14693;
    if (_14687)
    {
        _14693 = centre.w > 0.25f;
    }
    else
    {
        _14693 = _14687;
    }
    bool _14696 = _14693 && (onGround > 0.5f);
    bool _14703;
    if (_14696)
    {
        float2 param_154 = here.xy;
        _14703 = pavedGround(param_154);
    }
    else
    {
        _14703 = _14696;
    }
    bool wetPaving = _14703;
    float reflectedWindow = 0.0f;
    float2 spill = 0.0f.xx;
    bool _14716 = (((builtKind < 2) && (onDynamicSim < 0.5f)) && (roofCalm < 0.5f)) && (nightFactor > 0.0500000007450580596923828125f);
    bool _14722;
    if (_14716)
    {
        _14722 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _14722 = _14716;
    }
    if (_14722 && (lampCount > 0))
    {
        if (onGround > 0.5f)
        {
            float3 param_155 = hereSurf;
            bool param_156 = wetPaving;
            float param_157;
            float2 _14737 = windowGroundLight(param_155, param_156, param_157);
            reflectedWindow = param_157;
            spill = _14737;
            float3 spillColor = lerp(float3(1.0f, 0.64999997615814208984375f, 0.300000011920928955078125f), float3(1.0f, 0.3400000035762786865234375f, 0.0500000007450580596923828125f), spill.y.xxx);
            light += (spillColor * (((lerp(0.449999988079071044921875f, 1.0f, occlusion) * 0.86000001430511474609375f) * nightFactor) * spill.x));
        }
        else
        {
            if ((((ambient_clouds.y > 0.5f) && (builtKind == 0)) && (onFlatFloor < 0.5f)) && (riseHere > 8.0f))
            {
                float3 param_158 = hereSurf;
                int2 param_159 = fullPx;
                int2 param_160 = limitPx;
                float rim = windowRim(param_158, param_159, param_160);
                light += (float3(0.13500000536441802978515625f, 0.064000003039836883544921875f, 0.0199999995529651641845703125f) * (nightFactor * rim));
            }
        }
    }
    float flashLight = 0.75f * lerp(0.550000011920928955078125f, 1.0f, outdoor);
    if (ambient_tone.z > 0.5f)
    {
        float boltFacing = 0.449999988079071044921875f + (0.75f * clamp(dot(lerp(nLot, float3(0.0f, 0.0f, 1.0f), onFlatFloor.xxx), ambient_sunLot.xyz), 0.0f, 1.0f));
        flashLight = (0.2599999904632568359375f * lerp(0.449999988079071044921875f, 1.0f, outdoor)) + ((1.2000000476837158203125f * boltLit) * lerp(boltFacing, 0.85000002384185791015625f, max(0.60000002384185791015625f * isObjectSprite, onDynamicSim)));
    }
    light += ((float3(0.85000002384185791015625f, 0.949999988079071044921875f, 1.25f) * occlusion) * (ambient_tone.y * flashLight));
    float3 param_161 = here;
    float wet = rawWet * architecturalExposure(param_161);
    float standing = 0.0f;
    if (rawWet > 0.0f)
    {
        bool _14848 = centre.w < 0.25f;
        bool _14854;
        if (_14848)
        {
            _14854 = ambient_sunLot.w > 0.0f;
        }
        else
        {
            _14854 = _14848;
        }
        bool _14866;
        if (_14854)
        {
            float2 param_162 = pixel;
            float3 param_163 = p;
            float3 param_164 = here;
            float3 param_165 = nSurf;
            _14866 = isRainRoofPixel(param_162, param_163, param_164, param_165);
        }
        else
        {
            _14866 = _14854;
        }
        bool onRoof = _14866;
        if (onRoof)
        {
            float3 param_166 = here + float3(0.0f, 0.0f, 0.449999988079071044921875f);
            float roofWet = rawWet * architecturalExposure(param_166);
            float2 param_167 = here.xy;
            float2 source = lotSource(param_167);
            float2 a = mul(source, float2x2(float2(0.800000011920928955078125f, 0.60000002384185791015625f), float2(-0.60000002384185791015625f, 0.800000011920928955078125f)));
            float2 b = mul(source, float2x2(float2(0.2800000011920928955078125f, -0.959999978542327880859375f), float2(0.959999978542327880859375f, 0.2800000011920928955078125f)));
            float2 param_168 = (a / 1.89999997615814208984375f.xx) + 5.30000019073486328125f.xx;
            float2 param_169 = (b / 0.85000002384185791015625f.xx) + 19.700000762939453125f.xx;
            float2 param_170 = float2((source.x * 2.599999904632568359375f) + (here.z * 0.4000000059604644775390625f), (source.y * 2.599999904632568359375f) - (here.z * 0.4000000059604644775390625f));
            float roofField = ((0.550000011920928955078125f * smoothNoise(param_168)) + (0.300000011920928955078125f * smoothNoise(param_169))) + (0.1500000059604644775390625f * smoothNoise(param_170));
            float spread = smoothstep(0.07999999821186065673828125f, 0.819999992847442626953125f, roofWet);
            float roofPatch = smoothstep(lerp(0.62000000476837158203125f, 0.07999999821186065673828125f, spread), lerp(0.800000011920928955078125f, 0.3400000035762786865234375f, spread), roofField) * smoothstep(0.0500000007450580596923828125f, 0.2599999904632568359375f, roofWet);
            float roofFull = smoothstep(0.449999988079071044921875f, 0.87999999523162841796875f, roofWet);
            float roofSoak = max(roofPatch, roofFull * (0.800000011920928955078125f + (0.20000000298023223876953125f * smoothstep(0.20000000298023223876953125f, 0.800000011920928955078125f, roofField))));
            float3 roofTint = lerp(float3(0.62000000476837158203125f, 0.64999997615814208984375f, 0.699999988079071044921875f), float3(0.5f, 0.540000021457672119140625f, 0.60000002384185791015625f), ((roofFull * 0.64999997615814208984375f) + (smoothstep(0.449999988079071044921875f, 0.85000002384185791015625f, roofField) * 0.3499999940395355224609375f)).xxx);
            light *= lerp(1.0f.xxx, roofTint, roofSoak.xxx);
            standing = clamp(roofSoak * lerp(0.3499999940395355224609375f, 0.7200000286102294921875f, smoothstep(0.3499999940395355224609375f, 0.800000011920928955078125f, roofField)), 0.0f, 0.7799999713897705078125f);
            if ((ambient_weather.x <= 0.0f) || (roofSoak <= 0.20000000298023223876953125f))
            {
                light *= (1.0f + (((0.0599999986588954925537109375f * roofSoak) * (1.0f - smoothstep(0.20000000298023223876953125f, 0.60000002384185791015625f, ambient_weather.w))) * (1.0f - clamp(ambient_clouds.x, 0.0f, 1.0f))));
            }
        }
        else
        {
            if (wet > 0.0f)
            {
                light *= lerp(1.0f.xxx, float3(0.819999992847442626953125f, 0.839999973773956298828125f, 0.87000000476837158203125f), (wet * lerp(0.449999988079071044921875f, 0.64999997615814208984375f, onGround)).xxx);
                if ((centre.w > 0.25f) && (onGround > 0.5f))
                {
                    float2 param_171 = here.xy;
                    float2 source_1 = lotSource(param_171);
                    float2 a_1 = mul(source_1, float2x2(float2(0.800000011920928955078125f, 0.60000002384185791015625f), float2(-0.60000002384185791015625f, 0.800000011920928955078125f)));
                    float2 b_1 = mul(source_1, float2x2(float2(0.2800000011920928955078125f, -0.959999978542327880859375f), float2(0.959999978542327880859375f, 0.2800000011920928955078125f)));
                    float2 c = mul(source_1, float2x2(float2(-0.60000002384185791015625f, 0.800000011920928955078125f), float2(-0.800000011920928955078125f, -0.60000002384185791015625f)));
                    float2 param_172 = a_1 / 2.400000095367431640625f.xx;
                    float2 param_173 = (b_1 / 1.14999997615814208984375f.xx) + 13.0f.xx;
                    float2 param_174 = (c / 0.550000011920928955078125f.xx) + 29.0f.xx;
                    float field = ((0.519999980926513671875f * smoothNoise(param_172)) + (0.3300000131130218505859375f * smoothNoise(param_173))) + (0.1500000059604644775390625f * smoothNoise(param_174));
                    float spread_1 = smoothstep(0.119999997317790985107421875f, 0.920000016689300537109375f, wet);
                    float level = lerp(0.680000007152557373046875f, 0.100000001490116119384765625f, spread_1);
                    float edge = lerp(0.1599999964237213134765625f, 0.23999999463558197021484375f, spread_1);
                    float patchWet = smoothstep(level, level + edge, field) * smoothstep(0.07999999821186065673828125f, 0.300000011920928955078125f, wet);
                    float fullSheet = smoothstep(0.680000007152557373046875f, 0.949999988079071044921875f, wet);
                    float soaked = max(patchWet, fullSheet * (0.7200000286102294921875f + (0.2800000011920928955078125f * smoothstep(0.25f, 0.7799999713897705078125f, field))));
                    float poolLevel = lerp(0.7200000286102294921875f, 0.4199999868869781494140625f, spread_1);
                    float pool = smoothstep(poolLevel, poolLevel + 0.1599999964237213134765625f, field) * smoothstep(0.2199999988079071044921875f, 0.550000011920928955078125f, wet);
                    float3 soakTint = lerp(float3(0.7200000286102294921875f, 0.7400000095367431640625f, 0.7799999713897705078125f), float3(0.62000000476837158203125f, 0.660000026226043701171875f, 0.730000019073486328125f), (pool * 0.75f).xxx);
                    light *= lerp(1.0f.xxx, soakTint, soaked.xxx);
                    standing = clamp((pool * 0.7200000286102294921875f) + (soaked * 0.4799999892711639404296875f), 0.0f, 0.920000016689300537109375f);
                    if ((ambient_clouds.y > 0.5f) && (!wetPaving))
                    {
                        standing *= (0.100000001490116119384765625f + (0.310000002384185791015625f * pool));
                    }
                    if (reflectedWindow > 0.0f)
                    {
                        float2 param_175 = here.xy;
                        float3 param_176 = surfaceColor;
                        float param_177 = (reflectedWindow * nightFactor) * standing;
                        light += wetWindowLight(param_175, param_176, param_177);
                    }
                    if (ambient_weather.x <= 0.0f)
                    {
                        light *= (1.0f + (((0.039999999105930328369140625f * soaked) * (1.0f - smoothstep(0.20000000298023223876953125f, 0.60000002384185791015625f, ambient_weather.w))) * (1.0f - clamp(ambient_clouds.x, 0.0f, 1.0f))));
                    }
                }
            }
        }
    }
    if (ambient_clouds.y > 0.5f)
    {
        if (outdoor > 0.00999999977648258209228515625f)
        {
            float3 param_178 = light;
            float3 param_179 = surfaceColor;
            float3 param_180 = here;
            float param_181 = max(0.0f, riseHere / 40.0f);
            float param_182 = skyVisibility;
            float param_183 = outdoor * (1.0f - lampShare);
            light = outdoorAir(param_178, param_179, param_180, param_181, param_182, param_183);
        }
        float strength = shaftStrength();
        if (((((strength > 0.00999999977648258209228515625f) && (inside > 0.800000011920928955078125f)) && (roofCalm < 0.100000001490116119384765625f)) && (onDynamicSim < 0.100000001490116119384765625f)) && (isVertical < 0.5f))
        {
            int2 param_184 = hereCell;
            float param_185 = here.z;
            float param_186 = ambient_contact.w;
            float param_187 = 0.100000001490116119384765625f;
            int row = storyRowAt(param_184, param_185, param_186, param_187);
            int2 param_188 = hereCell;
            int param_189 = row;
            float param_190 = hereBase0 + (float(row) * 2.9500000476837158203125f);
            float base_1 = floorAt(param_188, param_189, param_190);
            float3 param_191 = here;
            float param_192 = base_1;
            int param_193 = row;
            float beam = windowShaft(param_191, param_192, param_193) * strength;
            light += ((float3(0.0900000035762786865234375f, 0.06800000369548797607421875f, 0.0419999994337558746337890625f) * beam) / max(surfaceColor, 0.054999999701976776123046875f.xxx));
        }
    }
    float3 outHalf = clamp(light * 0.5f, 0.0f.xxx, 1.0f.xxx);
    color = float4(outHalf, 1.0f - standing);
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
