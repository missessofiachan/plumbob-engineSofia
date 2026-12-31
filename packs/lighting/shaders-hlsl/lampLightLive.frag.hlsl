struct LampShade
{
    float4 lamp;
    bool isFire;
    float strength;
    float flicker01;
    float _distance;
    float normD;
    float win;
    float falloff;
    float nearBulb;
    float raw;
};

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
Texture2D<float4> worldDepthMap : register(t7, space2);
SamplerState _worldDepthMap_sampler : register(s7, space2);
Texture2D<float4> worldBackDepthMap : register(t8, space2);
SamplerState _worldBackDepthMap_sampler : register(s8, space2);
Texture2D<float4> contactMap : register(t4, space2);
SamplerState _contactMap_sampler : register(s4, space2);
Texture2D<float4> voxelMap : register(t9, space2);
SamplerState _voxelMap_sampler : register(s9, space2);
Texture2D<float4> heightMap : register(t2, space2);
SamplerState _heightMap_sampler : register(s2, space2);
Texture2D<float4> sceneColorMap : register(t11, space2);
SamplerState _sceneColorMap_sampler : register(s11, space2);
Texture2D<float4> objectAoMap : register(t12, space2);
SamplerState _objectAoMap_sampler : register(s12, space2);
Texture2D<float4> seasonalSurface : register(t5, space2);
SamplerState _seasonalSurface_sampler : register(s5, space2);
Texture2D<float4> builtSurfaceMap : register(t13, space2);
SamplerState _builtSurfaceMap_sampler : register(s13, space2);
Texture2D<float4> simMaskMap : register(t10, space2);
SamplerState _simMaskMap_sampler : register(s10, space2);

static float4 gl_FragCoord;
static float4 light;
static float4 layers;

struct SPIRV_Cross_Input
{
    float4 gl_FragCoord : SV_Position;
};

struct SPIRV_Cross_Output
{
    float4 light : SV_Target0;
    float4 layers : SV_Target1;
};

static float3 lampLight;
static float3 fireLight;
static float3 roomGlow;
static float maxNearBulb;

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
    bool _749 = rawDepth >= 1.0f;
    bool _764;
    if (_749)
    {
        bool _753 = dR2 >= 1.0f;
        bool _763;
        if (!_753)
        {
            _763 = abs(dL2 - dR2) >= 0.00179999996908009052276611328125f;
        }
        else
        {
            _763 = _753;
        }
        _764 = _763;
    }
    else
    {
        _764 = _749;
    }
    if (_764)
    {
        return rawDepth;
    }
    float dU2 = min(depthMap.Load(int3(clamp(fullPx - int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx - int2(0, s2), int2(0, 0), limitPx), 0)).x);
    float dD2 = min(depthMap.Load(int3(clamp(fullPx + int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx + int2(0, s2), int2(0, 0), limitPx), 0)).x);
    if (rawDepth >= 1.0f)
    {
        bool _820 = max(dU2, dD2) < 1.0f;
        bool _828;
        if (_820)
        {
            _828 = abs(dU2 - dD2) < 0.00179999996908009052276611328125f;
        }
        else
        {
            _828 = _820;
        }
        if (_828)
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
    bool _911 = bridge < 1.0f;
    bool _919;
    if (_911)
    {
        _919 = (rawDepth - bridge) > 0.000349999987520277500152587890625f;
    }
    else
    {
        _919 = _911;
    }
    return _919 ? bridge : rawDepth;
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
    float _445;
    if (terrain)
    {
        _445 = ((16.0f * key) - local.y) / 40.0f;
    }
    else
    {
        _445 = ((16.0f * key) - local.y) / 52.799999237060546875f;
    }
    float h = _445;
    float _468;
    if (terrain)
    {
        _468 = key;
    }
    else
    {
        _468 = key - (0.800000011920928955078125f * h);
    }
    float s = _468;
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
    int _1307;
    if ((orient & 1) == 0)
    {
        _1307 = int(ambient_drift.w + 0.5f);
    }
    else
    {
        _1307 = int(ambient_drift.z + 0.5f);
    }
    int hTiles = _1307;
    int margin = int(ambient_frame.w + 0.5f);
    int _1328;
    if (hTiles > 0)
    {
        _1328 = hTiles + (2 * margin);
    }
    else
    {
        _1328 = size.x;
    }
    return _1328;
}

int indoorStories(int2 size, int bandH)
{
    int _1344;
    if (size.x <= 1)
    {
        _1344 = 2;
    }
    else
    {
        _1344 = max(1, (size.y / (2 * bandH)));
    }
    return _1344;
}

int4 indoorData(int2 at, int row, int width, int bandH)
{
    bool _1394 = width <= 1;
    bool _1401;
    if (!_1394)
    {
        _1401 = at.x < 0;
    }
    else
    {
        _1401 = _1394;
    }
    bool _1408;
    if (!_1401)
    {
        _1408 = at.y < 0;
    }
    else
    {
        _1408 = _1401;
    }
    bool _1416;
    if (!_1408)
    {
        _1416 = at.x >= width;
    }
    else
    {
        _1416 = _1408;
    }
    bool _1424;
    if (!_1416)
    {
        _1424 = at.y >= bandH;
    }
    else
    {
        _1424 = _1416;
    }
    if (_1424)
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
    uint _1616_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1616_dummy_parameter));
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
    float _1644;
    if (code == 0)
    {
        _1644 = fallback;
    }
    else
    {
        _1644 = (ambient_contact.w + (float(row) * 2.9500000476837158203125f)) + (float(code - 1) / 8.0f);
    }
    return _1644;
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
    bool _2134 = built.w > 0.100000001490116119384765625f;
    bool _2141;
    if (!_2134)
    {
        _2141 = built.x < 0.5f;
    }
    else
    {
        _2141 = _2134;
    }
    if (_2141)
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
    float _1155;
    if (ground < 1.0f)
    {
        _1155 = (((0.62000000476837158203125f - ground) / 0.0030000000260770320892333984375f) + ambient_view.w) * 27.7128124237060546875f;
    }
    else
    {
        _1155 = -100000.0f;
    }
    return _1155;
}

float terrainBaseClamped(float2 _point, float fallback)
{
    float2 size = ambient_drift.zw;
    bool _2370 = size.x <= 0.0f;
    bool _2377;
    if (!_2370)
    {
        _2377 = size.y <= 0.0f;
    }
    else
    {
        _2377 = _2370;
    }
    if (_2377)
    {
        return fallback;
    }
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2390;
    if (orientation == 1)
    {
        _2390 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2404;
        if (orientation == 2)
        {
            _2404 = size - _point;
        }
        else
        {
            float2 _2413;
            if (orientation == 3)
            {
                _2413 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2413 = _point;
            }
            _2404 = _2413;
        }
        _2390 = _2404;
    }
    float2 source = _2390;
    uint _2432_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2432_dummy_parameter));
    bool _2439 = mapSize.y >= (mapSize.x * 2);
    bool _2445;
    if (_2439)
    {
        _2445 = mapSize.x > 1;
    }
    else
    {
        _2445 = _2439;
    }
    int2 _2446;
    if (_2445)
    {
        _2446 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2446 = mapSize;
    }
    int2 baseSize = _2446;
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
    float2 _2230;
    if (orientation == 1)
    {
        _2230 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2244;
        if (orientation == 2)
        {
            _2244 = size - _point;
        }
        else
        {
            float2 _2253;
            if (orientation == 3)
            {
                _2253 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2253 = _point;
            }
            _2244 = _2253;
        }
        _2230 = _2244;
    }
    float2 source = _2230;
    bool _2272 = any(bool2(source.x < 0.0f.xx.x, source.y < 0.0f.xx.y));
    bool _2280;
    if (!_2272)
    {
        _2280 = any(bool2(source.x >= size.x, source.y >= size.y));
    }
    else
    {
        _2280 = _2272;
    }
    if (_2280)
    {
        return fallback;
    }
    uint _2289_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2289_dummy_parameter));
    bool _2296 = mapSize.y >= (mapSize.x * 2);
    bool _2302;
    if (_2296)
    {
        _2302 = mapSize.x > 1;
    }
    else
    {
        _2302 = _2296;
    }
    int2 _2303;
    if (_2302)
    {
        _2303 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2303 = mapSize;
    }
    int2 baseSize = _2303;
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
    float _3551;
    if (slope > 0.100000001490116119384765625f)
    {
        _3551 = max(0.0f, (z - ground) / ((slope * 4.0f) / 3.0f));
    }
    else
    {
        _3551 = 0.0f;
    }
    return _3551;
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
    float3 _1172;
    if (lift.z > 0.5f)
    {
        _1172 = float3(1.25f, 1.25f, 1.0f) * lift.y;
    }
    else
    {
        _1172 = 0.0f.xxx;
    }
    return _1172;
}

int indoorStories()
{
    uint _1361_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1361_dummy_parameter));
    int2 param = size;
    int2 param_1 = size;
    int param_2 = indoorBandH(param);
    return indoorStories(param_1, param_2);
}

float matchArchWall(float3 rawHere, float2 sceneXY, float rawKey, float nSurfX, out float3 outWallPos, out float2 outWallN)
{
    outWallPos = rawHere;
    outWallN = 0.0f.xx;
    uint _2518_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _2518_dummy_parameter));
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
    float _2662;
    int _2710;
    int _2717;
    int _2739;
    float _2760;
    float _2882;
    float _2903;
    float2 _2923;
    float2 _2930;
    float2 _2941;
    float2 _2957;
    float2 _2968;
    float2 _2975;
    bool _3132;
    float _3293;
    for (int cy = 0; cy <= 1; cy++)
    {
        for (int cx = 0; cx <= 1; cx++)
        {
            int2 cell = baseCell + int2(cx, cy);
            bool _2611 = cell.x < 0;
            bool _2618;
            if (!_2611)
            {
                _2618 = cell.y < 0;
            }
            else
            {
                _2618 = _2611;
            }
            bool _2627;
            if (!_2618)
            {
                _2627 = cell.x >= mSize.x;
            }
            else
            {
                _2627 = _2618;
            }
            bool _2635;
            if (!_2627)
            {
                _2635 = cell.y >= bandH;
            }
            else
            {
                _2635 = _2627;
            }
            if (_2635)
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
                _2662 = terrainBaseAt(param_11, param_12);
            }
            else
            {
                _2662 = ambient_contact.w + (float(baseCode - 1) / 8.0f);
            }
            float base0 = _2662;
            int rBase = clamp(int(floor((shifted.z - base0) / 2.9500000476837158203125f)), 0, stories - 1);
            int wBits = 0;
            for (int rOff = 0; rOff <= 2; rOff++)
            {
                if (rOff == 0)
                {
                    _2710 = rBase;
                }
                else
                {
                    if (rOff == 1)
                    {
                        _2717 = rBase - 1;
                    }
                    else
                    {
                        _2717 = rBase + 1;
                    }
                    _2710 = _2717;
                }
                int r = _2710;
                if ((r < 0) || (r >= stories))
                {
                    continue;
                }
                if (r == 0)
                {
                    _2739 = baseCode;
                }
                else
                {
                    int2 param_13 = cell;
                    int param_14 = 1;
                    int param_15 = r;
                    int2 param_16 = mSize;
                    int param_17 = bandH;
                    int param_18 = stories;
                    _2739 = maskCatFast(param_13, param_14, param_15, param_16, param_17, param_18);
                }
                int rowCode = _2739;
                if (rowCode == 0)
                {
                    _2760 = base0 + (float(r) * 2.9500000476837158203125f);
                }
                else
                {
                    _2760 = (ambient_contact.w + (float(r) * 2.9500000476837158203125f)) + (float(rowCode - 1) / 8.0f);
                }
                float floorZ = _2760;
                bool _2786 = shifted.z < (floorZ - 0.1599999964237213134765625f);
                bool _2797;
                if (!_2786)
                {
                    _2797 = shifted.z > ((floorZ + 2.9500000476837158203125f) + 0.07999999821186065673828125f);
                }
                else
                {
                    _2797 = _2786;
                }
                if (_2797)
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
                bool2 _2877 = (d <= 1).xx;
                float2 wn = float2(_2877.x ? float2(1.0f, 0.0f).x : float2(0.0f, 1.0f).x, _2877.y ? float2(1.0f, 0.0f).y : float2(0.0f, 1.0f).y);
                if (d <= 1)
                {
                    _2882 = clamp(atS.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _2882 = clamp(atS.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pS = _2882;
                if (d <= 1)
                {
                    _2903 = clamp(atR.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _2903 = clamp(atR.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pR = _2903;
                if (d == 0)
                {
                    _2923 = cMin;
                }
                else
                {
                    if (d == 1)
                    {
                        _2930 = float2(cMax.x, cMin.y);
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _2941 = cMin;
                        }
                        else
                        {
                            _2941 = float2(cMin.x, cMax.y);
                        }
                        _2930 = _2941;
                    }
                    _2923 = _2930;
                }
                float2 segA = _2923;
                if (d == 0)
                {
                    _2957 = float2(cMin.x, cMax.y);
                }
                else
                {
                    if (d == 1)
                    {
                        _2968 = cMax;
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _2975 = float2(cMax.x, cMin.y);
                        }
                        else
                        {
                            _2975 = cMax;
                        }
                        _2968 = _2975;
                    }
                    _2957 = _2968;
                }
                float2 segB = _2957;
                float2 clS = lerp(segA, segB, pS.xx);
                float2 clR = lerp(segA, segB, pR.xx);
                float dS = length(atS - clS);
                float dR = length(atR - clR);
                bool useR = (dot(atR - clR, wn) >= (-0.0199999995529651641845703125f)) && (dR < dS);
                float dist = useR ? dR : dS;
                float w = 1.0f - smoothstep(0.07999999821186065673828125f, 0.1599999964237213134765625f, dist);
                if (w > 0.0f)
                {
                    bool2 _3039 = useR.xx;
                    float2 closest = float2(_3039.x ? clR.x : clS.x, _3039.y ? clR.y : clS.y);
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
                            _3132 = (column > 0.0f) || (column < (-1.0f));
                        }
                        else
                        {
                            _3132 = (column < 0.0f) || (column > 1.0f);
                        }
                        bestOverhangs = _3132;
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
                    bool2 _3250 = useR_1.xx;
                    float2 closest_1 = float2(_3250.x ? clR_1.x : clS_1.x, _3250.y ? clR_1.y : clS_1.y);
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
                        _3293 = (camDelta_1 < (-0.20000000298023223876953125f)) ? 0.449999988079071044921875f : 0.14000000059604644775390625f;
                    }
                    else
                    {
                        _3293 = 0.0f;
                    }
                    float endPen_1 = _3293;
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
                    bool2 _3432 = useR_2.xx;
                    float2 closest_2 = float2(_3432.x ? clR_2.x : clS_2.x, _3432.y ? clR_2.y : clS_2.y);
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
    bool _1808 = max(n.x, n.y) > 0.89999997615814208984375f;
    bool _1819;
    if (_1808)
    {
        _1819 = max(abs(delta.x), abs(delta.y)) < 0.100000001490116119384765625f;
    }
    else
    {
        _1819 = _1808;
    }
    if (_1819)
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
    bool _4812 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _4822;
    if (!_4812)
    {
        _4822 = op0.x >= float(oSize.x);
    }
    else
    {
        _4822 = _4812;
    }
    bool _4831;
    if (!_4822)
    {
        _4831 = op0.y >= float(halfH);
    }
    else
    {
        _4831 = _4822;
    }
    if (_4831)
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
    bool _4896 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _4906;
    if (!_4896)
    {
        _4906 = op1.x >= float(oSize.x);
    }
    else
    {
        _4906 = _4896;
    }
    bool _4915;
    if (!_4906)
    {
        _4915 = op1.y >= float(halfH);
    }
    else
    {
        _4915 = _4906;
    }
    if (_4915)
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
    uint _1894_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _1894_dummy_parameter));
    int2 param = mSize;
    int bandH = indoorBandH(param);
    int2 param_1 = mSize;
    int param_2 = bandH;
    int stories = indoorStories(param_1, param_2);
    float2 cell = (lot.xy + ambient_frame.w.xx) - 0.5f.xx;
    int2 base = int2(floor(cell));
    float2 f = clamp(((frac(cell) - 0.5f.xx) / 0.20000000298023223876953125f.xx) + 0.5f.xx, 0.0f.xx, 1.0f.xx);
    float sum = 0.0f;
    float _1944;
    float _1957;
    float2 _2091;
    float2 _2097;
    for (int i = 0; i < 4; i++)
    {
        if ((i & 1) == 1)
        {
            _1944 = f.x;
        }
        else
        {
            _1944 = 1.0f - f.x;
        }
        if ((i >> 1) == 1)
        {
            _1957 = f.y;
        }
        else
        {
            _1957 = 1.0f - f.y;
        }
        float weight = _1944 * _1957;
        int2 at = base + int2(i & 1, i >> 1);
        int2 param_3 = at;
        int param_4 = 0;
        int param_5 = mSize.x;
        int param_6 = bandH;
        int4 data = indoorData(param_3, param_4, param_5, param_6);
        bool _1987 = i == 0;
        bool _1994;
        if (_1987)
        {
            int4 param_7 = data;
            _1994 = structureDistance(param_7) >= 2;
        }
        else
        {
            _1994 = _1987;
        }
        if (_1994)
        {
            return 0.0f;
        }
        int baseCode = data.y;
        bool _2002 = baseCode == 0;
        bool _2010;
        if (!_2002)
        {
            _2010 = (data.w & 2) == 0;
        }
        else
        {
            _2010 = _2002;
        }
        if (_2010)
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
            _2091 = float2(1.0f, -1.0f);
        }
        else
        {
            if (part == 2)
            {
                _2097 = float2(-1.0f, 1.0f);
            }
            else
            {
                bool2 _2103 = (part == 3).xx;
                _2097 = float2(_2103.x ? (-1.0f).xx.x : 1.0f.xx.x, _2103.y ? (-1.0f).xx.y : 1.0f.xx.y);
            }
            _2091 = _2097;
        }
        float2 toward = _2091;
        sum += (weight * smoothstep(-0.0599999986588954925537109375f, 0.0599999986588954925537109375f, dot(((lot.xy + ambient_frame.w.xx) - float2(at)) - 0.5f.xx, toward)));
    }
    return sum;
}

float3 groundLampNormal(float2 pixel, float3 fallback)
{
    float scale = max(ambient_view.z, 0.25f);
    float radius = max(2.0f, round(12.0f * scale));
    float2 h = float2(radius, 0.0f);
    float2 param = pixel - h;
    float l = groundAt(param);
    float2 param_1 = pixel + h;
    float r = groundAt(param_1);
    float2 param_2 = pixel - h.yx;
    float u = groundAt(param_2);
    float2 param_3 = pixel + h.yx;
    float d = groundAt(param_3);
    if (min(min(l, r), min(u, d)) < (-10000.0f))
    {
        return fallback;
    }
    return normalize(float3(l - r, u - d, (2.0f * radius) / scale));
}

uint2 lampsAt(float2 pixel)
{
    int2 tile = clamp(int2(pixel * (32.0f.xx / ambient_extent.xy)), int2(0, 0), int2(31, 31));
    return ambient_lampAxes[tile.x].xy & ambient_lampAxes[tile.y].zw;
}

int nextLamp(inout uint2 lamps)
{
    int word = (lamps.x != 0u) ? 0 : 1;
    int index = int(firstbitlow(lamps[word])) + (word * 32);
    if (word == 0)
    {
        lamps.x &= (lamps.x - 1u);
    }
    else
    {
        lamps.y &= (lamps.y - 1u);
    }
    return index;
}

LampShade shadeLamp(int index, float3 pLamp, float3 lampNormal, bool steady)
{
    LampShade s;
    s.lamp = ambient_lamps[index];
    s.isFire = s.lamp.w < 0.0f;
    s.strength = abs(s.lamp.w);
    s.raw = 0.0f;
    float3 toLamp = float3(s.lamp.xy, s.lamp.z * 27.7128124237060546875f) - pLamp;
    s._distance = length(toLamp);
    s.flicker01 = 0.5f;
    if (s.isFire)
    {
        if (!steady)
        {
            float tFire = ambient_weather.z;
            float phase = dot(s.lamp.xy, float2(0.037000000476837158203125f, 0.0529999993741512298583984375f));
            float wave = ((0.5f * sin((tFire * 5.69999980926513671875f) + phase)) + (0.319999992847442626953125f * sin(((tFire * 11.30000019073486328125f) + (phase * 1.7000000476837158203125f)) + 1.10000002384185791015625f))) + (0.180000007152557373046875f * sin(((tFire * 19.1000003814697265625f) + (phase * 2.2999999523162841796875f)) + 2.400000095367431640625f));
            s.flicker01 = clamp(0.5f + (0.5f * wave), 0.0f, 1.0f);
        }
        s.strength *= (0.839999973773956298828125f + (0.300000011920928955078125f * s.flicker01));
    }
    float _8030;
    if (s.isFire)
    {
        _8030 = 1.41999995708465576171875f + (0.07999999821186065673828125f * s.flicker01);
    }
    else
    {
        _8030 = 1.35000002384185791015625f;
    }
    float lampReach = ambient_lamp.y * _8030;
    if (s._distance >= lampReach)
    {
        return s;
    }
    float3 direction = toLamp / max(s._distance, 9.9999997473787516355514526367188e-05f).xxx;
    s.normD = clamp(s._distance / max(lampReach, 9.9999997473787516355514526367188e-05f), 0.0f, 1.0f);
    s.win = clamp(1.0f - (s.normD * s.normD), 0.0f, 1.0f);
    s.falloff = (1.12000000476837158203125f * (s.win * s.win)) / (1.0f + ((11.0f * s.normD) * s.normD));
    s.nearBulb = 1.0f - smoothstep(14.0f, 34.0f, s._distance);
    float _8098;
    if (s.isFire)
    {
        _8098 = clamp((dot(lampNormal, direction) * 0.64999997615814208984375f) + 0.3499999940395355224609375f, 0.0f, 1.0f);
    }
    else
    {
        _8098 = clamp((dot(lampNormal, direction) * 0.7200000286102294921875f) + 0.2800000011920928955078125f, 0.0f, 1.0f);
    }
    float facing = _8098;
    s.raw = (s.strength * s.falloff) * lerp(facing, 1.0f, s.nearBulb);
    return s;
}

int4 indoorCell(int2 at, int row)
{
    uint _1451_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1451_dummy_parameter));
    int2 param = size;
    int bandH = indoorBandH(param);
    bool _1457 = row < 0;
    bool _1468;
    if (!_1457)
    {
        int2 param_1 = size;
        int param_2 = bandH;
        _1468 = row >= indoorStories(param_1, param_2);
    }
    else
    {
        _1468 = _1457;
    }
    if (_1468)
    {
        return int4(0, 0, 0, 0);
    }
    int2 param_3 = at;
    int param_4 = row;
    int param_5 = size.x;
    int param_6 = bandH;
    return indoorData(param_3, param_4, param_5, param_6);
}

bool inCellPart(int part, float2 localU)
{
    if (part == 0)
    {
        return true;
    }
    float2 _2194;
    if (part == 1)
    {
        _2194 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _2200;
        if (part == 2)
        {
            _2200 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _2206 = (part == 3).xx;
            _2200 = float2(_2206.x ? (-1.0f).xx.x : 1.0f.xx.x, _2206.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _2194 = _2200;
    }
    float2 toward = _2194;
    return dot(localU - 0.5f.xx, toward) >= 0.0f;
}

float lampFoundationVis(float3 here, float3 lampLot, float topZ)
{
    bool3 _5625 = (here.z < lampLot.z).xxx;
    float3 lo = float3(_5625.x ? here.x : lampLot.x, _5625.y ? here.y : lampLot.y, _5625.z ? here.z : lampLot.z);
    bool3 _5635 = (here.z < lampLot.z).xxx;
    float3 hi = float3(_5635.x ? lampLot.x : here.x, _5635.y ? lampLot.y : here.y, _5635.z ? lampLot.z : here.z);
    if (topZ < (-1000.0f))
    {
        return 1.0f;
    }
    float depth = topZ - lo.z;
    bool _5649 = depth < 0.0599999986588954925537109375f;
    bool _5658;
    if (!_5649)
    {
        _5658 = hi.z < (topZ + 0.0500000007450580596923828125f);
    }
    else
    {
        _5658 = _5649;
    }
    if (_5658)
    {
        return 1.0f;
    }
    float t = depth / (hi.z - lo.z);
    float2 dirXY = hi.xy - lo.xy;
    float lenXY = length(dirXY);
    float2 _5688;
    if (lenXY > 9.9999997473787516355514526367188e-05f)
    {
        _5688 = (dirXY / lenXY.xx) * 0.039999999105930328369140625f;
    }
    else
    {
        _5688 = 0.0f.xx;
    }
    float2 p = ((lo.xy + (dirXY * t)) + _5688) + ambient_frame.w.xx;
    int2 c = int2(floor(p));
    int2 param = c;
    int param_1 = 0;
    int4 slab = indoorCell(param, param_1);
    bool _5716 = (slab.z & 8) == 0;
    bool _5732;
    if (!_5716)
    {
        int param_2 = slab.y;
        int param_3 = 0;
        float param_4 = topZ - 1.0f;
        _5732 = abs(floorHeight(param_2, param_3, param_4) - topZ) > 0.20000000298023223876953125f;
    }
    else
    {
        _5732 = _5716;
    }
    bool _5747;
    if (!_5732)
    {
        int param_5 = slab.z & 7;
        float2 param_6 = p - float2(c);
        _5747 = !inCellPart(param_5, param_6);
    }
    else
    {
        _5747 = _5732;
    }
    if (_5747)
    {
        return 1.0f;
    }
    return 1.0f - smoothstep(0.0599999986588954925537109375f, 0.14000000059604644775390625f, depth);
}

float lampFloorVis(float3 here, float3 lampLot, float onFlatFloor)
{
    int2 param = int2(floor(here.xy + ambient_frame.w.xx));
    int param_1 = 0;
    float param_2 = -10000.0f;
    float hereFloor = floorAt(param, param_1, param_2);
    int2 param_3 = int2(floor(lampLot.xy + ambient_frame.w.xx));
    int param_4 = 0;
    float param_5 = -10000.0f;
    float lampFloor = floorAt(param_3, param_4, param_5);
    float3 param_6 = here;
    float3 param_7 = lampLot;
    float param_8 = (here.z < lampLot.z) ? lampFloor : hereFloor;
    float foundationVis = lampFoundationVis(param_6, param_7, param_8);
    if (foundationVis <= 0.00999999977648258209228515625f)
    {
        return 0.0f;
    }
    int stories = indoorStories();
    if (stories <= 1)
    {
        return foundationVis;
    }
    float zMin = min(here.z, lampLot.z);
    float base0 = max(hereFloor, lampFloor);
    if (base0 < (-1000.0f))
    {
        base0 = zMin;
    }
    float zMax = max(here.z, lampLot.z);
    float dz = here.z - lampLot.z;
    int sMin = max(1, int(floor(((zMin - base0) - 0.300000011920928955078125f) / 2.9500000476837158203125f)));
    int sMax = min((stories - 1), int(ceil(((zMax - base0) + 0.300000011920928955078125f) / 2.9500000476837158203125f)));
    float _5918;
    for (int s = sMin; s <= sMax; s++)
    {
        float nomZ = base0 + (float(s) * 2.9500000476837158203125f);
        bool _5877 = nomZ > (zMin + 0.0500000007450580596923828125f);
        bool _5884;
        if (_5877)
        {
            _5884 = nomZ < (zMax - 0.0500000007450580596923828125f);
        }
        else
        {
            _5884 = _5877;
        }
        bool between = _5884;
        bool _5887 = onFlatFloor > 0.5f;
        bool _5896;
        if (_5887)
        {
            _5896 = lampLot.z < (here.z - 0.20000000298023223876953125f);
        }
        else
        {
            _5896 = _5887;
        }
        bool _5905;
        if (_5896)
        {
            _5905 = abs(here.z - nomZ) < 0.23999999463558197021484375f;
        }
        else
        {
            _5905 = _5896;
        }
        bool underReceiverFloor = _5905;
        if ((!between) && (!underReceiverFloor))
        {
            continue;
        }
        if (abs(dz) > 9.9999997473787516355514526367188e-05f)
        {
            _5918 = clamp((nomZ - lampLot.z) / dz, 0.0f, 1.0f);
        }
        else
        {
            _5918 = 1.0f;
        }
        float t = _5918;
        float2 p = lerp(lampLot.xy, here.xy, t.xx) + ambient_frame.w.xx;
        int2 c = int2(floor(p));
        int2 param_9 = c;
        int param_10 = s;
        int4 slab = indoorCell(param_9, param_10);
        int param_11 = slab.y;
        int param_12 = s;
        float param_13 = nomZ;
        float slabZ = floorHeight(param_11, param_12, param_13);
        bool _5965 = slabZ > (zMin + 0.0500000007450580596923828125f);
        bool _5972;
        if (_5965)
        {
            _5972 = slabZ < (zMax - 0.0500000007450580596923828125f);
        }
        else
        {
            _5972 = _5965;
        }
        bool slabBetween = _5972;
        bool _5975 = onFlatFloor > 0.5f;
        bool _5983;
        if (_5975)
        {
            _5983 = lampLot.z < (slabZ - 0.20000000298023223876953125f);
        }
        else
        {
            _5983 = _5975;
        }
        bool _5992;
        if (_5983)
        {
            _5992 = abs(here.z - slabZ) < 0.23999999463558197021484375f;
        }
        else
        {
            _5992 = _5983;
        }
        bool slabUnderFloor = _5992;
        bool _5995 = slabBetween || slabUnderFloor;
        bool _6001;
        if (_5995)
        {
            _6001 = slab.y != 0;
        }
        else
        {
            _6001 = _5995;
        }
        bool _6014;
        if (_6001)
        {
            int param_14 = slab.z & 7;
            float2 param_15 = p - float2(c);
            _6014 = inCellPart(param_14, param_15);
        }
        else
        {
            _6014 = _6001;
        }
        if (_6014)
        {
            return 0.0f;
        }
    }
    return foundationVis;
}

bool clearSegment(int4 ground, float2 delta)
{
    int4 param = ground;
    return (max(abs(delta.x), abs(delta.y)) + 1.0099999904632568359375f) < float(structureDistance(param));
}

int cellRoom(int4 data, float2 localU)
{
    int room = data.x >> 1;
    int part = data.z & 7;
    if ((room == 0) || (part == 0))
    {
        return room;
    }
    float2 _1548;
    if (part == 1)
    {
        _1548 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _1556;
        if (part == 2)
        {
            _1556 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _1566 = (part == 3).xx;
            _1556 = float2(_1566.x ? (-1.0f).xx.x : 1.0f.xx.x, _1566.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _1548 = _1556;
    }
    float2 toward = _1548;
    return (dot(localU - 0.5f.xx, toward) >= 0.0f) ? room : 0;
}

int rayRoom(int2 cell, int4 ground, int row, float2 localU)
{
    bool _1582 = ground.y == 0;
    bool _1590;
    if (!_1582)
    {
        _1590 = (ground.w & 2) == 0;
    }
    else
    {
        _1590 = _1582;
    }
    if (_1590)
    {
        return 0;
    }
    int4 _1596;
    if (row == 0)
    {
        _1596 = ground;
    }
    else
    {
        int2 param = cell;
        int param_1 = row;
        _1596 = indoorCell(param, param_1);
    }
    int4 param_2 = _1596;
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

float lampWallVis(float3 here, float3 lampLot, float onFlatFloor, float2 horizN)
{
    float2 start = (here.xy + ambient_frame.w.xx) + (horizN * (0.14000000059604644775390625f * (1.0f - onFlatFloor)));
    float2 end = lampLot.xy + ambient_frame.w.xx;
    float2 deltaXY = end - start;
    float distXY = length(deltaXY);
    if (distXY < 0.07999999821186065673828125f)
    {
        return 1.0f;
    }
    uint _6058_dummy_parameter;
    int2 maskTexSize = int2(spvTextureSize(indoorMap, uint(0), _6058_dummy_parameter));
    int2 param = maskTexSize;
    int maskBandH = indoorBandH(param);
    int2 param_1 = maskTexSize;
    int param_2 = maskBandH;
    int stories = indoorStories(param_1, param_2);
    float2 direction = deltaXY / distXY.xx;
    float rise = (lampLot.z - here.z) / distXY;
    float topGuard = lerp(0.0f, 0.119999997317790985107421875f, onFlatFloor);
    int2 cell = int2(floor(start));
    int2 stepDir = int2(sign(direction));
    float2 safeDir = direction + (float2(bool2(direction.x == 0.0f.xx.x, direction.y == 0.0f.xx.y)) * 9.9999997473787516355514526367188e-06f);
    float2 stepDelta = abs(1.0f.xx / safeDir);
    float2 next = ((float2(cell) + max(float2(stepDir), 0.0f.xx)) - start) / safeDir;
    float maxT = distXY - 0.0500000007450580596923828125f;
    float vis = 1.0f;
    float tPrev = 0.0f;
    int2 param_3 = cell;
    int param_4 = 0;
    int param_5 = maskTexSize.x;
    int param_6 = maskBandH;
    int4 cellData = indoorData(param_3, param_4, param_5, param_6);
    int4 param_7 = cellData;
    float2 param_8 = deltaXY;
    if (clearSegment(param_7, param_8))
    {
        return 1.0f;
    }
    float _6212;
    int _6268;
    float _6289;
    float _6312;
    float _6388;
    int2 _6460;
    float2 _6538;
    for (int i = 0; i < 28; i++)
    {
        bool _6152 = cell.x < 0;
        bool _6158;
        if (_6152)
        {
            _6158 = stepDir.x <= 0;
        }
        else
        {
            _6158 = _6152;
        }
        bool _6173;
        if (!_6158)
        {
            bool _6166 = cell.x >= maskTexSize.x;
            bool _6172;
            if (_6166)
            {
                _6172 = stepDir.x >= 0;
            }
            else
            {
                _6172 = _6166;
            }
            _6173 = _6172;
        }
        else
        {
            _6173 = _6158;
        }
        bool _6186;
        if (!_6173)
        {
            bool _6179 = cell.y < 0;
            bool _6185;
            if (_6179)
            {
                _6185 = stepDir.y <= 0;
            }
            else
            {
                _6185 = _6179;
            }
            _6186 = _6185;
        }
        else
        {
            _6186 = _6173;
        }
        bool _6200;
        if (!_6186)
        {
            bool _6193 = cell.y >= maskBandH;
            bool _6199;
            if (_6193)
            {
                _6199 = stepDir.y >= 0;
            }
            else
            {
                _6199 = _6193;
            }
            _6200 = _6199;
        }
        else
        {
            _6200 = _6186;
        }
        if (_6200)
        {
            break;
        }
        bool alongX = next.x < next.y;
        if (alongX)
        {
            _6212 = next.x;
        }
        else
        {
            _6212 = next.y;
        }
        float t = _6212;
        float segEnd = min(t, maxT);
        int cellCode0 = cellData.y;
        if ((segEnd > tPrev) && (cellCode0 != 0))
        {
            float zMid = here.z + ((0.5f * (tPrev + segEnd)) * rise);
            float cellBase0 = ambient_contact.w + (float(cellCode0 - 1) / 8.0f);
            int rowCell = clamp(int(floor(((zMid - cellBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
            if (rowCell == 0)
            {
                _6268 = cellData.z;
            }
            else
            {
                int2 param_9 = cell;
                int param_10 = 2;
                int param_11 = rowCell;
                _6268 = maskCatAt(param_9, param_10, param_11);
            }
            int part = _6268 & 7;
            if (part != 0)
            {
                if (part <= 2)
                {
                    _6289 = direction.x - direction.y;
                }
                else
                {
                    _6289 = direction.x + direction.y;
                }
                float denom = _6289;
                if (abs(denom) > 9.9999997473787516355514526367188e-05f)
                {
                    if (part <= 2)
                    {
                        _6312 = ((start.y - float(cell.y)) - (start.x - float(cell.x))) / denom;
                    }
                    else
                    {
                        _6312 = ((1.0f - (start.x - float(cell.x))) - (start.y - float(cell.y))) / denom;
                    }
                    float tDiag = _6312;
                    bool _6352 = tDiag > max(tPrev, 0.02999999932944774627685546875f);
                    bool _6359;
                    if (_6352)
                    {
                        _6359 = tDiag <= (segEnd + 9.9999997473787516355514526367188e-05f);
                    }
                    else
                    {
                        _6359 = _6352;
                    }
                    if (_6359)
                    {
                        float2 uDiag = (start + (direction * tDiag)) - float2(cell);
                        bool _6375 = all(bool2(uDiag.x >= (-0.00999999977648258209228515625f).xx.x, uDiag.y >= (-0.00999999977648258209228515625f).xx.y));
                        bool _6382;
                        if (_6375)
                        {
                            _6382 = all(bool2(uDiag.x <= 1.0099999904632568359375f.xx.x, uDiag.y <= 1.0099999904632568359375f.xx.y));
                        }
                        else
                        {
                            _6382 = _6375;
                        }
                        if (_6382)
                        {
                            if (rowCell == 0)
                            {
                                _6388 = cellBase0;
                            }
                            else
                            {
                                int2 param_12 = cell;
                                int param_13 = rowCell;
                                float param_14 = cellBase0 + (float(rowCell) * 2.9500000476837158203125f);
                                _6388 = floorAt(param_12, param_13, param_14);
                            }
                            float floorH = _6388;
                            if (min(here.z, lampLot.z) < ((floorH + 2.9500000476837158203125f) - topGuard))
                            {
                                float relH = (here.z + (tDiag * rise)) - floorH;
                                float pen = 0.0500000007450580596923828125f + (0.02999999932944774627685546875f * tDiag);
                                float wallV = smoothstep(-0.039999999105930328369140625f, 0.039999999105930328369140625f, relH) * (1.0f - smoothstep(2.9500000476837158203125f - pen, 2.9500000476837158203125f + pen, relH));
                                vis = min(vis, 1.0f - wallV);
                                if (vis <= 0.00999999977648258209228515625f)
                                {
                                    return 0.0f;
                                }
                            }
                        }
                    }
                }
            }
        }
        if (t > maxT)
        {
            break;
        }
        if (alongX)
        {
            _6460 = int2(stepDir.x, 0);
        }
        else
        {
            _6460 = int2(0, stepDir.y);
        }
        int2 to = cell + _6460;
        int2 param_15 = to;
        int param_16 = 0;
        int param_17 = maskTexSize.x;
        int param_18 = maskBandH;
        int4 toData = indoorData(param_15, param_16, param_17, param_18);
        int toCode0 = toData.y;
        bool _6486 = t > 0.02999999932944774627685546875f;
        bool _6496;
        if (_6486)
        {
            _6496 = ((cellData.w | toData.w) & 2) != 0;
        }
        else
        {
            _6496 = _6486;
        }
        bool _6503;
        if (_6496)
        {
            _6503 = (cellCode0 | toCode0) != 0;
        }
        else
        {
            _6503 = _6496;
        }
        if (_6503)
        {
            float zCross = here.z + (t * rise);
            int param_19 = cellCode0;
            int param_20 = toCode0;
            float base0 = wallBase(param_19, param_20);
            int row = clamp(int(floor(((zCross - base0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
            float2 crossing = start + (direction * t);
            if (alongX)
            {
                _6538 = float2(float(stepDir.x), 0.0f);
            }
            else
            {
                _6538 = float2(0.0f, float(stepDir.y));
            }
            float2 edgeStep = _6538;
            int2 param_21 = cell;
            int4 param_22 = cellData;
            int param_23 = row;
            float2 param_24 = (crossing - float2(cell)) - (edgeStep * 0.00999999977648258209228515625f);
            int roomA = rayRoom(param_21, param_22, param_23, param_24);
            int2 param_25 = to;
            int4 param_26 = toData;
            int param_27 = row;
            float2 param_28 = (crossing - float2(to)) + (edgeStep * 0.00999999977648258209228515625f);
            int roomB = rayRoom(param_25, param_26, param_27, param_28);
            bool _6585 = roomA != roomB;
            bool _6593;
            if (_6585)
            {
                _6593 = (roomA > 0) || (roomB > 0);
            }
            else
            {
                _6593 = _6585;
            }
            if (_6593)
            {
                int2 param_29 = cell;
                int2 param_30 = to;
                int param_31 = row;
                float param_32 = base0;
                float floorH_1 = wallFloorAt(param_29, param_30, param_31, param_32);
                if (min(here.z, lampLot.z) < ((floorH_1 + 2.9500000476837158203125f) - topGuard))
                {
                    float relH_1 = zCross - floorH_1;
                    float pen_1 = 0.0500000007450580596923828125f + (0.02999999932944774627685546875f * t);
                    float wallV_1 = smoothstep(-0.039999999105930328369140625f, 0.039999999105930328369140625f, relH_1) * (1.0f - smoothstep(2.9500000476837158203125f - pen_1, 2.9500000476837158203125f + pen_1, relH_1));
                    vis = min(vis, 1.0f - wallV_1);
                    if (vis <= 0.00999999977648258209228515625f)
                    {
                        return 0.0f;
                    }
                }
            }
        }
        cell = to;
        cellData = toData;
        tPrev = t;
        if (alongX)
        {
            next.x += stepDelta.x;
        }
        else
        {
            next.y += stepDelta.y;
        }
    }
    return vis;
}

float2 sceneOf(float3 q)
{
    return float2(32.0f * (q.x - q.y), (16.0f * (q.x + q.y)) - (40.0f * q.z)) + ambient_frame.xy;
}

int lampSampleMode(float3 q, float3 lampLot, bool isFire)
{
    float xy = length(q.xy - lampLot.xy);
    if (isFire)
    {
        return int(xy >= 0.449999988079071044921875f);
    }
    if (xy >= 0.4199999868869781494140625f)
    {
        return 1;
    }
    return (q.z > (lampLot.z - 0.5f)) ? 0 : 2;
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

bool voxelColumnOverlap(float2 xy, float qMinZ, float qMaxZ, int size, float2 lotSz, inout int2 cachedCell, inout int4 cachedBounds)
{
    bool _4055 = xy.x < (-0.449999988079071044921875f);
    bool _4062;
    if (!_4055)
    {
        _4062 = xy.y < (-0.449999988079071044921875f);
    }
    else
    {
        _4062 = _4055;
    }
    bool _4072;
    if (!_4062)
    {
        _4072 = xy.x > (lotSz.x + 0.449999988079071044921875f);
    }
    else
    {
        _4072 = _4062;
    }
    bool _4082;
    if (!_4072)
    {
        _4082 = xy.y > (lotSz.y + 0.449999988079071044921875f);
    }
    else
    {
        _4082 = _4072;
    }
    if (_4082)
    {
        return false;
    }
    float2 param = xy;
    int param_1 = size;
    int2 cell = voxelCell(param, param_1);
    int2 delta = abs(cell - cachedCell);
    bool _4099 = cachedBounds.x == 0;
    bool _4110;
    if (_4099)
    {
        _4110 = max(delta.x, delta.y) < cachedBounds.y;
    }
    else
    {
        _4110 = _4099;
    }
    if (_4110)
    {
        return false;
    }
    int2 param_2 = cell;
    int2 param_3 = cachedCell;
    int4 param_4 = cachedBounds;
    int4 _4121 = voxelColumn(param_2, param_3, param_4);
    cachedCell = param_3;
    cachedBounds = param_4;
    int4 bounds = _4121;
    bool _4126 = bounds.x == 0;
    bool _4140;
    if (!_4126)
    {
        _4140 = qMinZ > ((float(bounds.x - 1) * 0.125f) - 3.61999988555908203125f);
    }
    else
    {
        _4140 = _4126;
    }
    if (_4140)
    {
        return false;
    }
    bool _4146 = bounds.y > 0;
    bool _4158;
    if (_4146)
    {
        _4158 = qMaxZ < ((float(bounds.y - 1) * 0.125f) - 4.38000011444091796875f);
    }
    else
    {
        _4158 = _4146;
    }
    if (_4158)
    {
        return false;
    }
    bool _4164 = bounds.z == 0;
    bool _4176;
    if (!_4164)
    {
        _4176 = qMinZ > ((float(bounds.z - 1) * 0.125f) - 3.61999988555908203125f);
    }
    else
    {
        _4176 = _4164;
    }
    if (_4176)
    {
        bool _4181 = bounds.w == 0;
        bool _4193;
        if (!_4181)
        {
            _4193 = qMaxZ < ((float(bounds.w - 1) * 0.125f) - 4.38000011444091796875f);
        }
        else
        {
            _4193 = _4181;
        }
        if (_4193)
        {
            return false;
        }
    }
    return true;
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
    bool _4263 = maxR < 0.5f;
    bool _4274;
    if (!_4263)
    {
        _4274 = (maxR - 14.8999996185302734375f) < (kMin - pad);
    }
    else
    {
        _4274 = _4263;
    }
    if (_4274)
    {
        return 0.0f;
    }
    float4 gG = 0.0f.xxxx;
    bool _4284 = (kMin - pad) < (-15.0f);
    bool _4304;
    if (!_4284)
    {
        float4 param = floor(gR + 0.5f.xxxx) - 16.0f.xxxx;
        float param_1 = kMin - pad;
        float param_2 = kMin + kTop;
        _4304 = hullNeedsFraction(param, param_1, param_2);
    }
    else
    {
        _4304 = _4284;
    }
    if (_4304)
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
    bool _4512 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _4522;
    if (!_4512)
    {
        _4522 = op0.x >= float(oSize.x);
    }
    else
    {
        _4522 = _4512;
    }
    bool _4531;
    if (!_4522)
    {
        _4531 = op0.y >= float(halfH);
    }
    else
    {
        _4531 = _4522;
    }
    if (_4531)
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
    bool _4619 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _4629;
    if (!_4619)
    {
        _4629 = op1.x >= float(oSize.x);
    }
    else
    {
        _4629 = _4619;
    }
    bool _4638;
    if (!_4629)
    {
        _4638 = op1.y >= float(halfH);
    }
    else
    {
        _4638 = _4629;
    }
    if (_4638)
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
    float2 _5379 = (-marginPx).xx;
    bool _5381 = any(bool2(op0Mid.x < _5379.x, op0Mid.y < _5379.y));
    bool _5393;
    if (!_5381)
    {
        _5393 = op0Mid.x >= (float(oSize.x) + marginPx);
    }
    else
    {
        _5393 = _5381;
    }
    bool _5404;
    if (!_5393)
    {
        _5404 = op0Mid.y >= (float(halfH) + marginPx);
    }
    else
    {
        _5404 = _5393;
    }
    if (_5404)
    {
        return;
    }
    float3 qBMid = float3(lotSz.y - qMid.y, qMid.x, qMid.z);
    float2 op1Mid = float2(((qBMid.x - qBMid.y) + lotSz.x) * 16.0f, (((qBMid.x + qBMid.y) * 8.0f) - (qBMid.z * 20.0f)) + topMarginHalf);
    float2 _5445 = (-marginPx).xx;
    bool _5447 = any(bool2(op1Mid.x < _5445.x, op1Mid.y < _5445.y));
    bool _5459;
    if (!_5447)
    {
        _5459 = op1Mid.x >= (float(oSize.x) + marginPx);
    }
    else
    {
        _5459 = _5447;
    }
    bool _5470;
    if (!_5459)
    {
        _5470 = op1Mid.y >= (float(halfH) + marginPx);
    }
    else
    {
        _5470 = _5459;
    }
    if (_5470)
    {
        return;
    }
    float3 halfStepQ = dQ * 0.5f;
    if (rTiles <= 0.048000000417232513427734375f)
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
    float3 offA = (uScaled * 0.560000002384185791015625f) + (vScaled * 0.23999999463558197021484375f);
    float3 offB = ((-uScaled) * 0.23999999463558197021484375f) + (vScaled * 0.560000002384185791015625f);
    float3 _5559[4] = { -offA, -offB, offB, offA };
    float3 offsets[4] = _5559;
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
        float4 _5608 = min(laneLit, (1.0f - occ).xxxx);
        int4 _5611 = i.xxxx;
        bool4 _5612 = bool4(int4(0, 1, 2, 3).x == _5611.x, int4(0, 1, 2, 3).y == _5611.y, int4(0, 1, 2, 3).z == _5611.z, int4(0, 1, 2, 3).w == _5611.w);
        laneLit = float4(_5612.x ? _5608.x : laneLit.x, _5612.y ? _5608.y : laneLit.y, _5612.z ? _5608.z : laneLit.z, _5612.w ? _5608.w : laneLit.w);
    }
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

float dynamicSimOccInterval(float2 wp, float2 wSize, float kMin, float kMax, float pad)
{
    bool _5008 = any(bool2(wp.x < 0.5f.xx.x, wp.y < 0.5f.xx.y));
    bool _5018;
    if (!_5008)
    {
        float2 _5015 = wSize - 0.5f.xx;
        _5018 = any(bool2(wp.x >= _5015.x, wp.y >= _5015.y));
    }
    else
    {
        _5018 = _5008;
    }
    if (_5018)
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
    float4 valid = step(wFront, 0.99989998340606689453125f.xxxx) * step(9.9999997473787516355514526367188e-05f.xxxx, wBack);
    float4 fKey = (0.62000000476837158203125f.xxxx - wFront) / 0.0030000000260770320892333984375f.xxxx;
    float4 bKey = (0.62000000476837158203125f.xxxx - wBack) / 0.0030000000260770320892333984375f.xxxx;
    float4 inSim = (valid * smoothstep((-pad).xxxx, 0.0500000007450580596923828125f.xxxx, fKey - kMin.xxxx)) * smoothstep((-pad).xxxx, 0.0500000007450580596923828125f.xxxx, kMax.xxxx - bKey);
    float2 f = frac(wp - 0.5f.xx);
    return lerp(lerp(inSim.w, inSim.z, f.x), lerp(inSim.x, inSim.y, f.x), f.y);
}

void stepSimCone2(float3 qMid, float3 dQ, float pad, float rPx, float2 sunPerp, float distFade, float2 wSize, inout float2 simLaneLit)
{
    if (ambient_shadowView.w <= 0.5f)
    {
        return;
    }
    float2 sceneMid = float2(32.0f * (qMid.x - qMid.y), (16.0f * (qMid.x + qMid.y)) - (40.0f * qMid.z)) + ambient_frame.xy;
    float2 wpMid = ambient_shadowView.xy + (sceneMid * ambient_shadowView.z);
    float rBound = (0.5f * rPx) + 2.0f;
    bool _5162 = wpMid.x < (ambient_dynShadowBounds.x - rBound);
    bool _5173;
    if (!_5162)
    {
        _5173 = wpMid.y < (ambient_dynShadowBounds.y - rBound);
    }
    else
    {
        _5173 = _5162;
    }
    bool _5184;
    if (!_5173)
    {
        _5184 = wpMid.x > (ambient_dynShadowBounds.z + rBound);
    }
    else
    {
        _5184 = _5173;
    }
    bool _5195;
    if (!_5184)
    {
        _5195 = wpMid.y > (ambient_dynShadowBounds.w + rBound);
    }
    else
    {
        _5195 = _5184;
    }
    if (_5195)
    {
        return;
    }
    bool _5203 = any(bool2(wpMid.x < (-3.0f).xx.x, wpMid.y < (-3.0f).xx.y));
    bool _5213;
    if (!_5203)
    {
        float2 _5210 = wSize + 3.0f.xx;
        _5213 = any(bool2(wpMid.x >= _5210.x, wpMid.y >= _5210.y));
    }
    else
    {
        _5213 = _5203;
    }
    if (_5213)
    {
        return;
    }
    float2 param = wpMid;
    float2 param_1 = wSize;
    if (!coversCaster(param, param_1))
    {
        return;
    }
    float kMid = (qMid.x + qMid.y) + (0.800000011920928955078125f * qMid.z);
    float dkHalf = 0.5f * abs((dQ.x + dQ.y) + (0.800000011920928955078125f * dQ.z));
    float kMin = kMid - dkHalf;
    float kMax = kMid + dkHalf;
    if (rPx <= 1.25f)
    {
        if (max(simLaneLit.x, simLaneLit.y) > 0.006000000052154064178466796875f)
        {
            float2 param_2 = wpMid;
            float2 param_3 = wSize;
            float param_4 = kMin;
            float param_5 = kMax;
            float param_6 = pad;
            float occ = dynamicSimOccInterval(param_2, param_3, param_4, param_5, param_6) * distFade;
            simLaneLit = min(simLaneLit, (1.0f - occ).xx);
        }
        return;
    }
    float2 off = sunPerp * (0.449999988079071044921875f * rPx);
    if (simLaneLit.x > 0.006000000052154064178466796875f)
    {
        float2 param_7 = wpMid - off;
        float2 param_8 = wSize;
        float param_9 = kMin;
        float param_10 = kMax;
        float param_11 = pad;
        float occ0 = dynamicSimOccInterval(param_7, param_8, param_9, param_10, param_11) * distFade;
        simLaneLit.x = min(simLaneLit.x, 1.0f - occ0);
    }
    if (simLaneLit.y > 0.006000000052154064178466796875f)
    {
        float2 param_12 = wpMid + off;
        float2 param_13 = wSize;
        float param_14 = kMin;
        float param_15 = kMax;
        float param_16 = pad;
        float occ1 = dynamicSimOccInterval(param_12, param_13, param_14, param_15, param_16) * distFade;
        simLaneLit.y = min(simLaneLit.y, 1.0f - occ1);
    }
}

float2 hiddenAtWorld(float2 wp, float key, float2 wSize, float shellDepth, float frontSoft)
{
    bool _3569 = any(bool2(wp.x < 1.0f.xx.x, wp.y < 1.0f.xx.y));
    bool _3579;
    if (!_3569)
    {
        float2 _3576 = wSize - 1.0f.xx;
        _3579 = any(bool2(wp.x >= _3576.x, wp.y >= _3576.y));
    }
    else
    {
        _3579 = _3569;
    }
    if (_3579)
    {
        return 0.0f.xx;
    }
    float2 uv = wp / wSize;
    float4 wFront = worldDepthMap.GatherRed(_worldDepthMap_sampler, uv);
    if (min(min(wFront.x, wFront.y), min(wFront.z, wFront.w)) >= 0.99989998340606689453125f)
    {
        return 0.0f.xx;
    }
    float2 f = frac(wp - 0.5f.xx);
    float backSoft = max(0.12999999523162841796875f, 0.4799999892711639404296875f * shellDepth);
    float4 vFront = step(wFront, 0.99989998340606689453125f.xxxx);
    float4 bFront = ((0.62000000476837158203125f.xxxx - wFront) / 0.0030000000260770320892333984375f.xxxx) - key.xxxx;
    float4 vis = (vFront * smoothstep((0.37999999523162841796875f * shellDepth).xxxx, (0.819999992847442626953125f * shellDepth).xxxx, bFront)) * (1.0f.xxxx - smoothstep(1.85000002384185791015625f.xxxx, 2.75f.xxxx, bFront));
    float4 shlF = (vFront * clamp((bFront + (0.550000011920928955078125f * frontSoft).xxxx) / frontSoft.xxxx, 0.0f.xxxx, 1.0f.xxxx)) * clamp((shellDepth.xxxx - bFront) / backSoft.xxxx, 0.0f.xxxx, 1.0f.xxxx);
    float4 shl = shlF;
    if (min(min(shlF.x, shlF.y), min(shlF.z, shlF.w)) < 0.9900000095367431640625f)
    {
        float4 wBack = worldBackDepthMap.GatherRed(_worldBackDepthMap_sampler, uv);
        float4 vBack = step(9.9999997473787516355514526367188e-05f.xxxx, wBack) * step(wBack, 0.99989998340606689453125f.xxxx);
        float4 bBack = ((0.62000000476837158203125f.xxxx - wBack) / 0.0030000000260770320892333984375f.xxxx) - key.xxxx;
        float4 shlB = (vBack * clamp((bBack + (0.550000011920928955078125f * frontSoft).xxxx) / frontSoft.xxxx, 0.0f.xxxx, 1.0f.xxxx)) * clamp((shellDepth.xxxx - bBack) / backSoft.xxxx, 0.0f.xxxx, 1.0f.xxxx);
        shl = max(shlF, shlB);
    }
    return float2(lerp(lerp(vis.w, vis.z, f.x), lerp(vis.x, vis.y, f.x), f.y), lerp(lerp(shl.w, shl.z, f.x), lerp(shl.x, shl.y, f.x), f.y));
}

float2 hiddenAtSoft(float3 q, float spreadPx, float2 rayPerp, float2 rayDirPx, float keyPerPx, float shellDepth, float frontSoft, float2 diskJitter)
{
    float2 scene = float2(32.0f * (q.x - q.y), (16.0f * (q.x + q.y)) - (40.0f * q.z)) + ambient_frame.xy;
    float key = (q.x + q.y) + (0.800000011920928955078125f * q.z);
    if (ambient_shadowView.w > 0.5f)
    {
        uint _3823_dummy_parameter;
        float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _3823_dummy_parameter)));
        float2 wp = ambient_shadowView.xy + (scene * ambient_shadowView.z);
        float w1 = smoothstep(0.25f, 1.0f, spreadPx);
        float r = spreadPx * w1;
        float2 off = (rayPerp * (diskJitter.x * r)) + (rayDirPx * ((diskJitter.y * 0.7799999713897705078125f) * r));
        float kOff = keyPerPx * ((diskJitter.y * 0.7799999713897705078125f) * r);
        float2 param = wp + off;
        float param_1 = key + kOff;
        float2 param_2 = wSize;
        float param_3 = shellDepth;
        float param_4 = frontSoft;
        return hiddenAtWorld(param, param_1, param_2, param_3, param_4);
    }
    float2 pixel = floor(ambient_view.xy + (scene * ambient_view.z)) + 0.5f.xx;
    bool _3895 = any(bool2(pixel.x < 0.0f.xx.x, pixel.y < 0.0f.xx.y));
    bool _3904;
    if (!_3895)
    {
        _3904 = pixel.x >= ambient_extent.x;
    }
    else
    {
        _3904 = _3895;
    }
    bool _3913;
    if (!_3904)
    {
        _3913 = pixel.y >= ambient_extent.y;
    }
    else
    {
        _3913 = _3904;
    }
    if (_3913)
    {
        return float2(1.0f, 0.0f);
    }
    float depth = depthMap.Load(int3(int2(pixel), 0)).x;
    if (depth < 1.0f)
    {
        float behind = ((0.62000000476837158203125f - depth) / 0.0030000000260770320892333984375f) - key;
        float backSoft = max(0.14000000059604644775390625f, 0.4799999892711639404296875f * shellDepth);
        return float2(clamp((behind + 0.0599999986588954925537109375f) / 0.180000007152557373046875f, 0.0f, 1.0f), clamp((behind + (0.550000011920928955078125f * frontSoft)) / frontSoft, 0.0f, 1.0f) * clamp((shellDepth - behind) / backSoft, 0.0f, 1.0f));
    }
    float ground = groundMap.Load(int3(int2(pixel), 0)).x;
    if (ground >= 1.0f)
    {
        return 0.0f.xx;
    }
    float2 param_5 = scene;
    float param_6 = ((0.62000000476837158203125f - ground) / 0.0030000000260770320892333984375f) + ambient_view.w;
    bool param_7 = true;
    float2 param_8 = ambient_frame.xy;
    float3 lot = lotPoint(param_5, param_6, param_7, param_8);
    return float2(clamp(((((lot.x + lot.y) + (0.800000011920928955078125f * lot.z)) - key) + 0.4000000059604644775390625f) / 0.300000011920928955078125f, 0.0f, 1.0f), 0.0f);
}

float lampMarch(float3 here, float3 snowOffset, float3 lampLot, float onFlatFloor, float isVertical, float nUp, float2 horizN, bool isFire, float onSim)
{
    float3 origin = here + float3(horizN * (0.1599999964237213134765625f * isVertical), 0.0f);
    float3 toReceiver = origin - lampLot;
    float dist3D = length(toReceiver);
    float horizTop = smoothstep(0.75f, 0.920000016689300537109375f, nUp) * step(origin.z + 0.20000000298023223876953125f, lampLot.z);
    float receiverClear = lerp(lerp(0.4799999892711639404296875f, 0.14000000059604644775390625f, max(isVertical, horizTop)), 0.07999999821186065673828125f, onFlatFloor);
    receiverClear = lerp(receiverClear, 0.579999983310699462890625f, onSim);
    float rStart = isFire ? 0.519999980926513671875f : 0.4600000083446502685546875f;
    float rEnd = dist3D - receiverClear;
    if (rEnd <= (rStart + 0.02999999932944774627685546875f))
    {
        return 1.0f;
    }
    float3 outDir = toReceiver / dist3D.xxx;
    float3 simRay = (toReceiver - snowOffset) / dist3D.xxx;
    uint _6770_dummy_parameter;
    float2 gridSize = float2(int2(spvTextureSize(heightMap, uint(0), _6770_dummy_parameter)));
    int2 hMax = int2(gridSize) - int2(1, 1);
    uint _6780_dummy_parameter;
    int2 vSize = int2(spvTextureSize(voxelMap, uint(0), _6780_dummy_parameter));
    bool hasVoxels = vSize.x > 1;
    float2 invVSize = 1.0f.xx / float2(max(vSize, int2(1, 1)));
    uint _6795_dummy_parameter;
    float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _6795_dummy_parameter)));
    int _6799;
    if (hasVoxels)
    {
        int2 param = vSize;
        _6799 = voxelAoRows(param);
    }
    else
    {
        _6799 = 1;
    }
    int vAoRows = _6799;
    int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
    uint _6818_dummy_parameter;
    int columnSize = int2(spvTextureSize(contactMap, uint(0), _6818_dummy_parameter)).x;
    bool hasColBounds = hasVoxels && (columnSize > 1);
    int2 cachedColumn = int2(-1, -1);
    int4 cachedBounds = int4(0, 0, 0, 0);
    float vTopMarginHalf = float(64 + (256 * vAoRows));
    int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
    float2 lotSz = max(ambient_drift.zw, 1.0f.xx);
    float2 rayProj = float2(32.0f * (outDir.x - outDir.y), (16.0f * (outDir.x + outDir.y)) - (40.0f * outDir.z));
    float projLen = length(rayProj);
    float2 _6869;
    if (projLen > 0.001000000047497451305389404296875f)
    {
        _6869 = rayProj / projLen.xx;
    }
    else
    {
        _6869 = float2(1.0f, 0.0f);
    }
    float2 rayDirPx = _6869;
    float2 rayPerp = float2(-rayDirPx.y, rayDirPx.x);
    float wScale = max(ambient_shadowView.z, 0.5f);
    float drBase = clamp(1.5f / max(projLen, 20.0f), 0.05200000107288360595703125f, 0.0719999969005584716796875f);
    float spanR = rEnd - rStart;
    float farAccel = max(0.0f, (spanR - (32.0f * drBase)) / 496.0f);
    float signedKeyRate = (outDir.x + outDir.y) + (0.800000011920928955078125f * outDir.z);
    float keyRate = abs(signedKeyRate);
    float keyPerPx = signedKeyRate / max(projLen * wScale, 1.0f);
    float horizLen = length(outDir.xy);
    float2 _6936;
    if (horizLen > 9.9999997473787516355514526367188e-05f)
    {
        _6936 = outDir.xy / horizLen.xx;
    }
    else
    {
        _6936 = float2(1.0f, 0.0f);
    }
    float2 lampAzimuth = _6936;
    float2 _6949;
    if (horizLen > 9.9999997473787516355514526367188e-05f)
    {
        _6949 = (float2(-outDir.y, outDir.x) / horizLen.xx) * 1.4500000476837158203125f;
    }
    else
    {
        _6949 = float2(1.4500000476837158203125f, 0.0f);
    }
    float2 perpTexel = _6949;
    float lightRadiusScenePx = isFire ? 11.0f : 7.0f;
    float2 diskJitter = 0.0f.xx;
    bool3 _6978 = (abs(outDir.z) < 0.920000016689300537109375f).xxx;
    float3 refAxis = float3(_6978.x ? float3(0.0f, 0.0f, 1.0f).x : float3(1.0f, 0.0f, 0.0f).x, _6978.y ? float3(0.0f, 0.0f, 1.0f).y : float3(1.0f, 0.0f, 0.0f).y, _6978.z ? float3(0.0f, 0.0f, 1.0f).z : float3(1.0f, 0.0f, 0.0f).z);
    float3 coneU = normalize(cross(outDir, refAxis));
    float3 coneV = cross(outDir, coneU);
    float4 laneLit = 1.0f.xxxx;
    float2 simLaneLit = 1.0f.xx;
    bool hasSimInLampRay = false;
    bool _6995 = ambient_shadowView.w > 0.5f;
    bool _7003;
    if (_6995)
    {
        _7003 = ambient_dynShadowBounds.x <= ambient_dynShadowBounds.z;
    }
    else
    {
        _7003 = _6995;
    }
    if (_7003)
    {
        float3 param_1 = lampLot;
        float2 wpA = ambient_shadowView.xy + (sceneOf(param_1) * ambient_shadowView.z);
        float3 param_2 = origin;
        float2 wpB = ambient_shadowView.xy + (sceneOf(param_2) * ambient_shadowView.z);
        float padS = (2.599999904632568359375f * wScale) + 4.0f;
        float2 segMin = min(wpA, wpB) - padS.xx;
        float2 segMax = max(wpA, wpB) + padS.xx;
        bool _7051 = segMax.x >= ambient_dynShadowBounds.x;
        bool _7059;
        if (_7051)
        {
            _7059 = segMin.x <= ambient_dynShadowBounds.z;
        }
        else
        {
            _7059 = _7051;
        }
        bool _7067;
        if (_7059)
        {
            _7067 = segMax.y >= ambient_dynShadowBounds.y;
        }
        else
        {
            _7067 = _7059;
        }
        bool _7075;
        if (_7067)
        {
            _7075 = segMin.y <= ambient_dynShadowBounds.w;
        }
        else
        {
            _7075 = _7067;
        }
        hasSimInLampRay = _7075;
    }
    float lampChebRate = max(max(abs(outDir.x), abs(outDir.y)), 9.9999997473787516355514526367188e-05f);
    float r = rStart;
    float solidRun = 0.0f;
    float lit = 1.0f;
    float _7200;
    float _7304;
    float _7605;
    float _7807;
    for (int i = 0; i < 32; i++)
    {
        if (r >= rEnd)
        {
            break;
        }
        float dr = drBase + (farAccel * float(i));
        float rNext = min(r + dr, rEnd);
        float stepLen = rNext - r;
        if (stepLen <= 9.9999997473787516355514526367188e-05f)
        {
            break;
        }
        if (hasColBounds && (!hasSimInLampRay))
        {
            float3 qStart = lampLot + (outDir * r);
            float3 param_3 = qStart;
            float3 param_4 = lampLot;
            bool param_5 = isFire;
            bool _7144 = lampSampleMode(param_3, param_4, param_5) == 1;
            bool _7150;
            if (_7144)
            {
                _7150 = qStart.x >= 0.0f;
            }
            else
            {
                _7150 = _7144;
            }
            bool _7156;
            if (_7150)
            {
                _7156 = qStart.y >= 0.0f;
            }
            else
            {
                _7156 = _7150;
            }
            bool _7164;
            if (_7156)
            {
                _7164 = qStart.x < lotSz.x;
            }
            else
            {
                _7164 = _7156;
            }
            bool _7172;
            if (_7164)
            {
                _7172 = qStart.y < lotSz.y;
            }
            else
            {
                _7172 = _7164;
            }
            if (_7172)
            {
                float2 param_6 = qStart.xy;
                int param_7 = columnSize;
                int2 param_8 = voxelCell(param_6, param_7);
                int2 param_9 = cachedColumn;
                int4 param_10 = cachedBounds;
                int4 _7187 = voxelColumn(param_8, param_9, param_10);
                cachedColumn = param_9;
                cachedBounds = param_10;
                int4 column = _7187;
                if (column.x == 0)
                {
                    int dCheb = column.y;
                    if (dCheb >= 2)
                    {
                        _7200 = min(r + max(dr, (float(dCheb - 1) * 0.125f) / lampChebRate), rEnd);
                    }
                    else
                    {
                        _7200 = rNext;
                    }
                    r = _7200;
                    continue;
                }
            }
        }
        float rMid = r + (0.5f * stepLen);
        float3 q = lampLot + (outDir * rMid);
        float3 param_11 = q;
        float3 param_12 = lampLot;
        bool param_13 = isFire;
        int sampleMode = lampSampleMode(param_11, param_12, param_13);
        if (sampleMode != 0)
        {
            float2 texel = (q.xy + ambient_frame.w.xx) * ambient_frame.z;
            bool _7254 = all(bool2(texel.x >= 1.0f.xx.x, texel.y >= 1.0f.xx.y));
            bool _7263;
            if (_7254)
            {
                float2 _7260 = gridSize - 1.0f.xx;
                _7263 = all(bool2(texel.x <= _7260.x, texel.y <= _7260.y));
            }
            else
            {
                _7263 = _7254;
            }
            if (_7263)
            {
                float dToReceiver = max(rEnd - rMid, 0.0f);
                float coneFrac = clamp(dToReceiver / max(dist3D, 0.3499999940395355224609375f), 0.0f, 1.0f);
                float spreadPx = clamp(0.319999992847442626953125f + (lightRadiusScenePx * coneFrac), 0.319999992847442626953125f, 4.400000095367431640625f) * wScale;
                float sourceFade = smoothstep(0.0f, 0.180000007152557373046875f, rMid - rStart);
                if (!isFire)
                {
                    float radial = length(q.xy - lampLot.xy);
                    if (sampleMode == 1)
                    {
                        _7304 = smoothstep(0.4199999868869781494140625f, 0.7200000286102294921875f, radial);
                    }
                    else
                    {
                        _7304 = (1.0f - smoothstep(0.2599999904632568359375f, 0.4199999868869781494140625f, radial)) * smoothstep(0.5f, 0.680000007152557373046875f, lampLot.z - q.z);
                    }
                    sourceFade *= _7304;
                }
                float receiverFade = smoothstep(0.0f, max(0.1599999964237213134765625f, stepLen * 1.5f), rEnd - rMid);
                float fade = sourceFade * receiverFade;
                if (hasVoxels)
                {
                    float3 dQ = outDir * stepLen;
                    float halfDz = 0.5f * abs(dQ.z);
                    float rTiles = clamp(0.0170000009238719940185546875f + ((isFire ? 0.17499999701976776123046875f : 0.125f) * coneFrac), 0.0170000009238719940185546875f, 0.194999992847442626953125f);
                    float pad = 0.2199999988079071044921875f + (1.0499999523162841796875f * rTiles);
                    float kTop = 0.0599999986588954925537109375f + (0.37999999523162841796875f * rTiles);
                    if (sampleMode == 1)
                    {
                        bool _7374 = !hasColBounds;
                        bool _7402;
                        if (!_7374)
                        {
                            float2 param_14 = q.xy;
                            float param_15 = q.z - halfDz;
                            float param_16 = q.z + halfDz;
                            int param_17 = columnSize;
                            float2 param_18 = lotSz;
                            int2 param_19 = cachedColumn;
                            int4 param_20 = cachedBounds;
                            bool _7399 = voxelColumnOverlap(param_14, param_15, param_16, param_17, param_18, param_19, param_20);
                            cachedColumn = param_19;
                            cachedBounds = param_20;
                            _7402 = _7399;
                        }
                        else
                        {
                            _7402 = _7374;
                        }
                        if (_7402)
                        {
                            float3 param_21 = q;
                            float3 param_22 = dQ;
                            float3 param_23 = coneU;
                            float3 param_24 = coneV;
                            float param_25 = rTiles;
                            float param_26 = pad;
                            float param_27 = kTop;
                            float param_28 = fade;
                            int2 param_29 = vSize;
                            int param_30 = vHalfH;
                            float param_31 = vTopMarginHalf;
                            int2 param_32 = vSliceMax;
                            float2 param_33 = lotSz;
                            float2 param_34 = invVSize;
                            float4 param_35 = laneLit;
                            stepHullCone4(param_21, param_22, param_23, param_24, param_25, param_26, param_27, param_28, param_29, param_30, param_31, param_32, param_33, param_34, param_35);
                            laneLit = param_35;
                        }
                    }
                    else
                    {
                        float3 qA = float3(lampLot.xy + (lampAzimuth * 0.4199999868869781494140625f), q.z);
                        float3 qB = float3(lampLot.xy - (lampAzimuth * 0.4199999868869781494140625f), q.z);
                        bool _7461 = !hasColBounds;
                        bool _7516;
                        if (!_7461)
                        {
                            float2 param_36 = qA.xy;
                            float param_37 = q.z - halfDz;
                            float param_38 = q.z + halfDz;
                            int param_39 = columnSize;
                            float2 param_40 = lotSz;
                            int2 param_41 = cachedColumn;
                            int4 param_42 = cachedBounds;
                            bool _7486 = voxelColumnOverlap(param_36, param_37, param_38, param_39, param_40, param_41, param_42);
                            cachedColumn = param_41;
                            cachedBounds = param_42;
                            bool _7515;
                            if (_7486)
                            {
                                float2 param_43 = qB.xy;
                                float param_44 = q.z - halfDz;
                                float param_45 = q.z + halfDz;
                                int param_46 = columnSize;
                                float2 param_47 = lotSz;
                                int2 param_48 = cachedColumn;
                                int4 param_49 = cachedBounds;
                                bool _7512 = voxelColumnOverlap(param_43, param_44, param_45, param_46, param_47, param_48, param_49);
                                cachedColumn = param_48;
                                cachedBounds = param_49;
                                _7515 = _7512;
                            }
                            else
                            {
                                _7515 = _7486;
                            }
                            _7516 = _7515;
                        }
                        else
                        {
                            _7516 = _7461;
                        }
                        if (_7516)
                        {
                            float4 litA = laneLit;
                            float4 litB = laneLit;
                            float3 param_50 = qA;
                            float3 param_51 = dQ;
                            float3 param_52 = coneU;
                            float3 param_53 = coneV;
                            float param_54 = rTiles;
                            float param_55 = pad;
                            float param_56 = kTop;
                            float param_57 = fade;
                            int2 param_58 = vSize;
                            int param_59 = vHalfH;
                            float param_60 = vTopMarginHalf;
                            int2 param_61 = vSliceMax;
                            float2 param_62 = lotSz;
                            float2 param_63 = invVSize;
                            float4 param_64 = litA;
                            stepHullCone4(param_50, param_51, param_52, param_53, param_54, param_55, param_56, param_57, param_58, param_59, param_60, param_61, param_62, param_63, param_64);
                            litA = param_64;
                            if (any(bool4(litA.x < laneLit.x, litA.y < laneLit.y, litA.z < laneLit.z, litA.w < laneLit.w)))
                            {
                                float3 param_65 = qB;
                                float3 param_66 = dQ;
                                float3 param_67 = coneU;
                                float3 param_68 = coneV;
                                float param_69 = rTiles;
                                float param_70 = pad;
                                float param_71 = kTop;
                                float param_72 = fade;
                                int2 param_73 = vSize;
                                int param_74 = vHalfH;
                                float param_75 = vTopMarginHalf;
                                int2 param_76 = vSliceMax;
                                float2 param_77 = lotSz;
                                float2 param_78 = invVSize;
                                float4 param_79 = litB;
                                stepHullCone4(param_65, param_66, param_67, param_68, param_69, param_70, param_71, param_72, param_73, param_74, param_75, param_76, param_77, param_78, param_79);
                                litB = param_79;
                                laneLit = max(litA, litB);
                            }
                        }
                    }
                    if (hasSimInLampRay && (sampleMode == 1))
                    {
                        if (onSim > 0.5f)
                        {
                            _7605 = smoothstep(0.4000000059604644775390625f, 0.64999997615814208984375f, dToReceiver);
                        }
                        else
                        {
                            _7605 = 1.0f;
                        }
                        float simLampGuard = _7605;
                        if (simLampGuard > 0.00999999977648258209228515625f)
                        {
                            float rSimPx = clamp(0.3499999940395355224609375f + ((isFire ? 2.400000095367431640625f : 1.75f) * coneFrac), 0.3499999940395355224609375f, 2.400000095367431640625f) * wScale;
                            float3 param_80 = lampLot + (simRay * rMid);
                            float3 param_81 = simRay * stepLen;
                            float param_82 = 0.180000007152557373046875f;
                            float param_83 = rSimPx;
                            float2 param_84 = rayPerp;
                            float param_85 = (((onFlatFloor > 0.5f) && (onSim < 0.5f)) ? sourceFade : fade) * simLampGuard;
                            float2 param_86 = wSize;
                            float2 param_87 = simLaneLit;
                            stepSimCone2(param_80, param_81, param_82, param_83, param_84, param_85, param_86, param_87);
                            simLaneLit = param_87;
                        }
                    }
                    float maxLane = max(max(laneLit.x, laneLit.y), max(laneLit.z, laneLit.w));
                    float maxSim = max(simLaneLit.x, simLaneLit.y);
                    if (min(maxLane, maxSim) <= 0.008000000379979610443115234375f)
                    {
                        return 0.0f;
                    }
                }
                else
                {
                    bool _7688 = sampleMode == 1;
                    bool _7696;
                    if (_7688)
                    {
                        _7696 = (onSim < 0.5f) || (dToReceiver > 0.449999988079071044921875f);
                    }
                    else
                    {
                        _7696 = _7688;
                    }
                    if (_7696)
                    {
                        float penZ = 0.07999999821186065673828125f + (0.10999999940395355224609375f * dToReceiver);
                        float4 tops = (0.5f.xxxx - heightMap.GatherRed(_heightMap_sampler, texel / gridSize)) * 128.0f;
                        float4 blocked = clamp(((tops - q.z.xxxx) - 0.0500000007450580596923828125f.xxxx) / penZ.xxxx, 0.0f.xxxx, 1.0f.xxxx);
                        float2 f = frac(texel - 0.5f.xx);
                        float rawColumn = lerp(lerp(blocked.w, blocked.z, f.x), lerp(blocked.x, blocked.y, f.x), f.y);
                        float coreColumn = 0.0f;
                        if (rawColumn > 0.550000011920928955078125f)
                        {
                            float topL = (0.5f - heightMap.Load(int3(clamp(int2(floor(texel + perpTexel)), int2(0, 0), hMax), 0)).x) * 128.0f;
                            float topR = (0.5f - heightMap.Load(int3(clamp(int2(floor(texel - perpTexel)), int2(0, 0), hMax), 0)).x) * 128.0f;
                            float sideBlocked = min(clamp(((topL - q.z) - 0.0500000007450580596923828125f) / penZ, 0.0f, 1.0f), clamp(((topR - q.z) - 0.0500000007450580596923828125f) / penZ, 0.0f, 1.0f));
                            float eroded = min(rawColumn, sideBlocked);
                            if (eroded > 0.64999997615814208984375f)
                            {
                                _7807 = solidRun + stepLen;
                            }
                            else
                            {
                                _7807 = max(0.0f, solidRun - (2.0f * stepLen));
                            }
                            solidRun = _7807;
                            coreColumn = smoothstep(0.579999983310699462890625f, 0.920000016689300537109375f, eroded) * smoothstep(0.14000000059604644775390625f, 0.2800000011920928955078125f, solidRun);
                        }
                        else
                        {
                            solidRun = max(0.0f, solidRun - (2.0f * stepLen));
                        }
                        float stepKey = keyRate * stepLen;
                        float canopyLift = smoothstep(1.5f, 3.0f, max(0.0f, q.z - origin.z));
                        float frontSoft = 0.14000000059604644775390625f + (0.054999999701976776123046875f * dToReceiver);
                        float shellDepth = (max(0.180000007152557373046875f, (stepKey * 1.60000002384185791015625f) + 0.119999997317790985107421875f) + (0.1599999964237213134765625f * coreColumn)) + (0.20000000298023223876953125f * canopyLift);
                        float3 param_88 = q;
                        float param_89 = spreadPx;
                        float2 param_90 = rayPerp;
                        float2 param_91 = rayDirPx;
                        float param_92 = keyPerPx;
                        float param_93 = shellDepth;
                        float param_94 = frontSoft;
                        float2 param_95 = diskJitter;
                        float2 seen = hiddenAtSoft(param_88, param_89, param_90, param_91, param_92, param_93, param_94, param_95);
                        float shell = seen.y * (0.939999997615814208984375f / (1.0f + (0.039999999105930328369140625f * dToReceiver)));
                        float occ = max(coreColumn * seen.x, shell);
                        lit = min(lit, 1.0f - (occ * fade));
                        if (lit <= 0.00999999977648258209228515625f)
                        {
                            return 0.0f;
                        }
                    }
                }
            }
        }
        r = rNext;
    }
    if (hasVoxels)
    {
        float hullVis = dot(laneLit, 0.25f.xxxx);
        float simVis = 0.5f * (simLaneLit.x + simLaneLit.y);
        return min(hullVis, simVis);
    }
    return lit;
}

float3 lampTint(LampShade s)
{
    float3 _8131;
    if (s.isFire)
    {
        _8131 = lerp(float3(1.0f, 0.23999999463558197021484375f, 0.02999999932944774627685546875f), float3(1.0f, 0.4199999868869781494140625f, 0.07999999821186065673828125f), s.flicker01.xxx);
    }
    else
    {
        _8131 = lerp(float3(1.10000002384185791015625f, 0.959999978542327880859375f, 0.7799999713897705078125f), float3(1.0f, 0.819999992847442626953125f, 0.579999983310699462890625f), smoothstep(0.0500000007450580596923828125f, 0.4799999892711639404296875f, s.normD).xxx);
    }
    return _8131;
}

void addLamp(int index, float2 pixel, float3 hereSurf, float3 snowOffset, float3 pLamp, float3 lampNormal, float2 horizN, float onFlatFloor, float isVertical, float nUp, float onDynamicSim, float roofCalm, float inside)
{
    int param = index;
    float3 param_1 = pLamp;
    float3 param_2 = lampNormal;
    bool param_3 = false;
    LampShade s = shadeLamp(param, param_1, param_2, param_3);
    if (s.raw < 0.00120000005699694156646728515625f)
    {
        return;
    }
    if (ambient_extent.z < 0.5f)
    {
        float fireGainEst = ambient_lamp.z * lerp(2.349999904632568359375f, 1.14999997615814208984375f, smoothstep(0.3499999940395355224609375f, 1.35000002384185791015625f, ambient_lamp.z));
        float _8185;
        if (s.isFire)
        {
            _8185 = fireGainEst;
        }
        else
        {
            _8185 = ambient_lamp.z;
        }
        if ((s.raw * _8185) < 0.0005000000237487256526947021484375f)
        {
            return;
        }
    }
    float3 lampLot = 0.0f.xxx;
    if (ambient_sunLot.w > 0.0f)
    {
        float2 param_4 = s.lamp.xy;
        float param_5 = s.lamp.z;
        bool param_6 = false;
        float2 param_7 = ambient_frame.xy;
        lampLot = lotPoint(param_4, param_5, param_6, param_7);
    }
    float side = 1.0f;
    if (ambient_sunLot.w > 0.0f)
    {
        bool _8225 = roofCalm > 0.20000000298023223876953125f;
        bool _8240;
        if (!_8225)
        {
            bool _8230 = inside < 0.25f;
            bool _8239;
            if (_8230)
            {
                _8239 = hereSurf.z > (lampLot.z + 1.0f);
            }
            else
            {
                _8239 = _8230;
            }
            _8240 = _8239;
        }
        else
        {
            _8240 = _8225;
        }
        bool _8247;
        if (_8240)
        {
            float3 param_8 = lampLot;
            _8247 = indoors(param_8) > 0.25f;
        }
        else
        {
            _8247 = _8240;
        }
        if (_8247)
        {
            return;
        }
        float3 param_9 = hereSurf;
        float3 param_10 = lampLot;
        float param_11 = onFlatFloor;
        side = lampFloorVis(param_9, param_10, param_11);
        if (side <= 0.00999999977648258209228515625f)
        {
            return;
        }
        float3 param_12 = hereSurf;
        float3 param_13 = lampLot;
        float param_14 = onFlatFloor;
        float2 param_15 = horizN;
        side *= lampWallVis(param_12, param_13, param_14, param_15);
        if (side <= 0.00999999977648258209228515625f)
        {
            return;
        }
    }
    float contrib = s.raw * side;
    bool3 _8288 = s.isFire.xxx;
    roomGlow += (float3(_8288.x ? float3(1.0f, 0.3400000035762786865234375f, 0.0500000007450580596923828125f).x : float3(1.0f, 0.819999992847442626953125f, 0.579999983310699462890625f).x, _8288.y ? float3(1.0f, 0.3400000035762786865234375f, 0.0500000007450580596923828125f).y : float3(1.0f, 0.819999992847442626953125f, 0.579999983310699462890625f).y, _8288.z ? float3(1.0f, 0.3400000035762786865234375f, 0.0500000007450580596923828125f).z : float3(1.0f, 0.819999992847442626953125f, 0.579999983310699462890625f).z) * ((((abs(s.lamp.w) * s.win) * s.win) * side) * smoothstep(0.00120000005699694156646728515625f, 0.008000000379979610443115234375f, contrib)));
    if (contrib < 0.00120000005699694156646728515625f)
    {
        return;
    }
    float fade = smoothstep(0.00120000005699694156646728515625f, 0.0035000001080334186553955078125f, contrib);
    maxNearBulb = max(maxNearBulb, s.nearBulb * clamp(((abs(s.lamp.w) * s.falloff) * fade) * side, 0.0f, 1.0f));
    float2 clearN = lerp(horizN, 0.0f.xx, onDynamicSim.xx);
    float3 param_16 = hereSurf;
    float3 param_17 = snowOffset;
    float3 param_18 = lampLot;
    float param_19 = onFlatFloor;
    float param_20 = isVertical;
    float param_21 = nUp;
    float2 param_22 = clearN;
    bool param_23 = s.isFire;
    float param_24 = onDynamicSim;
    float open = side * lampMarch(param_16, param_17, param_18, param_19, param_20, param_21, param_22, param_23, param_24);
    LampShade param_25 = s;
    float3 colour = lampTint(param_25) * ((s.raw * fade) * open);
    if (s.isFire)
    {
        fireLight += colour;
    }
    else
    {
        lampLight += colour;
    }
}

float3 snowLampLight(float3 light_1, float coverage)
{
    float peak = max(light_1.x, max(light_1.y, light_1.z));
    if ((peak <= 0.2199999988079071044921875f) || (coverage <= 0.001000000047497451305389404296875f))
    {
        return light_1;
    }
    float excess = peak - 0.2199999988079071044921875f;
    float compressed = 0.2199999988079071044921875f + (excess / (1.0f + (2.7999999523162841796875f * excess)));
    return light_1 * lerp(1.0f, compressed / peak, smoothstep(0.001000000047497451305389404296875f, 0.3499999940395355224609375f, coverage));
}

void frag_main()
{
    lampLight = 0.0f.xxx;
    fireLight = 0.0f.xxx;
    roomGlow = 0.0f.xxx;
    maxNearBulb = 0.0f;
    int2 texel = int2(gl_FragCoord.xy);
    light = 0.0f.xxxx;
    layers = float4(-1.0f, 0.0f, 0.0f, 0.0f);
    float _8398;
    if (ambient_extent.w > 0.5f)
    {
        _8398 = ambient_extent.w;
    }
    else
    {
        _8398 = 1.0f;
    }
    float2 param = float2(texel);
    float param_1 = _8398;
    float2 at = termPixel(param, param_1);
    float4 scene = sceneColorMap.Load(int3(clamp(int2(floor(at)), int2(0, 0), max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0))), 0));
    if (scene.w > 0.0199999995529651641845703125f)
    {
        layers.x = scene.xyz.x;
        layers.y = scene.xyz.y;
        layers.z = scene.xyz.z;
    }
    uint _8442_dummy_parameter;
    float _8445;
    if (int2(spvTextureSize(objectAoMap, uint(0), _8442_dummy_parameter)).x > 1)
    {
        _8445 = 0.5f * objectAoMap.Load(int3(texel, 0)).x;
    }
    else
    {
        _8445 = 0.5f;
    }
    layers.w = _8445;
    bool _8459 = ambient_lamp.x < 0.5f;
    bool _8466;
    if (!_8459)
    {
        _8466 = ambient_lamp.z <= 0.001000000047497451305389404296875f;
    }
    else
    {
        _8466 = _8459;
    }
    if (_8466)
    {
        return;
    }
    float _8474;
    if (ambient_extent.w > 0.5f)
    {
        _8474 = ambient_extent.w;
    }
    else
    {
        _8474 = 1.0f;
    }
    float ambScale = _8474;
    float2 param_2 = floor(gl_FragCoord.xy);
    float param_3 = ambScale;
    float2 rawPx = termPixel(param_2, param_3);
    bool _8495 = rawPx.x >= (ambient_extent.x + ambScale);
    bool _8506;
    if (!_8495)
    {
        _8506 = rawPx.y >= (ambient_extent.y + ambScale);
    }
    else
    {
        _8506 = _8495;
    }
    if (_8506)
    {
        noSurface();
        return;
    }
    int2 limitPx = max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0));
    int2 fullPx = clamp(int2(floor(rawPx)), int2(0, 0), limitPx);
    float2 pixel = float2(fullPx) + 0.5f.xx;
    float2 param_4 = pixel;
    float4 centre = positionAt(param_4);
    if (centre.w > 0.75f)
    {
        noSurface();
        return;
    }
    float scale = ambient_view.z;
    bool _8547 = ambient_drift.y <= 0.0f;
    bool _8556;
    if (_8547)
    {
        uint _8553_dummy_parameter;
        _8556 = int2(spvTextureSize(seasonalSurface, uint(0), _8553_dummy_parameter)).x > 1;
    }
    else
    {
        _8556 = _8547;
    }
    float4 _8557;
    if (_8556)
    {
        _8557 = seasonalSurface.Load(int3(fullPx, 0));
    }
    else
    {
        _8557 = 0.0f.xxxx;
    }
    float4 lift = _8557;
    bool onSnow = lift.z > 0.5f;
    float4 built = builtSurfaceMap.Load(int3(fullPx, 0));
    int kind = int((built.w * 4.0f) + 0.5f);
    int2 param_5 = fullPx;
    int2 param_6 = limitPx;
    int param_7 = kind;
    bool param_8 = onSnow;
    float4 param_9 = centre;
    float _8593 = receiverDepth(param_5, param_6, param_7, param_8, param_9);
    centre = param_9;
    float closedCentreDepth = _8593;
    int builtKind = ((centre.w < 0.25f) && (!onSnow)) ? kind : 0;
    float3 p = centre.xyz;
    float3 pSmooth = p;
    bool hasVertGrad = true;
    bool _8613 = centre.w < 0.25f;
    bool _8622;
    if (_8613)
    {
        uint _8619_dummy_parameter;
        _8622 = int2(spvTextureSize(simMaskMap, uint(0), _8619_dummy_parameter)).x > 1;
    }
    else
    {
        _8622 = _8613;
    }
    float4 _8623;
    if (_8622)
    {
        _8623 = simMaskMap.Load(int3(fullPx, 0));
    }
    else
    {
        _8623 = 0.0f.xxxx;
    }
    float4 sim = _8623;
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
            float3 param_10 = nSurf;
            normal = wrappedNormal(param_10);
            gradJump = 0.0f;
        }
        else
        {
            bool isSprite = centre.w < 0.25f;
            float _8688;
            if (isSprite)
            {
                _8688 = clamp(2.599999904632568359375f * scale, max(2.599999904632568359375f, ambScale * 1.35000002384185791015625f), max(5.5f, 2.599999904632568359375f * scale));
            }
            else
            {
                _8688 = clamp(1.75f * scale, max(1.75f, ambScale), max(4.0f, 1.75f * scale));
            }
            float _step = _8688;
            float maxCont = max(3.5f, (1.35000002384185791015625f * _step) / max(scale, 0.25f));
            float2 param_11 = pixel - float2(_step, 0.0f);
            float4 leftP = positionAt(param_11);
            float2 param_12 = pixel + float2(_step, 0.0f);
            float4 rightP = positionAt(param_12);
            float2 param_13 = pixel - float2(0.0f, _step);
            float4 upP = positionAt(param_13);
            float2 param_14 = pixel + float2(0.0f, _step);
            float4 downP = positionAt(param_14);
            float3 left = leftP.xyz;
            float3 right = rightP.xyz;
            float3 up = upP.xyz;
            float3 down = downP.xyz;
            bool _8762 = leftP.w < 0.75f;
            bool _8770;
            if (_8762)
            {
                _8770 = (leftP.w < 0.25f) == isSprite;
            }
            else
            {
                _8770 = _8762;
            }
            bool _8781;
            if (_8770)
            {
                _8781 = abs(p.z - left.z) < maxCont;
            }
            else
            {
                _8781 = _8770;
            }
            bool lOk = _8781;
            bool _8785 = rightP.w < 0.75f;
            bool _8793;
            if (_8785)
            {
                _8793 = (rightP.w < 0.25f) == isSprite;
            }
            else
            {
                _8793 = _8785;
            }
            bool _8804;
            if (_8793)
            {
                _8804 = abs(right.z - p.z) < maxCont;
            }
            else
            {
                _8804 = _8793;
            }
            bool rOk = _8804;
            bool _8808 = upP.w < 0.75f;
            bool _8816;
            if (_8808)
            {
                _8816 = (upP.w < 0.25f) == isSprite;
            }
            else
            {
                _8816 = _8808;
            }
            bool _8827;
            if (_8816)
            {
                _8827 = abs(p.z - up.z) < maxCont;
            }
            else
            {
                _8827 = _8816;
            }
            bool uOk = _8827;
            bool _8831 = downP.w < 0.75f;
            bool _8839;
            if (_8831)
            {
                _8839 = (downP.w < 0.25f) == isSprite;
            }
            else
            {
                _8839 = _8831;
            }
            bool _8850;
            if (_8839)
            {
                _8850 = abs(down.z - p.z) < maxCont;
            }
            else
            {
                _8850 = _8839;
            }
            bool dOk = _8850;
            float creaseTol = max(2.2000000476837158203125f, (0.550000011920928955078125f * _step) / max(scale, 0.25f));
            float dLx = p.z - left.z;
            float dRx = right.z - p.z;
            float dUy = p.z - up.z;
            float dDy = down.z - p.z;
            bool _8886 = lOk && rOk;
            bool _8895;
            if (_8886)
            {
                _8895 = abs(dRx - dLx) < creaseTol;
            }
            else
            {
                _8895 = _8886;
            }
            bool _8903;
            if (_8895)
            {
                _8903 = (dRx * dLx) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _8903 = _8895;
            }
            bool xSmooth = _8903;
            bool _8907 = uOk && dOk;
            bool _8916;
            if (_8907)
            {
                _8916 = abs(dDy - dUy) < creaseTol;
            }
            else
            {
                _8916 = _8907;
            }
            bool _8923;
            if (_8916)
            {
                _8923 = (dDy * dUy) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _8923 = _8916;
            }
            bool ySmooth = _8923;
            float dxSpan = _step;
            float dySpan = _step;
            float3 _8930;
            if (xSmooth)
            {
                _8930 = (right - left) * 0.5f;
            }
            else
            {
                float3 _8939;
                if (lOk)
                {
                    _8939 = p - left;
                }
                else
                {
                    float3 _8947;
                    if (rOk)
                    {
                        _8947 = right - p;
                    }
                    else
                    {
                        _8947 = float3(_step / max(scale, 0.25f), 0.0f, 0.0f);
                    }
                    _8939 = _8947;
                }
                _8930 = _8939;
            }
            float3 dx = _8930;
            float3 _8964;
            if (ySmooth)
            {
                _8964 = (down - up) * 0.5f;
            }
            else
            {
                float3 _8973;
                if (uOk)
                {
                    _8973 = p - up;
                }
                else
                {
                    float3 _8981;
                    if (dOk)
                    {
                        _8981 = down - p;
                    }
                    else
                    {
                        _8981 = float3(0.0f, _step / max(scale, 0.25f), 0.0f);
                    }
                    _8973 = _8981;
                }
                _8964 = _8973;
            }
            float3 dy = _8964;
            float fineStep = max(1.0f, ambScale);
            bool _9003 = (!lOk) && (!rOk);
            bool _9010;
            if (_9003)
            {
                _9010 = _step > (fineStep + 0.5f);
            }
            else
            {
                _9010 = _9003;
            }
            if (_9010)
            {
                float fineMaxCont = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_15 = pixel - float2(fineStep, 0.0f);
                float4 lfP = positionAt(param_15);
                float2 param_16 = pixel + float2(fineStep, 0.0f);
                float4 rfP = positionAt(param_16);
                bool _9038 = lfP.w < 0.75f;
                bool _9046;
                if (_9038)
                {
                    _9046 = (lfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _9046 = _9038;
                }
                bool _9057;
                if (_9046)
                {
                    _9057 = abs(p.z - lfP.z) < fineMaxCont;
                }
                else
                {
                    _9057 = _9046;
                }
                bool lfOk = _9057;
                bool _9061 = rfP.w < 0.75f;
                bool _9069;
                if (_9061)
                {
                    _9069 = (rfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _9069 = _9061;
                }
                bool _9080;
                if (_9069)
                {
                    _9080 = abs(rfP.z - p.z) < fineMaxCont;
                }
                else
                {
                    _9080 = _9069;
                }
                bool rfOk = _9080;
                if (lfOk || rfOk)
                {
                    dxSpan = fineStep;
                    float3 _9090;
                    if (lfOk && rfOk)
                    {
                        _9090 = (rfP.xyz - lfP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _9101;
                        if (lfOk)
                        {
                            _9101 = p - lfP.xyz;
                        }
                        else
                        {
                            _9101 = rfP.xyz - p;
                        }
                        _9090 = _9101;
                    }
                    dx = _9090;
                }
            }
            hasVertGrad = uOk || dOk;
            bool _9122 = (!uOk) && (!dOk);
            bool _9129;
            if (_9122)
            {
                _9129 = _step > (fineStep + 0.5f);
            }
            else
            {
                _9129 = _9122;
            }
            if (_9129)
            {
                float fineMaxCont_1 = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_17 = pixel - float2(0.0f, fineStep);
                float4 ufP = positionAt(param_17);
                float2 param_18 = pixel + float2(0.0f, fineStep);
                float4 dfP = positionAt(param_18);
                bool _9156 = ufP.w < 0.75f;
                bool _9164;
                if (_9156)
                {
                    _9164 = (ufP.w < 0.25f) == isSprite;
                }
                else
                {
                    _9164 = _9156;
                }
                bool _9175;
                if (_9164)
                {
                    _9175 = abs(p.z - ufP.z) < fineMaxCont_1;
                }
                else
                {
                    _9175 = _9164;
                }
                bool ufOk = _9175;
                bool _9179 = dfP.w < 0.75f;
                bool _9187;
                if (_9179)
                {
                    _9187 = (dfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _9187 = _9179;
                }
                bool _9198;
                if (_9187)
                {
                    _9198 = abs(dfP.z - p.z) < fineMaxCont_1;
                }
                else
                {
                    _9198 = _9187;
                }
                bool dfOk = _9198;
                hasVertGrad = ufOk || dfOk;
                if (hasVertGrad)
                {
                    dySpan = fineStep;
                    float3 _9209;
                    if (ufOk && dfOk)
                    {
                        _9209 = (dfP.xyz - ufP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _9220;
                        if (ufOk)
                        {
                            _9220 = p - ufP.xyz;
                        }
                        else
                        {
                            _9220 = dfP.xyz - p;
                        }
                        _9209 = _9220;
                    }
                    dy = _9209;
                }
            }
            if (isSprite)
            {
                float step2 = _step * 2.0f;
                float maxCont2 = max(6.0f, (1.5499999523162841796875f * step2) / max(scale, 0.25f));
                float2 param_19 = pixel - float2(step2, 0.0f);
                float4 l2P = positionAt(param_19);
                float2 param_20 = pixel + float2(step2, 0.0f);
                float4 r2P = positionAt(param_20);
                float2 param_21 = pixel - float2(0.0f, step2);
                float4 u2P = positionAt(param_21);
                float2 param_22 = pixel + float2(0.0f, step2);
                float4 d2P = positionAt(param_22);
                float3 l2 = l2P.xyz;
                float3 r2 = r2P.xyz;
                float3 u2 = u2P.xyz;
                float3 d2 = d2P.xyz;
                bool _9296;
                if (lOk)
                {
                    _9296 = l2P.w < 0.25f;
                }
                else
                {
                    _9296 = lOk;
                }
                bool _9307;
                if (_9296)
                {
                    _9307 = abs(left.z - l2.z) < maxCont;
                }
                else
                {
                    _9307 = _9296;
                }
                bool _9318;
                if (_9307)
                {
                    _9318 = abs(p.z - l2.z) < maxCont2;
                }
                else
                {
                    _9318 = _9307;
                }
                bool _9335;
                if (_9318)
                {
                    _9335 = abs((p.z - left.z) - (left.z - l2.z)) < creaseTol;
                }
                else
                {
                    _9335 = _9318;
                }
                bool l2Ok = _9335;
                bool _9343;
                if (rOk)
                {
                    _9343 = r2P.w < 0.25f;
                }
                else
                {
                    _9343 = rOk;
                }
                bool _9354;
                if (_9343)
                {
                    _9354 = abs(r2.z - right.z) < maxCont;
                }
                else
                {
                    _9354 = _9343;
                }
                bool _9365;
                if (_9354)
                {
                    _9365 = abs(r2.z - p.z) < maxCont2;
                }
                else
                {
                    _9365 = _9354;
                }
                bool _9382;
                if (_9365)
                {
                    _9382 = abs((r2.z - right.z) - (right.z - p.z)) < creaseTol;
                }
                else
                {
                    _9382 = _9365;
                }
                bool r2Ok = _9382;
                bool _9390;
                if (uOk)
                {
                    _9390 = u2P.w < 0.25f;
                }
                else
                {
                    _9390 = uOk;
                }
                bool _9401;
                if (_9390)
                {
                    _9401 = abs(up.z - u2.z) < maxCont;
                }
                else
                {
                    _9401 = _9390;
                }
                bool _9412;
                if (_9401)
                {
                    _9412 = abs(p.z - u2.z) < maxCont2;
                }
                else
                {
                    _9412 = _9401;
                }
                bool _9429;
                if (_9412)
                {
                    _9429 = abs((p.z - up.z) - (up.z - u2.z)) < creaseTol;
                }
                else
                {
                    _9429 = _9412;
                }
                bool u2Ok = _9429;
                bool _9437;
                if (dOk)
                {
                    _9437 = d2P.w < 0.25f;
                }
                else
                {
                    _9437 = dOk;
                }
                bool _9448;
                if (_9437)
                {
                    _9448 = abs(d2.z - down.z) < maxCont;
                }
                else
                {
                    _9448 = _9437;
                }
                bool _9459;
                if (_9448)
                {
                    _9459 = abs(d2.z - p.z) < maxCont2;
                }
                else
                {
                    _9459 = _9448;
                }
                bool _9476;
                if (_9459)
                {
                    _9476 = abs((d2.z - down.z) - (down.z - p.z)) < creaseTol;
                }
                else
                {
                    _9476 = _9459;
                }
                bool d2Ok = _9476;
                if ((xSmooth && l2Ok) && r2Ok)
                {
                    dx = (r2 - l2) * 0.25f;
                }
                else
                {
                    if (((!xSmooth) && lOk) && rOk)
                    {
                        float _9499;
                        if (l2Ok)
                        {
                            _9499 = abs((p.z - left.z) - (left.z - l2.z));
                        }
                        else
                        {
                            _9499 = 10000.0f;
                        }
                        float errL = _9499;
                        float _9519;
                        if (r2Ok)
                        {
                            _9519 = abs((r2.z - right.z) - (right.z - p.z));
                        }
                        else
                        {
                            _9519 = 10000.0f;
                        }
                        float errR = _9519;
                        float3 _9539;
                        if (errR < errL)
                        {
                            float3 _9543;
                            if (r2Ok)
                            {
                                _9543 = (r2 - p) * 0.5f;
                            }
                            else
                            {
                                _9543 = right - p;
                            }
                            _9539 = _9543;
                        }
                        else
                        {
                            float3 _9557;
                            if (l2Ok)
                            {
                                _9557 = (p - l2) * 0.5f;
                            }
                            else
                            {
                                _9557 = p - left;
                            }
                            _9539 = _9557;
                        }
                        dx = _9539;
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
                        float _9592;
                        if (u2Ok)
                        {
                            _9592 = abs((p.z - up.z) - (up.z - u2.z));
                        }
                        else
                        {
                            _9592 = 10000.0f;
                        }
                        float errU = _9592;
                        float _9611;
                        if (d2Ok)
                        {
                            _9611 = abs((d2.z - down.z) - (down.z - p.z));
                        }
                        else
                        {
                            _9611 = 10000.0f;
                        }
                        float errD = _9611;
                        float3 _9631;
                        if (errD < errU)
                        {
                            float3 _9635;
                            if (d2Ok)
                            {
                                _9635 = (d2 - p) * 0.5f;
                            }
                            else
                            {
                                _9635 = down - p;
                            }
                            _9631 = _9635;
                        }
                        else
                        {
                            float3 _9649;
                            if (u2Ok)
                            {
                                _9649 = (p - u2) * 0.5f;
                            }
                            else
                            {
                                _9649 = p - up;
                            }
                            _9631 = _9649;
                        }
                        dy = _9631;
                    }
                }
                float zSum = p.z * 2.0f;
                float zW = 2.0f;
                bool _9674;
                if (lOk)
                {
                    _9674 = xSmooth || (!rOk);
                }
                else
                {
                    _9674 = lOk;
                }
                bool _9684;
                if (_9674)
                {
                    _9684 = abs(left.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _9684 = _9674;
                }
                if (_9684)
                {
                    zSum += left.z;
                    zW += 1.0f;
                }
                bool _9700;
                if (rOk)
                {
                    _9700 = xSmooth || (!lOk);
                }
                else
                {
                    _9700 = rOk;
                }
                bool _9710;
                if (_9700)
                {
                    _9710 = abs(right.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _9710 = _9700;
                }
                if (_9710)
                {
                    zSum += right.z;
                    zW += 1.0f;
                }
                bool _9726;
                if (uOk)
                {
                    _9726 = ySmooth || (!dOk);
                }
                else
                {
                    _9726 = uOk;
                }
                bool _9736;
                if (_9726)
                {
                    _9736 = abs(up.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _9736 = _9726;
                }
                if (_9736)
                {
                    zSum += up.z;
                    zW += 1.0f;
                }
                bool _9752;
                if (dOk)
                {
                    _9752 = ySmooth || (!uOk);
                }
                else
                {
                    _9752 = dOk;
                }
                bool _9762;
                if (_9752)
                {
                    _9762 = abs(down.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _9762 = _9752;
                }
                if (_9762)
                {
                    zSum += down.z;
                    zW += 1.0f;
                }
                bool _9773 = xSmooth && l2Ok;
                bool _9784;
                if (_9773)
                {
                    _9784 = abs(l2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _9784 = _9773;
                }
                if (_9784)
                {
                    zSum += (l2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _9796 = xSmooth && r2Ok;
                bool _9806;
                if (_9796)
                {
                    _9806 = abs(r2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _9806 = _9796;
                }
                if (_9806)
                {
                    zSum += (r2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _9818 = ySmooth && u2Ok;
                bool _9828;
                if (_9818)
                {
                    _9828 = abs(u2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _9828 = _9818;
                }
                if (_9828)
                {
                    zSum += (u2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _9840 = ySmooth && d2Ok;
                bool _9850;
                if (_9840)
                {
                    _9850 = abs(d2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _9850 = _9840;
                }
                if (_9850)
                {
                    zSum += (d2.z * 0.5f);
                    zW += 0.5f;
                }
                pSmooth.z = zSum / zW;
            }
            float3 rawCross = cross(dy, dx);
            float rawLen = length(rawCross);
            float3 _9874;
            if (rawLen > 9.9999997473787516355514526367188e-06f)
            {
                _9874 = rawCross / rawLen.xxx;
            }
            else
            {
                _9874 = float3(0.0f, 0.0f, 1.0f);
            }
            float3 n_1 = _9874;
            if (n_1.z < 0.0f)
            {
                n_1 = -n_1;
            }
            nSurf = n_1;
            gradJump = max(abs(dx.z) / max(dxSpan / scale, 0.5f), abs(dy.z) / max(dySpan / scale, 0.5f));
            float3 _9911;
            if (centre.w > 0.25f)
            {
                _9911 = n_1;
            }
            else
            {
                float3 param_23 = n_1;
                _9911 = wrappedNormal(param_23);
            }
            normal = _9911;
        }
    }
    uint _9923_dummy_parameter;
    int2 vSize = int2(spvTextureSize(voxelMap, uint(0), _9923_dummy_parameter));
    bool hasVoxels = vSize.x > 1;
    int _9930;
    if (hasVoxels)
    {
        int2 param_24 = vSize;
        _9930 = voxelAoRows(param_24);
    }
    else
    {
        _9930 = 1;
    }
    int vAoRows = _9930;
    int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
    float vTopMarginHalf = float(64 + (256 * vAoRows));
    int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
    float2 lotSz = max(ambient_drift.zw, 1.0f.xx);
    float occlusion = 1.0f;
    float3 bentNormal = normal;
    bool hasObjectGTAO = false;
    bool worldSpaceAO = true;
    float _9972;
    if (centre.w < 0.25f)
    {
        _9972 = (0.62000000476837158203125f - closedCentreDepth) / 0.0030000000260770320892333984375f;
    }
    else
    {
        _9972 = ((0.62000000476837158203125f - groundMap.Load(int3(fullPx, 0)).x) / 0.0030000000260770320892333984375f) + ambient_view.w;
    }
    float key = _9972;
    float2 param_25 = p.xy;
    float param_26 = key;
    bool param_27 = centre.w > 0.25f;
    float2 param_28 = ambient_frame.xy;
    float3 here = lotPoint(param_25, param_26, param_27, param_28);
    if (centre.w < 0.25f)
    {
        float3 param_29 = here;
        float4 param_30 = built;
        here = roomPoint(param_29, param_30);
    }
    float riseHere;
    if (centre.w > 0.25f)
    {
        riseHere = 0.0f;
    }
    else
    {
        bool _10024 = ambient_sunLot.w > 0.0f;
        bool _10032;
        if (_10024)
        {
            uint _10029_dummy_parameter;
            _10032 = int2(spvTextureSize(overheadMap, uint(0), _10029_dummy_parameter)).x > 1;
        }
        else
        {
            _10032 = _10024;
        }
        if (_10032)
        {
            float2 param_31 = pixel;
            float gAtHere = groundAt(param_31);
            float _10042;
            if (gAtHere > (-10000.0f))
            {
                float2 param_32 = p.xy;
                float param_33 = gAtHere / 27.7128124237060546875f;
                bool param_34 = true;
                float2 param_35 = ambient_frame.xy;
                _10042 = lotPoint(param_32, param_33, param_34, param_35).z;
            }
            else
            {
                float2 param_36 = here.xy;
                float param_37 = ambient_contact.w;
                _10042 = terrainBaseClamped(param_36, param_37);
            }
            float fallbackBaseZ = _10042;
            float2 param_38 = here.xy;
            float param_39 = fallbackBaseZ;
            float groundBaseZ = terrainBaseAt(param_38, param_39);
            riseHere = max(0.0f, here.z - groundBaseZ) * 40.0f;
        }
        else
        {
            float2 param_40 = pixel;
            bool _10084 = groundAt(param_40) < (-10000.0f);
            bool _10093;
            if (!_10084)
            {
                float2 param_41 = pixel + float2(0.0f, 4.0f);
                _10093 = groundAt(param_41) < (-10000.0f);
            }
            else
            {
                _10093 = _10084;
            }
            float _10094;
            if (_10093)
            {
                _10094 = max(20.0f, (here.z - ambient_contact.w) * 40.0f);
            }
            else
            {
                float2 param_42 = pixel;
                float param_43 = p.z;
                _10094 = riseAt(param_42, param_43);
            }
            riseHere = _10094;
        }
    }
    float _10122;
    if ((centre.w > 0.25f) || (riseHere >= 6.0f))
    {
        _10122 = 1.0f;
    }
    else
    {
        float2 param_44 = pixel;
        float param_45 = here.z;
        float param_46 = scale;
        _10122 = spriteFlatness(param_44, param_45, param_46);
    }
    float onGround = (1.0f - smoothstep(2.0f, 6.0f, riseHere)) * _10122;
    float4 param_47 = lift;
    float3 snowOffset = snowSurfaceOffset(param_47);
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
    int2 param_48 = hereCell;
    int param_49 = 0;
    float param_50 = here.z;
    float hereBase0 = floorAt(param_48, param_49, param_50);
    int candUpperRow = clamp(int(floor(((here.z - hereBase0) / 2.9500000476837158203125f) + 0.5f)), 1, max(1, (storiesCount - 1)));
    float _10187;
    if (candUpperRow < storiesCount)
    {
        int2 param_51 = hereCell;
        int param_52 = candUpperRow;
        float param_53 = -100.0f;
        _10187 = floorAt(param_51, param_52, param_53);
    }
    else
    {
        _10187 = -100.0f;
    }
    float floor2Z = _10187;
    float _10203;
    if (floor2Z > (-50.0f))
    {
        _10203 = (1.0f - smoothstep(0.07999999821186065673828125f, 0.2199999988079071044921875f, abs(here.z - floor2Z))) * smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
    }
    else
    {
        _10203 = 0.0f;
    }
    float onLevel2Floor = _10203;
    float _10222;
    if (floor2Z > (-50.0f))
    {
        _10222 = floor2Z;
    }
    else
    {
        float _10230;
        if (candUpperRow < storiesCount)
        {
            _10230 = hereBase0 + (float(candUpperRow) * 2.9500000476837158203125f);
        }
        else
        {
            _10230 = -100.0f;
        }
        _10222 = _10230;
    }
    float seamZ = _10222;
    float rimKeyShift = smoothstep(0.449999988079071044921875f, 0.75f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f))) * 0.100000001490116119384765625f;
    bool _10248 = builtKind == 1;
    bool _10257;
    if (_10248)
    {
        int2 param_54 = hereCell;
        int param_55 = 1;
        int param_56 = 0;
        _10257 = maskCatAt(param_54, param_55, param_56) != 0;
    }
    else
    {
        _10257 = _10248;
    }
    bool _10266;
    if (_10257)
    {
        _10266 = abs(here.z - hereBase0) < 0.1500000059604644775390625f;
    }
    else
    {
        _10266 = _10257;
    }
    float _10267;
    if (_10266)
    {
        _10267 = smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
    }
    else
    {
        _10267 = 0.0f;
    }
    float onRaisedFloor = _10267;
    onGround = max(onGround, onRaisedFloor);
    float slabRim = 0.0f;
    float slabDz = 0.0f;
    bool _10287 = ((builtKind == 0) || (builtKind == 1)) && (!onSnow);
    bool _10293;
    if (_10287)
    {
        _10293 = centre.w < 0.25f;
    }
    else
    {
        _10293 = _10287;
    }
    bool _10296 = _10293 && (seamZ > (-50.0f));
    bool _10304;
    if (_10296)
    {
        _10304 = here.z >= (seamZ - 0.0599999986588954925537109375f);
    }
    else
    {
        _10304 = _10296;
    }
    bool _10312;
    if (_10304)
    {
        _10312 = here.z <= (seamZ + 0.23999999463558197021484375f);
    }
    else
    {
        _10312 = _10304;
    }
    if (_10312)
    {
        float rimStep = max(max(4.0f, ambScale * 1.75f), ((max(0.0f, here.z - seamZ) * 40.0f) + 6.5f) * scale);
        float2 param_57 = pixel + float2(0.0f, rimStep);
        float4 belowP = positionAt(param_57);
        bool dropsBelow = belowP.w >= 0.25f;
        if (!dropsBelow)
        {
            float2 param_58 = belowP.xy;
            float param_59 = belowP.z / 27.7128124237060546875f;
            bool param_60 = false;
            float2 param_61 = ambient_frame.xy;
            float3 belowLot = lotPoint(param_58, param_59, param_60, param_61);
            dropsBelow = belowLot.z < (seamZ - 0.070000000298023223876953125f);
        }
        if (dropsBelow)
        {
            float testDz = max(0.0f, (seamZ + 0.180000007152557373046875f) - here.z);
            float3 param_62 = here + float3(0.0f, 0.0f, testDz);
            float2 param_63 = p.xy - float2(0.0f, 40.0f * testDz);
            float param_64 = (key - rimKeyShift) + (0.800000011920928955078125f * testDz);
            float param_65 = 0.0f;
            float3 param_66;
            float2 param_67;
            float _10400 = matchArchWall(param_62, param_63, param_64, param_65, param_66, param_67);
            float3 tmpPos = param_66;
            float2 tmpN = param_67;
            float rimWall = _10400;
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
    uint _10420_dummy_parameter;
    bool _10427 = ((int2(spvTextureSize(simMaskMap, uint(0), _10420_dummy_parameter)).x <= 1) && (onDynamicSim < 0.9900000095367431640625f)) && hasVoxels;
    bool _10433;
    if (_10427)
    {
        _10433 = ambient_shadowView.w > 0.5f;
    }
    else
    {
        _10433 = _10427;
    }
    bool _10439;
    if (_10433)
    {
        _10439 = centre.w < 0.25f;
    }
    else
    {
        _10439 = _10433;
    }
    if (_10439)
    {
        float2 wpSelf = ambient_shadowView.xy + (p.xy * ambient_shadowView.z);
        bool _10456 = wpSelf.x >= ambient_dynShadowBounds.x;
        bool _10464;
        if (_10456)
        {
            _10464 = wpSelf.y >= ambient_dynShadowBounds.y;
        }
        else
        {
            _10464 = _10456;
        }
        bool _10472;
        if (_10464)
        {
            _10472 = wpSelf.x <= ambient_dynShadowBounds.z;
        }
        else
        {
            _10472 = _10464;
        }
        bool _10480;
        if (_10472)
        {
            _10480 = wpSelf.y <= ambient_dynShadowBounds.w;
        }
        else
        {
            _10480 = _10472;
        }
        if (_10480)
        {
            uint _10486_dummy_parameter;
            float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _10486_dummy_parameter)));
            bool _10490 = all(bool2(wpSelf.x >= 0.0f.xx.x, wpSelf.y >= 0.0f.xx.y));
            bool _10497;
            if (_10490)
            {
                _10497 = all(bool2(wpSelf.x < wSize.x, wpSelf.y < wSize.y));
            }
            else
            {
                _10497 = _10490;
            }
            if (_10497)
            {
                float wSelf = worldDepthMap.Load(int3(clamp(int2(floor(wpSelf)), int2(0, 0), int2(wSize) - int2(1, 1)), 0)).x;
                bool _10514 = wSelf < 0.99989998340606689453125f;
                bool _10524;
                if (_10514)
                {
                    _10524 = abs(((0.62000000476837158203125f - wSelf) / 0.0030000000260770320892333984375f) - key) < 0.07999999821186065673828125f;
                }
                else
                {
                    _10524 = _10514;
                }
                if (_10524)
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
        float2 param_68 = p.xy;
        float param_69 = key;
        float2 param_70 = matchedWallN;
        matchedWallPos = builtWallPoint(param_68, param_69, param_70);
        archWallMatch = 1.0f;
    }
    else
    {
        bool _10559 = builtKind == 0;
        bool _10568;
        if (!_10559)
        {
            _10568 = (builtKind == 1) && (slabRim > 0.5f);
        }
        else
        {
            _10568 = _10559;
        }
        bool _10573 = (_10568 && worldSpaceAO) && (!onSnow);
        bool _10579;
        if (_10573)
        {
            _10579 = centre.w < 0.25f;
        }
        else
        {
            _10579 = _10573;
        }
        if (((_10579 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f))
        {
            float _10596;
            if (hasVertGrad && (slabRim < 0.5f))
            {
                _10596 = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
            }
            else
            {
                _10596 = 0.0f;
            }
            float upCheck = _10596;
            float wallStoryRel = max(0.0f, (here.z - hereBase0) - (floor(max(0.0f, (here.z - hereBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f) * 2.9500000476837158203125f));
            float midWallBand = smoothstep(0.4600000083446502685546875f, 0.60000002384185791015625f, wallStoryRel) * (1.0f - smoothstep(2.6700000762939453125f, 2.809999942779541015625f, wallStoryRel));
            float upLo = lerp(0.2800000011920928955078125f, 0.560000002384185791015625f, midWallBand);
            float upHi = lerp(0.439999997615814208984375f, 0.7200000286102294921875f, midWallBand);
            if (upCheck < upHi)
            {
                float wallKey = key - (slabRim * rimKeyShift);
                float _10663;
                if (slabRim > 0.5f)
                {
                    _10663 = 0.0f;
                }
                else
                {
                    _10663 = nSurf.x;
                }
                float3 param_71 = here + float3(0.0f, 0.0f, slabDz);
                float2 param_72 = p.xy - float2(0.0f, 40.0f * slabDz);
                float param_73 = wallKey + (0.800000011920928955078125f * slabDz);
                float param_74 = _10663;
                float3 param_75;
                float2 param_76;
                float _10676 = matchArchWall(param_71, param_72, param_73, param_74, param_75, param_76);
                matchedWallPos = param_75;
                matchedWallN = param_76;
                archWallMatch = _10676;
                if (archWallMatch > 0.001000000047497451305389404296875f)
                {
                    if (slabRim > 0.5f)
                    {
                        matchedWallPos.z = here.z;
                    }
                    archWallMatch *= (1.0f - smoothstep(upLo, upHi, upCheck));
                    float _10700;
                    if (slabRim > 0.5f)
                    {
                        _10700 = 0.0f;
                    }
                    else
                    {
                        _10700 = smoothstep(0.02999999932944774627685546875f, 0.100000001490116119384765625f, dot(here.xy - matchedWallPos.xy, matchedWallN));
                    }
                    float frontOfWall = _10700;
                    if (hasVoxels && (frontOfWall > 0.001000000047497451305389404296875f))
                    {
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
    bool _10748 = ((!onSnow) && hasVertGrad) && (archWallMatch < 0.5f);
    bool _10754;
    if (_10748)
    {
        _10754 = centre.w < 0.25f;
    }
    else
    {
        _10754 = _10748;
    }
    bool _10757 = _10754 && (onLevel2Floor < 0.25f);
    bool _10763;
    if (_10757)
    {
        _10763 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _10763 = _10757;
    }
    bool _10767 = _10763 && (riseHere > 108.0f);
    bool _10774;
    if (_10767)
    {
        float3 param_84 = here;
        _10774 = indoors(param_84) < 0.20000000298023223876953125f;
    }
    else
    {
        _10774 = _10767;
    }
    float _10775;
    if (_10774)
    {
        _10775 = (smoothstep(108.0f, 116.0f, riseHere) * smoothstep(0.319999992847442626953125f, 0.60000002384185791015625f, dot(normal, float3(0.0f, -0.866025388240814208984375f, 0.5f)))) * (1.0f - archWallMatch);
    }
    else
    {
        _10775 = 0.0f;
    }
    float highRoof = _10775;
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
    float2 _10840;
    if (length(nLot.xy) > 0.1500000059604644775390625f)
    {
        _10840 = normalize(nLot.xy);
    }
    else
    {
        _10840 = 0.0f.xx;
    }
    float2 horizN = _10840;
    float gableWall = 0.0f;
    bool _10857 = ((worldSpaceAO && (!onSnow)) && hasVertGrad) && (archWallMatch < 0.9900000095367431640625f);
    bool _10863;
    if (_10857)
    {
        _10863 = centre.w < 0.25f;
    }
    else
    {
        _10863 = _10857;
    }
    bool _10872 = ((_10863 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f);
    bool _10878;
    if (_10872)
    {
        _10878 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _10878 = _10872;
    }
    bool _10882 = _10878 && (riseHere > 102.0f);
    bool _10889;
    if (_10882)
    {
        float3 param_85 = here;
        _10889 = indoors(param_85) < 0.20000000298023223876953125f;
    }
    else
    {
        _10889 = _10882;
    }
    if (_10889)
    {
        float upAbs = abs(nUp);
        bool _10896 = upAbs < 0.319999992847442626953125f;
        bool _10903;
        if (_10896)
        {
            _10903 = length(nLot.xy) > 0.5f;
        }
        else
        {
            _10903 = _10896;
        }
        if (_10903)
        {
            gableWall = (smoothstep(102.0f, 112.0f, riseHere) * (1.0f - smoothstep(0.180000007152557373046875f, 0.319999992847442626953125f, upAbs))) * (1.0f - archWallMatch);
            if (hasVoxels && (gableWall > 0.001000000047497451305389404296875f))
            {
                float3 param_86 = here;
                int2 param_87 = vSize;
                int param_88 = vHalfH;
                float param_89 = vTopMarginHalf;
                int2 param_90 = vSliceMax;
                float2 param_91 = lotSz;
                float param_92 = 0.1599999964237213134765625f;
                float gHull = dualViewHullSolid(param_86, param_87, param_88, param_89, param_90, param_91, param_92);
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
            float3 param_93 = wallViewN;
            normal = normalize(lerp(normal, wrappedNormal(param_93), archWallMatch.xxx));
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
        float3 param_94 = hereSurf + float3(insideOffset, 0.0f);
        inside = indoors(param_94);
    }
    float isObjectSprite = (((float(centre.w < 0.25f) * (1.0f - onFlatFloor)) * (1.0f - isVertical)) * (1.0f - roofCalm)) * (1.0f - onDynamicSim);
    float3 pLamp = float3(p.xy, ((here.x + here.y) + (0.800000011920928955078125f * here.z)) * 27.7128124237060546875f);
    float lampWrap = lerp(max(0.36000001430511474609375f, 0.7799999713897705078125f * isObjectSprite), 0.37999999523162841796875f, onAvatarMask);
    float3 spriteLampNormal = normalize(lerp(nSurf, float3(0.0f, 0.0f, 1.0f), lampWrap.xxx));
    float3 _11113;
    if (centre.w > 0.25f)
    {
        _11113 = nSurf;
    }
    else
    {
        _11113 = normalize(lerp(spriteLampNormal, nSurf, onLevel2Floor.xxx));
    }
    float3 lampNormal = _11113;
    if (((centre.w > 0.25f) && (kind != 2)) && (onGround > 0.5f))
    {
        float2 param_95 = pixel;
        float3 param_96 = lampNormal;
        lampNormal = groundLampNormal(param_95, param_96);
    }
    float2 param_97 = pixel;
    uint2 candidates = lampsAt(param_97);
    while ((candidates.x | candidates.y) != 0u)
    {
        uint2 param_98 = candidates;
        int _11158 = nextLamp(param_98);
        candidates = param_98;
        int param_99 = _11158;
        float2 param_100 = pixel;
        float3 param_101 = hereSurf;
        float3 param_102 = snowOffset;
        float3 param_103 = pLamp;
        float3 param_104 = lampNormal;
        float2 param_105 = horizN;
        float param_106 = onFlatFloor;
        float param_107 = isVertical;
        float param_108 = nUp;
        float param_109 = onDynamicSim;
        float param_110 = roofCalm;
        float param_111 = inside;
        addLamp(param_99, param_100, param_101, param_102, param_103, param_104, param_105, param_106, param_107, param_108, param_109, param_110, param_111);
    }
    float nightFactor = clamp(ambient_weather.w, 0.0f, 1.0f);
    float fireBoost = lerp(2.349999904632568359375f, 1.14999997615814208984375f, smoothstep(0.3499999940395355224609375f, 1.35000002384185791015625f, ambient_lamp.z));
    float3 param_112 = lampLight * ambient_lamp.z;
    float param_113 = -lift.z;
    float3 lamps = snowLampLight(param_112, param_113);
    float3 fires = fireLight * (ambient_lamp.z * fireBoost);
    float firePeak = max(fires.x, max(fires.y, fires.z));
    if (firePeak > 1.35000002384185791015625f)
    {
        float compressed = 1.35000002384185791015625f + ((firePeak - 1.35000002384185791015625f) / (1.0f + ((firePeak - 1.35000002384185791015625f) * 1.60000002384185791015625f)));
        fires *= (compressed / firePeak);
    }
    roomGlow *= (((ambient_lamp.z * 0.20000000298023223876953125f) * inside) / (1.0f + (0.60000002384185791015625f * max(0.0f, roomGlow.x - 1.0f))));
    float3 lamplight = lamps + roomGlow;
    lamplight *= lerp(1.0f.xxx, float3(1.190000057220458984375f, 1.03999996185302734375f, 0.86000001430511474609375f), (inside * nightFactor).xxx);
    light = float4(lamplight + fires, maxNearBulb);
    layers.w += floor((dot(fires, float3(0.2125999927520751953125f, 0.715200006961822509765625f, 0.072200000286102294921875f)) * 16.0f) + 0.5f);
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.light = light;
    stage_output.layers = layers;
    return stage_output;
}
