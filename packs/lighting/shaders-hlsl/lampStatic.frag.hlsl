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
Texture2D<float4> contactMap : register(t4, space2);
SamplerState _contactMap_sampler : register(s4, space2);
Texture2D<float4> voxelMap : register(t8, space2);
SamplerState _voxelMap_sampler : register(s8, space2);
Texture2D<float4> heightMap : register(t2, space2);
SamplerState _heightMap_sampler : register(s2, space2);
Texture2D<float4> worldDepthMap : register(t7, space2);
SamplerState _worldDepthMap_sampler : register(s7, space2);
Texture2D<float4> simMaskMap : register(t9, space2);
SamplerState _simMaskMap_sampler : register(s9, space2);
Texture2D<float4> seasonalSurface : register(t5, space2);
SamplerState _seasonalSurface_sampler : register(s5, space2);
Texture2D<float4> keyMap : register(t11, space2);
SamplerState _keyMap_sampler : register(s11, space2);
Texture2D<float4> builtSurfaceMap : register(t10, space2);
SamplerState _builtSurfaceMap_sampler : register(s10, space2);

static float4 gl_FragCoord;
static float4 slots;
static float4 shades;

struct SPIRV_Cross_Input
{
    float4 gl_FragCoord : SV_Position;
};

struct SPIRV_Cross_Output
{
    float4 slots : SV_Target0;
    float4 shades : SV_Target1;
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
    uint _6647_dummy_parameter;
    float _6650;
    if (int2(spvTextureSize(simMaskMap, uint(0), _6647_dummy_parameter)).x > 1)
    {
        _6650 = simMaskMap.Load(int3(at, 0)).x;
    }
    else
    {
        _6650 = 0.0f;
    }
    float cover = _6650;
    uint _6664_dummy_parameter;
    float4 _6667;
    if (int2(spvTextureSize(seasonalSurface, uint(0), _6664_dummy_parameter)).x > 1)
    {
        _6667 = seasonalSurface.Load(int3(at, 0));
    }
    else
    {
        _6667 = 0.0f.xxxx;
    }
    float4 snow = _6667;
    uint rest = (uint((cover * 127.0f) + 0.5f) + (131u * uint(max(0.0f, dot(snow, float4(1.0f, 2.0f, 4.0f, 8.0f)) + 16.0f) * 50.0f))) & 4095u;
    return float4(uint4(depth, depth >> uint(8), (depth >> uint(16)) | (rest << uint(4)), rest >> uint(4)) & uint4(255u, 255u, 255u, 255u)) / 255.0f.xxxx;
}

bool keyChanged(int2 texel, float s)
{
    uint _6720_dummy_parameter;
    float4 param = keyMap.Load(int3(clamp(texel, int2(0, 0), int2(spvTextureSize(keyMap, uint(0), _6720_dummy_parameter)) - int2(1, 1)), 0));
    float4 kept = bytesFromTarget(param);
    int2 param_1 = texel;
    float param_2 = s;
    float4 _6735 = abs(kept - surfaceKeyAt(param_1, param_2));
    return any(bool4(_6735.x > 0.00196078442968428134918212890625f.xxxx.x, _6735.y > 0.00196078442968428134918212890625f.xxxx.y, _6735.z > 0.00196078442968428134918212890625f.xxxx.z, _6735.w > 0.00196078442968428134918212890625f.xxxx.w));
}

bool surfaceKept(int2 texel)
{
    uint _6744_dummy_parameter;
    if (int2(spvTextureSize(keyMap, uint(0), _6744_dummy_parameter)).x <= 1)
    {
        return false;
    }
    float _6754;
    if (ambient_extent.w > 0.5f)
    {
        _6754 = ambient_extent.w;
    }
    else
    {
        _6754 = 1.0f;
    }
    float s = _6754;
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
        bool _6814 = keyChanged(param_2, param_3);
        bool _6826;
        if (!_6814)
        {
            int2 param_4 = texel - int2(r, 0);
            float param_5 = s;
            _6826 = keyChanged(param_4, param_5);
        }
        else
        {
            _6826 = _6814;
        }
        bool _6838;
        if (!_6826)
        {
            int2 param_6 = texel + int2(0, r);
            float param_7 = s;
            _6838 = keyChanged(param_6, param_7);
        }
        else
        {
            _6838 = _6826;
        }
        bool _6850;
        if (!_6838)
        {
            int2 param_8 = texel - int2(0, r);
            float param_9 = s;
            _6850 = keyChanged(param_8, param_9);
        }
        else
        {
            _6850 = _6838;
        }
        if (_6850)
        {
            return false;
        }
    }
    return true;
}

void noSurface()
{
    slots = (-1.0f).xxxx;
    shades = 0.0f.xxxx;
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
    bool _609 = rawDepth >= 1.0f;
    bool _624;
    if (_609)
    {
        bool _613 = dR2 >= 1.0f;
        bool _623;
        if (!_613)
        {
            _623 = abs(dL2 - dR2) >= 0.00179999996908009052276611328125f;
        }
        else
        {
            _623 = _613;
        }
        _624 = _623;
    }
    else
    {
        _624 = _609;
    }
    if (_624)
    {
        return rawDepth;
    }
    float dU2 = min(depthMap.Load(int3(clamp(fullPx - int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx - int2(0, s2), int2(0, 0), limitPx), 0)).x);
    float dD2 = min(depthMap.Load(int3(clamp(fullPx + int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx + int2(0, s2), int2(0, 0), limitPx), 0)).x);
    if (rawDepth >= 1.0f)
    {
        bool _680 = max(dU2, dD2) < 1.0f;
        bool _688;
        if (_680)
        {
            _688 = abs(dU2 - dD2) < 0.00179999996908009052276611328125f;
        }
        else
        {
            _688 = _680;
        }
        if (_688)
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
    bool _771 = bridge < 1.0f;
    bool _779;
    if (_771)
    {
        _779 = (rawDepth - bridge) > 0.000349999987520277500152587890625f;
    }
    else
    {
        _779 = _771;
    }
    return _779 ? bridge : rawDepth;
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
    float _367;
    if (terrain)
    {
        _367 = ((16.0f * key) - local.y) / 40.0f;
    }
    else
    {
        _367 = ((16.0f * key) - local.y) / 52.799999237060546875f;
    }
    float h = _367;
    float _390;
    if (terrain)
    {
        _390 = key;
    }
    else
    {
        _390 = key - (0.800000011920928955078125f * h);
    }
    float s = _390;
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
    int _1062;
    if ((orient & 1) == 0)
    {
        _1062 = int(ambient_drift.w + 0.5f);
    }
    else
    {
        _1062 = int(ambient_drift.z + 0.5f);
    }
    int hTiles = _1062;
    int margin = int(ambient_frame.w + 0.5f);
    int _1083;
    if (hTiles > 0)
    {
        _1083 = hTiles + (2 * margin);
    }
    else
    {
        _1083 = size.x;
    }
    return _1083;
}

int indoorStories(int2 size, int bandH)
{
    int _1099;
    if (size.x <= 1)
    {
        _1099 = 2;
    }
    else
    {
        _1099 = max(1, (size.y / (2 * bandH)));
    }
    return _1099;
}

int4 indoorData(int2 at, int row, int width, int bandH)
{
    bool _1149 = width <= 1;
    bool _1156;
    if (!_1149)
    {
        _1156 = at.x < 0;
    }
    else
    {
        _1156 = _1149;
    }
    bool _1163;
    if (!_1156)
    {
        _1163 = at.y < 0;
    }
    else
    {
        _1163 = _1156;
    }
    bool _1171;
    if (!_1163)
    {
        _1171 = at.x >= width;
    }
    else
    {
        _1171 = _1163;
    }
    bool _1179;
    if (!_1171)
    {
        _1179 = at.y >= bandH;
    }
    else
    {
        _1179 = _1171;
    }
    if (_1179)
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
    uint _1371_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1371_dummy_parameter));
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
    float _1399;
    if (code == 0)
    {
        _1399 = fallback;
    }
    else
    {
        _1399 = (ambient_contact.w + (float(row) * 2.9500000476837158203125f)) + (float(code - 1) / 8.0f);
    }
    return _1399;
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
    bool _1890 = built.w > 0.100000001490116119384765625f;
    bool _1897;
    if (!_1890)
    {
        _1897 = built.x < 0.5f;
    }
    else
    {
        _1897 = _1890;
    }
    if (_1897)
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
    float _1016;
    if (ground < 1.0f)
    {
        _1016 = (((0.62000000476837158203125f - ground) / 0.0030000000260770320892333984375f) + ambient_view.w) * 27.7128124237060546875f;
    }
    else
    {
        _1016 = -100000.0f;
    }
    return _1016;
}

float terrainBaseClamped(float2 _point, float fallback)
{
    float2 size = ambient_drift.zw;
    bool _2126 = size.x <= 0.0f;
    bool _2133;
    if (!_2126)
    {
        _2133 = size.y <= 0.0f;
    }
    else
    {
        _2133 = _2126;
    }
    if (_2133)
    {
        return fallback;
    }
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2146;
    if (orientation == 1)
    {
        _2146 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2160;
        if (orientation == 2)
        {
            _2160 = size - _point;
        }
        else
        {
            float2 _2169;
            if (orientation == 3)
            {
                _2169 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2169 = _point;
            }
            _2160 = _2169;
        }
        _2146 = _2160;
    }
    float2 source = _2146;
    uint _2188_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2188_dummy_parameter));
    bool _2195 = mapSize.y >= (mapSize.x * 2);
    bool _2201;
    if (_2195)
    {
        _2201 = mapSize.x > 1;
    }
    else
    {
        _2201 = _2195;
    }
    int2 _2202;
    if (_2201)
    {
        _2202 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2202 = mapSize;
    }
    int2 baseSize = _2202;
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
    float2 _1986;
    if (orientation == 1)
    {
        _1986 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2000;
        if (orientation == 2)
        {
            _2000 = size - _point;
        }
        else
        {
            float2 _2009;
            if (orientation == 3)
            {
                _2009 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2009 = _point;
            }
            _2000 = _2009;
        }
        _1986 = _2000;
    }
    float2 source = _1986;
    bool _2028 = any(bool2(source.x < 0.0f.xx.x, source.y < 0.0f.xx.y));
    bool _2036;
    if (!_2028)
    {
        _2036 = any(bool2(source.x >= size.x, source.y >= size.y));
    }
    else
    {
        _2036 = _2028;
    }
    if (_2036)
    {
        return fallback;
    }
    uint _2045_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2045_dummy_parameter));
    bool _2052 = mapSize.y >= (mapSize.x * 2);
    bool _2058;
    if (_2052)
    {
        _2058 = mapSize.x > 1;
    }
    else
    {
        _2058 = _2052;
    }
    int2 _2059;
    if (_2058)
    {
        _2059 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2059 = mapSize;
    }
    int2 baseSize = _2059;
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
    float _3310;
    if (slope > 0.100000001490116119384765625f)
    {
        _3310 = max(0.0f, (z - ground) / ((slope * 4.0f) / 3.0f));
    }
    else
    {
        _3310 = 0.0f;
    }
    return _3310;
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
    float3 _1033;
    if (lift.z > 0.5f)
    {
        _1033 = float3(1.25f, 1.25f, 1.0f) * lift.y;
    }
    else
    {
        _1033 = 0.0f.xxx;
    }
    return _1033;
}

int indoorStories()
{
    uint _1116_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1116_dummy_parameter));
    int2 param = size;
    int2 param_1 = size;
    int param_2 = indoorBandH(param);
    return indoorStories(param_1, param_2);
}

float matchArchWall(float3 rawHere, float2 sceneXY, float rawKey, float nSurfX, out float3 outWallPos, out float2 outWallN)
{
    outWallPos = rawHere;
    outWallN = 0.0f.xx;
    uint _2275_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _2275_dummy_parameter));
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
    float _2419;
    int _2467;
    int _2474;
    int _2496;
    float _2517;
    float _2640;
    float _2661;
    float2 _2681;
    float2 _2688;
    float2 _2699;
    float2 _2715;
    float2 _2726;
    float2 _2733;
    bool _2890;
    float _3051;
    for (int cy = 0; cy <= 1; cy++)
    {
        for (int cx = 0; cx <= 1; cx++)
        {
            int2 cell = baseCell + int2(cx, cy);
            bool _2368 = cell.x < 0;
            bool _2375;
            if (!_2368)
            {
                _2375 = cell.y < 0;
            }
            else
            {
                _2375 = _2368;
            }
            bool _2384;
            if (!_2375)
            {
                _2384 = cell.x >= mSize.x;
            }
            else
            {
                _2384 = _2375;
            }
            bool _2392;
            if (!_2384)
            {
                _2392 = cell.y >= bandH;
            }
            else
            {
                _2392 = _2384;
            }
            if (_2392)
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
                _2419 = terrainBaseAt(param_11, param_12);
            }
            else
            {
                _2419 = ambient_contact.w + (float(baseCode - 1) / 8.0f);
            }
            float base0 = _2419;
            int rBase = clamp(int(floor((shifted.z - base0) / 2.9500000476837158203125f)), 0, stories - 1);
            int wBits = 0;
            for (int rOff = 0; rOff <= 2; rOff++)
            {
                if (rOff == 0)
                {
                    _2467 = rBase;
                }
                else
                {
                    if (rOff == 1)
                    {
                        _2474 = rBase - 1;
                    }
                    else
                    {
                        _2474 = rBase + 1;
                    }
                    _2467 = _2474;
                }
                int r = _2467;
                if ((r < 0) || (r >= stories))
                {
                    continue;
                }
                if (r == 0)
                {
                    _2496 = baseCode;
                }
                else
                {
                    int2 param_13 = cell;
                    int param_14 = 1;
                    int param_15 = r;
                    int2 param_16 = mSize;
                    int param_17 = bandH;
                    int param_18 = stories;
                    _2496 = maskCatFast(param_13, param_14, param_15, param_16, param_17, param_18);
                }
                int rowCode = _2496;
                if (rowCode == 0)
                {
                    _2517 = base0 + (float(r) * 2.9500000476837158203125f);
                }
                else
                {
                    _2517 = (ambient_contact.w + (float(r) * 2.9500000476837158203125f)) + (float(rowCode - 1) / 8.0f);
                }
                float floorZ = _2517;
                bool _2543 = shifted.z < (floorZ - 0.1599999964237213134765625f);
                bool _2554;
                if (!_2543)
                {
                    _2554 = shifted.z > ((floorZ + 2.9500000476837158203125f) + 0.07999999821186065673828125f);
                }
                else
                {
                    _2554 = _2543;
                }
                if (_2554)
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
                bool2 _2635 = (d <= 1).xx;
                float2 wn = float2(_2635.x ? float2(1.0f, 0.0f).x : float2(0.0f, 1.0f).x, _2635.y ? float2(1.0f, 0.0f).y : float2(0.0f, 1.0f).y);
                if (d <= 1)
                {
                    _2640 = clamp(atS.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _2640 = clamp(atS.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pS = _2640;
                if (d <= 1)
                {
                    _2661 = clamp(atR.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _2661 = clamp(atR.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pR = _2661;
                if (d == 0)
                {
                    _2681 = cMin;
                }
                else
                {
                    if (d == 1)
                    {
                        _2688 = float2(cMax.x, cMin.y);
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _2699 = cMin;
                        }
                        else
                        {
                            _2699 = float2(cMin.x, cMax.y);
                        }
                        _2688 = _2699;
                    }
                    _2681 = _2688;
                }
                float2 segA = _2681;
                if (d == 0)
                {
                    _2715 = float2(cMin.x, cMax.y);
                }
                else
                {
                    if (d == 1)
                    {
                        _2726 = cMax;
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _2733 = float2(cMax.x, cMin.y);
                        }
                        else
                        {
                            _2733 = cMax;
                        }
                        _2726 = _2733;
                    }
                    _2715 = _2726;
                }
                float2 segB = _2715;
                float2 clS = lerp(segA, segB, pS.xx);
                float2 clR = lerp(segA, segB, pR.xx);
                float dS = length(atS - clS);
                float dR = length(atR - clR);
                bool useR = (dot(atR - clR, wn) >= (-0.0199999995529651641845703125f)) && (dR < dS);
                float dist = useR ? dR : dS;
                float w = 1.0f - smoothstep(0.07999999821186065673828125f, 0.1599999964237213134765625f, dist);
                if (w > 0.0f)
                {
                    bool2 _2797 = useR.xx;
                    float2 closest = float2(_2797.x ? clR.x : clS.x, _2797.y ? clR.y : clS.y);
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
                            _2890 = (column > 0.0f) || (column < (-1.0f));
                        }
                        else
                        {
                            _2890 = (column < 0.0f) || (column > 1.0f);
                        }
                        bestOverhangs = _2890;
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
                    bool2 _3008 = useR_1.xx;
                    float2 closest_1 = float2(_3008.x ? clR_1.x : clS_1.x, _3008.y ? clR_1.y : clS_1.y);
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
                        _3051 = (camDelta_1 < (-0.20000000298023223876953125f)) ? 0.449999988079071044921875f : 0.14000000059604644775390625f;
                    }
                    else
                    {
                        _3051 = 0.0f;
                    }
                    float endPen_1 = _3051;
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
                    bool2 _3190 = useR_2.xx;
                    float2 closest_2 = float2(_3190.x ? clR_2.x : clS_2.x, _3190.y ? clR_2.y : clS_2.y);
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
    bool _1564 = max(n.x, n.y) > 0.89999997615814208984375f;
    bool _1575;
    if (_1564)
    {
        _1575 = max(abs(delta.x), abs(delta.y)) < 0.100000001490116119384765625f;
    }
    else
    {
        _1575 = _1564;
    }
    if (_1575)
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
    bool _4133 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _4143;
    if (!_4133)
    {
        _4143 = op0.x >= float(oSize.x);
    }
    else
    {
        _4143 = _4133;
    }
    bool _4152;
    if (!_4143)
    {
        _4152 = op0.y >= float(halfH);
    }
    else
    {
        _4152 = _4143;
    }
    if (_4152)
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
    bool _4217 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _4227;
    if (!_4217)
    {
        _4227 = op1.x >= float(oSize.x);
    }
    else
    {
        _4227 = _4217;
    }
    bool _4236;
    if (!_4227)
    {
        _4236 = op1.y >= float(halfH);
    }
    else
    {
        _4236 = _4227;
    }
    if (_4236)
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
    uint _1650_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _1650_dummy_parameter));
    int2 param = mSize;
    int bandH = indoorBandH(param);
    int2 param_1 = mSize;
    int param_2 = bandH;
    int stories = indoorStories(param_1, param_2);
    float2 cell = (lot.xy + ambient_frame.w.xx) - 0.5f.xx;
    int2 base = int2(floor(cell));
    float2 f = clamp(((frac(cell) - 0.5f.xx) / 0.20000000298023223876953125f.xx) + 0.5f.xx, 0.0f.xx, 1.0f.xx);
    float sum = 0.0f;
    float _1700;
    float _1713;
    float2 _1847;
    float2 _1853;
    for (int i = 0; i < 4; i++)
    {
        if ((i & 1) == 1)
        {
            _1700 = f.x;
        }
        else
        {
            _1700 = 1.0f - f.x;
        }
        if ((i >> 1) == 1)
        {
            _1713 = f.y;
        }
        else
        {
            _1713 = 1.0f - f.y;
        }
        float weight = _1700 * _1713;
        int2 at = base + int2(i & 1, i >> 1);
        int2 param_3 = at;
        int param_4 = 0;
        int param_5 = mSize.x;
        int param_6 = bandH;
        int4 data = indoorData(param_3, param_4, param_5, param_6);
        bool _1743 = i == 0;
        bool _1750;
        if (_1743)
        {
            int4 param_7 = data;
            _1750 = structureDistance(param_7) >= 2;
        }
        else
        {
            _1750 = _1743;
        }
        if (_1750)
        {
            return 0.0f;
        }
        int baseCode = data.y;
        bool _1758 = baseCode == 0;
        bool _1766;
        if (!_1758)
        {
            _1766 = (data.w & 2) == 0;
        }
        else
        {
            _1766 = _1758;
        }
        if (_1766)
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
            _1847 = float2(1.0f, -1.0f);
        }
        else
        {
            if (part == 2)
            {
                _1853 = float2(-1.0f, 1.0f);
            }
            else
            {
                bool2 _1859 = (part == 3).xx;
                _1853 = float2(_1859.x ? (-1.0f).xx.x : 1.0f.xx.x, _1859.y ? (-1.0f).xx.y : 1.0f.xx.y);
            }
            _1847 = _1853;
        }
        float2 toward = _1847;
        sum += (weight * smoothstep(-0.0599999986588954925537109375f, 0.0599999986588954925537109375f, dot(((lot.xy + ambient_frame.w.xx) - float2(at)) - 0.5f.xx, toward)));
    }
    return sum;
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

int4 indoorCell(int2 at, int row)
{
    uint _1206_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1206_dummy_parameter));
    int2 param = size;
    int bandH = indoorBandH(param);
    bool _1212 = row < 0;
    bool _1223;
    if (!_1212)
    {
        int2 param_1 = size;
        int param_2 = bandH;
        _1223 = row >= indoorStories(param_1, param_2);
    }
    else
    {
        _1223 = _1212;
    }
    if (_1223)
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
    float2 _1950;
    if (part == 1)
    {
        _1950 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _1956;
        if (part == 2)
        {
            _1956 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _1962 = (part == 3).xx;
            _1956 = float2(_1962.x ? (-1.0f).xx.x : 1.0f.xx.x, _1962.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _1950 = _1956;
    }
    float2 toward = _1950;
    return dot(localU - 0.5f.xx, toward) >= 0.0f;
}

float lampFoundationVis(float3 here, float3 lampLot, float topZ)
{
    bool3 _4606 = (here.z < lampLot.z).xxx;
    float3 lo = float3(_4606.x ? here.x : lampLot.x, _4606.y ? here.y : lampLot.y, _4606.z ? here.z : lampLot.z);
    bool3 _4616 = (here.z < lampLot.z).xxx;
    float3 hi = float3(_4616.x ? lampLot.x : here.x, _4616.y ? lampLot.y : here.y, _4616.z ? lampLot.z : here.z);
    if (topZ < (-1000.0f))
    {
        return 1.0f;
    }
    float depth = topZ - lo.z;
    bool _4630 = depth < 0.0599999986588954925537109375f;
    bool _4640;
    if (!_4630)
    {
        _4640 = hi.z < (topZ + 0.0500000007450580596923828125f);
    }
    else
    {
        _4640 = _4630;
    }
    if (_4640)
    {
        return 1.0f;
    }
    float t = depth / (hi.z - lo.z);
    float2 dirXY = hi.xy - lo.xy;
    float lenXY = length(dirXY);
    float2 _4671;
    if (lenXY > 9.9999997473787516355514526367188e-05f)
    {
        _4671 = (dirXY / lenXY.xx) * 0.039999999105930328369140625f;
    }
    else
    {
        _4671 = 0.0f.xx;
    }
    float2 p = ((lo.xy + (dirXY * t)) + _4671) + ambient_frame.w.xx;
    int2 c = int2(floor(p));
    int2 param = c;
    int param_1 = 0;
    int4 slab = indoorCell(param, param_1);
    bool _4699 = (slab.z & 8) == 0;
    bool _4715;
    if (!_4699)
    {
        int param_2 = slab.y;
        int param_3 = 0;
        float param_4 = topZ - 1.0f;
        _4715 = abs(floorHeight(param_2, param_3, param_4) - topZ) > 0.20000000298023223876953125f;
    }
    else
    {
        _4715 = _4699;
    }
    bool _4730;
    if (!_4715)
    {
        int param_5 = slab.z & 7;
        float2 param_6 = p - float2(c);
        _4730 = !inCellPart(param_5, param_6);
    }
    else
    {
        _4730 = _4715;
    }
    if (_4730)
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
    float _4902;
    for (int s = sMin; s <= sMax; s++)
    {
        float nomZ = base0 + (float(s) * 2.9500000476837158203125f);
        bool _4861 = nomZ > (zMin + 0.0500000007450580596923828125f);
        bool _4868;
        if (_4861)
        {
            _4868 = nomZ < (zMax - 0.0500000007450580596923828125f);
        }
        else
        {
            _4868 = _4861;
        }
        bool between = _4868;
        bool _4871 = onFlatFloor > 0.5f;
        bool _4880;
        if (_4871)
        {
            _4880 = lampLot.z < (here.z - 0.20000000298023223876953125f);
        }
        else
        {
            _4880 = _4871;
        }
        bool _4889;
        if (_4880)
        {
            _4889 = abs(here.z - nomZ) < 0.23999999463558197021484375f;
        }
        else
        {
            _4889 = _4880;
        }
        bool underReceiverFloor = _4889;
        if ((!between) && (!underReceiverFloor))
        {
            continue;
        }
        if (abs(dz) > 9.9999997473787516355514526367188e-05f)
        {
            _4902 = clamp((nomZ - lampLot.z) / dz, 0.0f, 1.0f);
        }
        else
        {
            _4902 = 1.0f;
        }
        float t = _4902;
        float2 p = lerp(lampLot.xy, here.xy, t.xx) + ambient_frame.w.xx;
        int2 c = int2(floor(p));
        int2 param_9 = c;
        int param_10 = s;
        int4 slab = indoorCell(param_9, param_10);
        int param_11 = slab.y;
        int param_12 = s;
        float param_13 = nomZ;
        float slabZ = floorHeight(param_11, param_12, param_13);
        bool _4949 = slabZ > (zMin + 0.0500000007450580596923828125f);
        bool _4956;
        if (_4949)
        {
            _4956 = slabZ < (zMax - 0.0500000007450580596923828125f);
        }
        else
        {
            _4956 = _4949;
        }
        bool slabBetween = _4956;
        bool _4959 = onFlatFloor > 0.5f;
        bool _4967;
        if (_4959)
        {
            _4967 = lampLot.z < (slabZ - 0.20000000298023223876953125f);
        }
        else
        {
            _4967 = _4959;
        }
        bool _4976;
        if (_4967)
        {
            _4976 = abs(here.z - slabZ) < 0.23999999463558197021484375f;
        }
        else
        {
            _4976 = _4967;
        }
        bool slabUnderFloor = _4976;
        bool _4979 = slabBetween || slabUnderFloor;
        bool _4985;
        if (_4979)
        {
            _4985 = slab.y != 0;
        }
        else
        {
            _4985 = _4979;
        }
        bool _4998;
        if (_4985)
        {
            int param_14 = slab.z & 7;
            float2 param_15 = p - float2(c);
            _4998 = inCellPart(param_14, param_15);
        }
        else
        {
            _4998 = _4985;
        }
        if (_4998)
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
    float2 _1303;
    if (part == 1)
    {
        _1303 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _1311;
        if (part == 2)
        {
            _1311 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _1321 = (part == 3).xx;
            _1311 = float2(_1321.x ? (-1.0f).xx.x : 1.0f.xx.x, _1321.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _1303 = _1311;
    }
    float2 toward = _1303;
    return (dot(localU - 0.5f.xx, toward) >= 0.0f) ? room : 0;
}

int rayRoom(int2 cell, int4 ground, int row, float2 localU)
{
    bool _1337 = ground.y == 0;
    bool _1345;
    if (!_1337)
    {
        _1345 = (ground.w & 2) == 0;
    }
    else
    {
        _1345 = _1337;
    }
    if (_1345)
    {
        return 0;
    }
    int4 _1351;
    if (row == 0)
    {
        _1351 = ground;
    }
    else
    {
        int2 param = cell;
        int param_1 = row;
        _1351 = indoorCell(param, param_1);
    }
    int4 param_2 = _1351;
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
    uint _5042_dummy_parameter;
    int2 maskTexSize = int2(spvTextureSize(indoorMap, uint(0), _5042_dummy_parameter));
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
    float _5196;
    int _5252;
    float _5273;
    float _5296;
    float _5372;
    int2 _5444;
    float2 _5522;
    for (int i = 0; i < 28; i++)
    {
        bool _5136 = cell.x < 0;
        bool _5142;
        if (_5136)
        {
            _5142 = stepDir.x <= 0;
        }
        else
        {
            _5142 = _5136;
        }
        bool _5157;
        if (!_5142)
        {
            bool _5150 = cell.x >= maskTexSize.x;
            bool _5156;
            if (_5150)
            {
                _5156 = stepDir.x >= 0;
            }
            else
            {
                _5156 = _5150;
            }
            _5157 = _5156;
        }
        else
        {
            _5157 = _5142;
        }
        bool _5170;
        if (!_5157)
        {
            bool _5163 = cell.y < 0;
            bool _5169;
            if (_5163)
            {
                _5169 = stepDir.y <= 0;
            }
            else
            {
                _5169 = _5163;
            }
            _5170 = _5169;
        }
        else
        {
            _5170 = _5157;
        }
        bool _5184;
        if (!_5170)
        {
            bool _5177 = cell.y >= maskBandH;
            bool _5183;
            if (_5177)
            {
                _5183 = stepDir.y >= 0;
            }
            else
            {
                _5183 = _5177;
            }
            _5184 = _5183;
        }
        else
        {
            _5184 = _5170;
        }
        if (_5184)
        {
            break;
        }
        bool alongX = next.x < next.y;
        if (alongX)
        {
            _5196 = next.x;
        }
        else
        {
            _5196 = next.y;
        }
        float t = _5196;
        float segEnd = min(t, maxT);
        int cellCode0 = cellData.y;
        if ((segEnd > tPrev) && (cellCode0 != 0))
        {
            float zMid = here.z + ((0.5f * (tPrev + segEnd)) * rise);
            float cellBase0 = ambient_contact.w + (float(cellCode0 - 1) / 8.0f);
            int rowCell = clamp(int(floor(((zMid - cellBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
            if (rowCell == 0)
            {
                _5252 = cellData.z;
            }
            else
            {
                int2 param_9 = cell;
                int param_10 = 2;
                int param_11 = rowCell;
                _5252 = maskCatAt(param_9, param_10, param_11);
            }
            int part = _5252 & 7;
            if (part != 0)
            {
                if (part <= 2)
                {
                    _5273 = direction.x - direction.y;
                }
                else
                {
                    _5273 = direction.x + direction.y;
                }
                float denom = _5273;
                if (abs(denom) > 9.9999997473787516355514526367188e-05f)
                {
                    if (part <= 2)
                    {
                        _5296 = ((start.y - float(cell.y)) - (start.x - float(cell.x))) / denom;
                    }
                    else
                    {
                        _5296 = ((1.0f - (start.x - float(cell.x))) - (start.y - float(cell.y))) / denom;
                    }
                    float tDiag = _5296;
                    bool _5336 = tDiag > max(tPrev, 0.02999999932944774627685546875f);
                    bool _5343;
                    if (_5336)
                    {
                        _5343 = tDiag <= (segEnd + 9.9999997473787516355514526367188e-05f);
                    }
                    else
                    {
                        _5343 = _5336;
                    }
                    if (_5343)
                    {
                        float2 uDiag = (start + (direction * tDiag)) - float2(cell);
                        bool _5359 = all(bool2(uDiag.x >= (-0.00999999977648258209228515625f).xx.x, uDiag.y >= (-0.00999999977648258209228515625f).xx.y));
                        bool _5366;
                        if (_5359)
                        {
                            _5366 = all(bool2(uDiag.x <= 1.0099999904632568359375f.xx.x, uDiag.y <= 1.0099999904632568359375f.xx.y));
                        }
                        else
                        {
                            _5366 = _5359;
                        }
                        if (_5366)
                        {
                            if (rowCell == 0)
                            {
                                _5372 = cellBase0;
                            }
                            else
                            {
                                int2 param_12 = cell;
                                int param_13 = rowCell;
                                float param_14 = cellBase0 + (float(rowCell) * 2.9500000476837158203125f);
                                _5372 = floorAt(param_12, param_13, param_14);
                            }
                            float floorH = _5372;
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
            _5444 = int2(stepDir.x, 0);
        }
        else
        {
            _5444 = int2(0, stepDir.y);
        }
        int2 to = cell + _5444;
        int2 param_15 = to;
        int param_16 = 0;
        int param_17 = maskTexSize.x;
        int param_18 = maskBandH;
        int4 toData = indoorData(param_15, param_16, param_17, param_18);
        int toCode0 = toData.y;
        bool _5470 = t > 0.02999999932944774627685546875f;
        bool _5480;
        if (_5470)
        {
            _5480 = ((cellData.w | toData.w) & 2) != 0;
        }
        else
        {
            _5480 = _5470;
        }
        bool _5487;
        if (_5480)
        {
            _5487 = (cellCode0 | toCode0) != 0;
        }
        else
        {
            _5487 = _5480;
        }
        if (_5487)
        {
            float zCross = here.z + (t * rise);
            int param_19 = cellCode0;
            int param_20 = toCode0;
            float base0 = wallBase(param_19, param_20);
            int row = clamp(int(floor(((zCross - base0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
            float2 crossing = start + (direction * t);
            if (alongX)
            {
                _5522 = float2(float(stepDir.x), 0.0f);
            }
            else
            {
                _5522 = float2(0.0f, float(stepDir.y));
            }
            float2 edgeStep = _5522;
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
            bool _5569 = roomA != roomB;
            bool _5577;
            if (_5569)
            {
                _5577 = (roomA > 0) || (roomB > 0);
            }
            else
            {
                _5577 = _5569;
            }
            if (_5577)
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
    bool _3376 = xy.x < (-0.449999988079071044921875f);
    bool _3383;
    if (!_3376)
    {
        _3383 = xy.y < (-0.449999988079071044921875f);
    }
    else
    {
        _3383 = _3376;
    }
    bool _3393;
    if (!_3383)
    {
        _3393 = xy.x > (lotSz.x + 0.449999988079071044921875f);
    }
    else
    {
        _3393 = _3383;
    }
    bool _3403;
    if (!_3393)
    {
        _3403 = xy.y > (lotSz.y + 0.449999988079071044921875f);
    }
    else
    {
        _3403 = _3393;
    }
    if (_3403)
    {
        return false;
    }
    float2 param = xy;
    int param_1 = size;
    int2 cell = voxelCell(param, param_1);
    int2 delta = abs(cell - cachedCell);
    bool _3420 = cachedBounds.x == 0;
    bool _3431;
    if (_3420)
    {
        _3431 = max(delta.x, delta.y) < cachedBounds.y;
    }
    else
    {
        _3431 = _3420;
    }
    if (_3431)
    {
        return false;
    }
    int2 param_2 = cell;
    int2 param_3 = cachedCell;
    int4 param_4 = cachedBounds;
    int4 _3442 = voxelColumn(param_2, param_3, param_4);
    cachedCell = param_3;
    cachedBounds = param_4;
    int4 bounds = _3442;
    bool _3447 = bounds.x == 0;
    bool _3461;
    if (!_3447)
    {
        _3461 = qMinZ > ((float(bounds.x - 1) * 0.125f) - 3.61999988555908203125f);
    }
    else
    {
        _3461 = _3447;
    }
    if (_3461)
    {
        return false;
    }
    bool _3467 = bounds.y > 0;
    bool _3479;
    if (_3467)
    {
        _3479 = qMaxZ < ((float(bounds.y - 1) * 0.125f) - 4.38000011444091796875f);
    }
    else
    {
        _3479 = _3467;
    }
    if (_3479)
    {
        return false;
    }
    bool _3485 = bounds.z == 0;
    bool _3497;
    if (!_3485)
    {
        _3497 = qMinZ > ((float(bounds.z - 1) * 0.125f) - 3.61999988555908203125f);
    }
    else
    {
        _3497 = _3485;
    }
    if (_3497)
    {
        bool _3502 = bounds.w == 0;
        bool _3514;
        if (!_3502)
        {
            _3514 = qMaxZ < ((float(bounds.w - 1) * 0.125f) - 4.38000011444091796875f);
        }
        else
        {
            _3514 = _3502;
        }
        if (_3514)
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
    bool _3584 = maxR < 0.5f;
    bool _3595;
    if (!_3584)
    {
        _3595 = (maxR - 14.8999996185302734375f) < (kMin - pad);
    }
    else
    {
        _3595 = _3584;
    }
    if (_3595)
    {
        return 0.0f;
    }
    float4 gG = 0.0f.xxxx;
    bool _3605 = (kMin - pad) < (-15.0f);
    bool _3625;
    if (!_3605)
    {
        float4 param = floor(gR + 0.5f.xxxx) - 16.0f.xxxx;
        float param_1 = kMin - pad;
        float param_2 = kMin + kTop;
        _3625 = hullNeedsFraction(param, param_1, param_2);
    }
    else
    {
        _3625 = _3605;
    }
    if (_3625)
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
    bool _3833 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _3843;
    if (!_3833)
    {
        _3843 = op0.x >= float(oSize.x);
    }
    else
    {
        _3843 = _3833;
    }
    bool _3852;
    if (!_3843)
    {
        _3852 = op0.y >= float(halfH);
    }
    else
    {
        _3852 = _3843;
    }
    if (_3852)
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
    bool _3940 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _3950;
    if (!_3940)
    {
        _3950 = op1.x >= float(oSize.x);
    }
    else
    {
        _3950 = _3940;
    }
    bool _3959;
    if (!_3950)
    {
        _3959 = op1.y >= float(halfH);
    }
    else
    {
        _3959 = _3950;
    }
    if (_3959)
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
    float2 _4359 = (-marginPx).xx;
    bool _4361 = any(bool2(op0Mid.x < _4359.x, op0Mid.y < _4359.y));
    bool _4373;
    if (!_4361)
    {
        _4373 = op0Mid.x >= (float(oSize.x) + marginPx);
    }
    else
    {
        _4373 = _4361;
    }
    bool _4384;
    if (!_4373)
    {
        _4384 = op0Mid.y >= (float(halfH) + marginPx);
    }
    else
    {
        _4384 = _4373;
    }
    if (_4384)
    {
        return;
    }
    float3 qBMid = float3(lotSz.y - qMid.y, qMid.x, qMid.z);
    float2 op1Mid = float2(((qBMid.x - qBMid.y) + lotSz.x) * 16.0f, (((qBMid.x + qBMid.y) * 8.0f) - (qBMid.z * 20.0f)) + topMarginHalf);
    float2 _4425 = (-marginPx).xx;
    bool _4427 = any(bool2(op1Mid.x < _4425.x, op1Mid.y < _4425.y));
    bool _4439;
    if (!_4427)
    {
        _4439 = op1Mid.x >= (float(oSize.x) + marginPx);
    }
    else
    {
        _4439 = _4427;
    }
    bool _4450;
    if (!_4439)
    {
        _4450 = op1Mid.y >= (float(halfH) + marginPx);
    }
    else
    {
        _4450 = _4439;
    }
    if (_4450)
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
    float3 _4540[4] = { -offA, -offB, offB, offA };
    float3 offsets[4] = _4540;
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
        float4 _4589 = min(laneLit, (1.0f - occ).xxxx);
        int4 _4592 = i.xxxx;
        bool4 _4593 = bool4(int4(0, 1, 2, 3).x == _4592.x, int4(0, 1, 2, 3).y == _4592.y, int4(0, 1, 2, 3).z == _4592.z, int4(0, 1, 2, 3).w == _4592.w);
        laneLit = float4(_4593.x ? _4589.x : laneLit.x, _4593.y ? _4589.y : laneLit.y, _4593.z ? _4589.z : laneLit.z, _4593.w ? _4589.w : laneLit.w);
    }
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
    uint _5754_dummy_parameter;
    float2 gridSize = float2(int2(spvTextureSize(heightMap, uint(0), _5754_dummy_parameter)));
    int2 hMax = int2(gridSize) - int2(1, 1);
    uint _5764_dummy_parameter;
    int2 vSize = int2(spvTextureSize(voxelMap, uint(0), _5764_dummy_parameter));
    bool hasVoxels = vSize.x > 1;
    float2 invVSize = 1.0f.xx / float2(max(vSize, int2(1, 1)));
    uint _5780_dummy_parameter;
    float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _5780_dummy_parameter)));
    int _5784;
    if (hasVoxels)
    {
        int2 param = vSize;
        _5784 = voxelAoRows(param);
    }
    else
    {
        _5784 = 1;
    }
    int vAoRows = _5784;
    int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
    uint _5803_dummy_parameter;
    int columnSize = int2(spvTextureSize(contactMap, uint(0), _5803_dummy_parameter)).x;
    bool hasColBounds = hasVoxels && (columnSize > 1);
    int2 cachedColumn = int2(-1, -1);
    int4 cachedBounds = int4(0, 0, 0, 0);
    float vTopMarginHalf = float(64 + (256 * vAoRows));
    int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
    float2 lotSz = max(ambient_drift.zw, 1.0f.xx);
    float2 rayProj = float2(32.0f * (outDir.x - outDir.y), (16.0f * (outDir.x + outDir.y)) - (40.0f * outDir.z));
    float projLen = length(rayProj);
    float2 _5854;
    if (projLen > 0.001000000047497451305389404296875f)
    {
        _5854 = rayProj / projLen.xx;
    }
    else
    {
        _5854 = float2(1.0f, 0.0f);
    }
    float2 rayDirPx = _5854;
    float2 rayPerp = float2(-rayDirPx.y, rayDirPx.x);
    float wScale = max(ambient_shadowView.z, 0.5f);
    float drBase = clamp(1.5f / max(projLen, 20.0f), 0.05200000107288360595703125f, 0.0719999969005584716796875f);
    float spanR = rEnd - rStart;
    float farAccel = max(0.0f, (spanR - (32.0f * drBase)) / 496.0f);
    float signedKeyRate = (outDir.x + outDir.y) + (0.800000011920928955078125f * outDir.z);
    float keyRate = abs(signedKeyRate);
    float keyPerPx = signedKeyRate / max(projLen * wScale, 1.0f);
    float horizLen = length(outDir.xy);
    float2 _5922;
    if (horizLen > 9.9999997473787516355514526367188e-05f)
    {
        _5922 = outDir.xy / horizLen.xx;
    }
    else
    {
        _5922 = float2(1.0f, 0.0f);
    }
    float2 lampAzimuth = _5922;
    float2 _5935;
    if (horizLen > 9.9999997473787516355514526367188e-05f)
    {
        _5935 = (float2(-outDir.y, outDir.x) / horizLen.xx) * 1.4500000476837158203125f;
    }
    else
    {
        _5935 = float2(1.4500000476837158203125f, 0.0f);
    }
    float2 perpTexel = _5935;
    float lightRadiusScenePx = isFire ? 11.0f : 7.0f;
    float2 diskJitter = 0.0f.xx;
    bool3 _5964 = (abs(outDir.z) < 0.920000016689300537109375f).xxx;
    float3 refAxis = float3(_5964.x ? float3(0.0f, 0.0f, 1.0f).x : float3(1.0f, 0.0f, 0.0f).x, _5964.y ? float3(0.0f, 0.0f, 1.0f).y : float3(1.0f, 0.0f, 0.0f).y, _5964.z ? float3(0.0f, 0.0f, 1.0f).z : float3(1.0f, 0.0f, 0.0f).z);
    float3 coneU = normalize(cross(outDir, refAxis));
    float3 coneV = cross(outDir, coneU);
    float4 laneLit = 1.0f.xxxx;
    float2 simLaneLit = 1.0f.xx;
    float lampChebRate = max(max(abs(outDir.x), abs(outDir.y)), 9.9999997473787516355514526367188e-05f);
    float r = rStart;
    float solidRun = 0.0f;
    float lit = 1.0f;
    float _6100;
    float _6204;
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
        if (hasColBounds && true)
        {
            float3 qStart = lampLot + (outDir * r);
            float3 param_1 = qStart;
            float3 param_2 = lampLot;
            bool param_3 = isFire;
            bool _6044 = lampSampleMode(param_1, param_2, param_3) == 1;
            bool _6050;
            if (_6044)
            {
                _6050 = qStart.x >= 0.0f;
            }
            else
            {
                _6050 = _6044;
            }
            bool _6056;
            if (_6050)
            {
                _6056 = qStart.y >= 0.0f;
            }
            else
            {
                _6056 = _6050;
            }
            bool _6064;
            if (_6056)
            {
                _6064 = qStart.x < lotSz.x;
            }
            else
            {
                _6064 = _6056;
            }
            bool _6072;
            if (_6064)
            {
                _6072 = qStart.y < lotSz.y;
            }
            else
            {
                _6072 = _6064;
            }
            if (_6072)
            {
                float2 param_4 = qStart.xy;
                int param_5 = columnSize;
                int2 param_6 = voxelCell(param_4, param_5);
                int2 param_7 = cachedColumn;
                int4 param_8 = cachedBounds;
                int4 _6087 = voxelColumn(param_6, param_7, param_8);
                cachedColumn = param_7;
                cachedBounds = param_8;
                int4 column = _6087;
                if (column.x == 0)
                {
                    int dCheb = column.y;
                    if (dCheb >= 2)
                    {
                        _6100 = min(r + max(dr, (float(dCheb - 1) * 0.125f) / lampChebRate), rEnd);
                    }
                    else
                    {
                        _6100 = rNext;
                    }
                    r = _6100;
                    continue;
                }
            }
        }
        float rMid = r + (0.5f * stepLen);
        float3 q = lampLot + (outDir * rMid);
        float3 param_9 = q;
        float3 param_10 = lampLot;
        bool param_11 = isFire;
        int sampleMode = lampSampleMode(param_9, param_10, param_11);
        if (sampleMode != 0)
        {
            float2 texel = (q.xy + ambient_frame.w.xx) * ambient_frame.z;
            bool _6154 = all(bool2(texel.x >= 1.0f.xx.x, texel.y >= 1.0f.xx.y));
            bool _6163;
            if (_6154)
            {
                float2 _6160 = gridSize - 1.0f.xx;
                _6163 = all(bool2(texel.x <= _6160.x, texel.y <= _6160.y));
            }
            else
            {
                _6163 = _6154;
            }
            if (_6163)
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
                        _6204 = smoothstep(0.4199999868869781494140625f, 0.7200000286102294921875f, radial);
                    }
                    else
                    {
                        _6204 = (1.0f - smoothstep(0.2599999904632568359375f, 0.4199999868869781494140625f, radial)) * smoothstep(0.5f, 0.680000007152557373046875f, lampLot.z - q.z);
                    }
                    sourceFade *= _6204;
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
                        bool _6276 = !hasColBounds;
                        bool _6304;
                        if (!_6276)
                        {
                            float2 param_12 = q.xy;
                            float param_13 = q.z - halfDz;
                            float param_14 = q.z + halfDz;
                            int param_15 = columnSize;
                            float2 param_16 = lotSz;
                            int2 param_17 = cachedColumn;
                            int4 param_18 = cachedBounds;
                            bool _6301 = voxelColumnOverlap(param_12, param_13, param_14, param_15, param_16, param_17, param_18);
                            cachedColumn = param_17;
                            cachedBounds = param_18;
                            _6304 = _6301;
                        }
                        else
                        {
                            _6304 = _6276;
                        }
                        if (_6304)
                        {
                            float3 param_19 = q;
                            float3 param_20 = dQ;
                            float3 param_21 = coneU;
                            float3 param_22 = coneV;
                            float param_23 = rTiles;
                            float param_24 = pad;
                            float param_25 = kTop;
                            float param_26 = fade;
                            int2 param_27 = vSize;
                            int param_28 = vHalfH;
                            float param_29 = vTopMarginHalf;
                            int2 param_30 = vSliceMax;
                            float2 param_31 = lotSz;
                            float2 param_32 = invVSize;
                            float4 param_33 = laneLit;
                            stepHullCone4(param_19, param_20, param_21, param_22, param_23, param_24, param_25, param_26, param_27, param_28, param_29, param_30, param_31, param_32, param_33);
                            laneLit = param_33;
                        }
                    }
                    else
                    {
                        float3 qA = float3(lampLot.xy + (lampAzimuth * 0.4199999868869781494140625f), q.z);
                        float3 qB = float3(lampLot.xy - (lampAzimuth * 0.4199999868869781494140625f), q.z);
                        bool _6363 = !hasColBounds;
                        bool _6418;
                        if (!_6363)
                        {
                            float2 param_34 = qA.xy;
                            float param_35 = q.z - halfDz;
                            float param_36 = q.z + halfDz;
                            int param_37 = columnSize;
                            float2 param_38 = lotSz;
                            int2 param_39 = cachedColumn;
                            int4 param_40 = cachedBounds;
                            bool _6388 = voxelColumnOverlap(param_34, param_35, param_36, param_37, param_38, param_39, param_40);
                            cachedColumn = param_39;
                            cachedBounds = param_40;
                            bool _6417;
                            if (_6388)
                            {
                                float2 param_41 = qB.xy;
                                float param_42 = q.z - halfDz;
                                float param_43 = q.z + halfDz;
                                int param_44 = columnSize;
                                float2 param_45 = lotSz;
                                int2 param_46 = cachedColumn;
                                int4 param_47 = cachedBounds;
                                bool _6414 = voxelColumnOverlap(param_41, param_42, param_43, param_44, param_45, param_46, param_47);
                                cachedColumn = param_46;
                                cachedBounds = param_47;
                                _6417 = _6414;
                            }
                            else
                            {
                                _6417 = _6388;
                            }
                            _6418 = _6417;
                        }
                        else
                        {
                            _6418 = _6363;
                        }
                        if (_6418)
                        {
                            float4 litA = laneLit;
                            float4 litB = laneLit;
                            float3 param_48 = qA;
                            float3 param_49 = dQ;
                            float3 param_50 = coneU;
                            float3 param_51 = coneV;
                            float param_52 = rTiles;
                            float param_53 = pad;
                            float param_54 = kTop;
                            float param_55 = fade;
                            int2 param_56 = vSize;
                            int param_57 = vHalfH;
                            float param_58 = vTopMarginHalf;
                            int2 param_59 = vSliceMax;
                            float2 param_60 = lotSz;
                            float2 param_61 = invVSize;
                            float4 param_62 = litA;
                            stepHullCone4(param_48, param_49, param_50, param_51, param_52, param_53, param_54, param_55, param_56, param_57, param_58, param_59, param_60, param_61, param_62);
                            litA = param_62;
                            if (any(bool4(litA.x < laneLit.x, litA.y < laneLit.y, litA.z < laneLit.z, litA.w < laneLit.w)))
                            {
                                float3 param_63 = qB;
                                float3 param_64 = dQ;
                                float3 param_65 = coneU;
                                float3 param_66 = coneV;
                                float param_67 = rTiles;
                                float param_68 = pad;
                                float param_69 = kTop;
                                float param_70 = fade;
                                int2 param_71 = vSize;
                                int param_72 = vHalfH;
                                float param_73 = vTopMarginHalf;
                                int2 param_74 = vSliceMax;
                                float2 param_75 = lotSz;
                                float2 param_76 = invVSize;
                                float4 param_77 = litB;
                                stepHullCone4(param_63, param_64, param_65, param_66, param_67, param_68, param_69, param_70, param_71, param_72, param_73, param_74, param_75, param_76, param_77);
                                litB = param_77;
                                laneLit = max(litA, litB);
                            }
                        }
                    }
                    float maxLane = max(max(laneLit.x, laneLit.y), max(laneLit.z, laneLit.w));
                    float maxSim = max(simLaneLit.x, simLaneLit.y);
                    if (min(maxLane, maxSim) <= 0.008000000379979610443115234375f)
                    {
                        return 0.0f;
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

float4 bytesToTarget(float4 v)
{
    float3 c = floor((clamp(v.xyz, 0.0f.xxx, 1.0f.xxx) * 255.0f) + 0.5f.xxx) / 255.0f.xxx;
    return float4(lerp(c / 12.9200000762939453125f.xxx, pow((c + 0.054999999701976776123046875f.xxx) / 1.05499994754791259765625f.xxx, 2.400000095367431640625f.xxx), step(0.040449999272823333740234375f.xxx, c)), v.w);
}

void frag_main()
{
    int2 param = int2(gl_FragCoord.xy);
    if (surfaceKept(param))
    {
        discard;
    }
    noSurface();
    float _6877;
    if (ambient_extent.w > 0.5f)
    {
        _6877 = ambient_extent.w;
    }
    else
    {
        _6877 = 1.0f;
    }
    float ambScale = _6877;
    float2 param_1 = floor(gl_FragCoord.xy);
    float param_2 = ambScale;
    float2 rawPx = termPixel(param_1, param_2);
    bool _6898 = rawPx.x >= (ambient_extent.x + ambScale);
    bool _6909;
    if (!_6898)
    {
        _6909 = rawPx.y >= (ambient_extent.y + ambScale);
    }
    else
    {
        _6909 = _6898;
    }
    if (_6909)
    {
        noSurface();
        return;
    }
    int2 limitPx = max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0));
    int2 fullPx = clamp(int2(floor(rawPx)), int2(0, 0), limitPx);
    float2 pixel = float2(fullPx) + 0.5f.xx;
    float2 param_3 = pixel;
    float4 centre = positionAt(param_3);
    if (centre.w > 0.75f)
    {
        noSurface();
        return;
    }
    float scale = ambient_view.z;
    bool _6950 = ambient_drift.y <= 0.0f;
    bool _6958;
    if (_6950)
    {
        uint _6955_dummy_parameter;
        _6958 = int2(spvTextureSize(seasonalSurface, uint(0), _6955_dummy_parameter)).x > 1;
    }
    else
    {
        _6958 = _6950;
    }
    float4 _6959;
    if (_6958)
    {
        _6959 = seasonalSurface.Load(int3(fullPx, 0));
    }
    else
    {
        _6959 = 0.0f.xxxx;
    }
    float4 lift = _6959;
    bool onSnow = lift.z > 0.5f;
    float4 built = builtSurfaceMap.Load(int3(fullPx, 0));
    int kind = int((built.w * 4.0f) + 0.5f);
    int2 param_4 = fullPx;
    int2 param_5 = limitPx;
    int param_6 = kind;
    bool param_7 = onSnow;
    float4 param_8 = centre;
    float _6995 = receiverDepth(param_4, param_5, param_6, param_7, param_8);
    centre = param_8;
    float closedCentreDepth = _6995;
    int builtKind = ((centre.w < 0.25f) && (!onSnow)) ? kind : 0;
    float3 p = centre.xyz;
    float3 pSmooth = p;
    bool hasVertGrad = true;
    bool _7015 = centre.w < 0.25f;
    bool _7023;
    if (_7015)
    {
        uint _7020_dummy_parameter;
        _7023 = int2(spvTextureSize(simMaskMap, uint(0), _7020_dummy_parameter)).x > 1;
    }
    else
    {
        _7023 = _7015;
    }
    float4 _7024;
    if (_7023)
    {
        _7024 = simMaskMap.Load(int3(fullPx, 0));
    }
    else
    {
        _7024 = 0.0f.xxxx;
    }
    float4 sim = _7024;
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
            float3 param_9 = nSurf;
            normal = wrappedNormal(param_9);
            gradJump = 0.0f;
        }
        else
        {
            bool isSprite = centre.w < 0.25f;
            float _7089;
            if (isSprite)
            {
                _7089 = clamp(2.599999904632568359375f * scale, max(2.599999904632568359375f, ambScale * 1.35000002384185791015625f), max(5.5f, 2.599999904632568359375f * scale));
            }
            else
            {
                _7089 = clamp(1.75f * scale, max(1.75f, ambScale), max(4.0f, 1.75f * scale));
            }
            float _step = _7089;
            float maxCont = max(3.5f, (1.35000002384185791015625f * _step) / max(scale, 0.25f));
            float2 param_10 = pixel - float2(_step, 0.0f);
            float4 leftP = positionAt(param_10);
            float2 param_11 = pixel + float2(_step, 0.0f);
            float4 rightP = positionAt(param_11);
            float2 param_12 = pixel - float2(0.0f, _step);
            float4 upP = positionAt(param_12);
            float2 param_13 = pixel + float2(0.0f, _step);
            float4 downP = positionAt(param_13);
            float3 left = leftP.xyz;
            float3 right = rightP.xyz;
            float3 up = upP.xyz;
            float3 down = downP.xyz;
            bool _7164 = leftP.w < 0.75f;
            bool _7172;
            if (_7164)
            {
                _7172 = (leftP.w < 0.25f) == isSprite;
            }
            else
            {
                _7172 = _7164;
            }
            bool _7183;
            if (_7172)
            {
                _7183 = abs(p.z - left.z) < maxCont;
            }
            else
            {
                _7183 = _7172;
            }
            bool lOk = _7183;
            bool _7187 = rightP.w < 0.75f;
            bool _7195;
            if (_7187)
            {
                _7195 = (rightP.w < 0.25f) == isSprite;
            }
            else
            {
                _7195 = _7187;
            }
            bool _7206;
            if (_7195)
            {
                _7206 = abs(right.z - p.z) < maxCont;
            }
            else
            {
                _7206 = _7195;
            }
            bool rOk = _7206;
            bool _7210 = upP.w < 0.75f;
            bool _7218;
            if (_7210)
            {
                _7218 = (upP.w < 0.25f) == isSprite;
            }
            else
            {
                _7218 = _7210;
            }
            bool _7229;
            if (_7218)
            {
                _7229 = abs(p.z - up.z) < maxCont;
            }
            else
            {
                _7229 = _7218;
            }
            bool uOk = _7229;
            bool _7233 = downP.w < 0.75f;
            bool _7241;
            if (_7233)
            {
                _7241 = (downP.w < 0.25f) == isSprite;
            }
            else
            {
                _7241 = _7233;
            }
            bool _7252;
            if (_7241)
            {
                _7252 = abs(down.z - p.z) < maxCont;
            }
            else
            {
                _7252 = _7241;
            }
            bool dOk = _7252;
            float creaseTol = max(2.2000000476837158203125f, (0.550000011920928955078125f * _step) / max(scale, 0.25f));
            float dLx = p.z - left.z;
            float dRx = right.z - p.z;
            float dUy = p.z - up.z;
            float dDy = down.z - p.z;
            bool _7288 = lOk && rOk;
            bool _7297;
            if (_7288)
            {
                _7297 = abs(dRx - dLx) < creaseTol;
            }
            else
            {
                _7297 = _7288;
            }
            bool _7305;
            if (_7297)
            {
                _7305 = (dRx * dLx) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _7305 = _7297;
            }
            bool xSmooth = _7305;
            bool _7309 = uOk && dOk;
            bool _7318;
            if (_7309)
            {
                _7318 = abs(dDy - dUy) < creaseTol;
            }
            else
            {
                _7318 = _7309;
            }
            bool _7325;
            if (_7318)
            {
                _7325 = (dDy * dUy) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _7325 = _7318;
            }
            bool ySmooth = _7325;
            float dxSpan = _step;
            float dySpan = _step;
            float3 _7332;
            if (xSmooth)
            {
                _7332 = (right - left) * 0.5f;
            }
            else
            {
                float3 _7341;
                if (lOk)
                {
                    _7341 = p - left;
                }
                else
                {
                    float3 _7349;
                    if (rOk)
                    {
                        _7349 = right - p;
                    }
                    else
                    {
                        _7349 = float3(_step / max(scale, 0.25f), 0.0f, 0.0f);
                    }
                    _7341 = _7349;
                }
                _7332 = _7341;
            }
            float3 dx = _7332;
            float3 _7366;
            if (ySmooth)
            {
                _7366 = (down - up) * 0.5f;
            }
            else
            {
                float3 _7375;
                if (uOk)
                {
                    _7375 = p - up;
                }
                else
                {
                    float3 _7383;
                    if (dOk)
                    {
                        _7383 = down - p;
                    }
                    else
                    {
                        _7383 = float3(0.0f, _step / max(scale, 0.25f), 0.0f);
                    }
                    _7375 = _7383;
                }
                _7366 = _7375;
            }
            float3 dy = _7366;
            float fineStep = max(1.0f, ambScale);
            bool _7405 = (!lOk) && (!rOk);
            bool _7412;
            if (_7405)
            {
                _7412 = _step > (fineStep + 0.5f);
            }
            else
            {
                _7412 = _7405;
            }
            if (_7412)
            {
                float fineMaxCont = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_14 = pixel - float2(fineStep, 0.0f);
                float4 lfP = positionAt(param_14);
                float2 param_15 = pixel + float2(fineStep, 0.0f);
                float4 rfP = positionAt(param_15);
                bool _7440 = lfP.w < 0.75f;
                bool _7448;
                if (_7440)
                {
                    _7448 = (lfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _7448 = _7440;
                }
                bool _7459;
                if (_7448)
                {
                    _7459 = abs(p.z - lfP.z) < fineMaxCont;
                }
                else
                {
                    _7459 = _7448;
                }
                bool lfOk = _7459;
                bool _7463 = rfP.w < 0.75f;
                bool _7471;
                if (_7463)
                {
                    _7471 = (rfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _7471 = _7463;
                }
                bool _7482;
                if (_7471)
                {
                    _7482 = abs(rfP.z - p.z) < fineMaxCont;
                }
                else
                {
                    _7482 = _7471;
                }
                bool rfOk = _7482;
                if (lfOk || rfOk)
                {
                    dxSpan = fineStep;
                    float3 _7492;
                    if (lfOk && rfOk)
                    {
                        _7492 = (rfP.xyz - lfP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _7503;
                        if (lfOk)
                        {
                            _7503 = p - lfP.xyz;
                        }
                        else
                        {
                            _7503 = rfP.xyz - p;
                        }
                        _7492 = _7503;
                    }
                    dx = _7492;
                }
            }
            hasVertGrad = uOk || dOk;
            bool _7524 = (!uOk) && (!dOk);
            bool _7531;
            if (_7524)
            {
                _7531 = _step > (fineStep + 0.5f);
            }
            else
            {
                _7531 = _7524;
            }
            if (_7531)
            {
                float fineMaxCont_1 = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_16 = pixel - float2(0.0f, fineStep);
                float4 ufP = positionAt(param_16);
                float2 param_17 = pixel + float2(0.0f, fineStep);
                float4 dfP = positionAt(param_17);
                bool _7558 = ufP.w < 0.75f;
                bool _7566;
                if (_7558)
                {
                    _7566 = (ufP.w < 0.25f) == isSprite;
                }
                else
                {
                    _7566 = _7558;
                }
                bool _7577;
                if (_7566)
                {
                    _7577 = abs(p.z - ufP.z) < fineMaxCont_1;
                }
                else
                {
                    _7577 = _7566;
                }
                bool ufOk = _7577;
                bool _7581 = dfP.w < 0.75f;
                bool _7589;
                if (_7581)
                {
                    _7589 = (dfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _7589 = _7581;
                }
                bool _7600;
                if (_7589)
                {
                    _7600 = abs(dfP.z - p.z) < fineMaxCont_1;
                }
                else
                {
                    _7600 = _7589;
                }
                bool dfOk = _7600;
                hasVertGrad = ufOk || dfOk;
                if (hasVertGrad)
                {
                    dySpan = fineStep;
                    float3 _7611;
                    if (ufOk && dfOk)
                    {
                        _7611 = (dfP.xyz - ufP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _7622;
                        if (ufOk)
                        {
                            _7622 = p - ufP.xyz;
                        }
                        else
                        {
                            _7622 = dfP.xyz - p;
                        }
                        _7611 = _7622;
                    }
                    dy = _7611;
                }
            }
            if (isSprite)
            {
                float step2 = _step * 2.0f;
                float maxCont2 = max(6.0f, (1.5499999523162841796875f * step2) / max(scale, 0.25f));
                float2 param_18 = pixel - float2(step2, 0.0f);
                float4 l2P = positionAt(param_18);
                float2 param_19 = pixel + float2(step2, 0.0f);
                float4 r2P = positionAt(param_19);
                float2 param_20 = pixel - float2(0.0f, step2);
                float4 u2P = positionAt(param_20);
                float2 param_21 = pixel + float2(0.0f, step2);
                float4 d2P = positionAt(param_21);
                float3 l2 = l2P.xyz;
                float3 r2 = r2P.xyz;
                float3 u2 = u2P.xyz;
                float3 d2 = d2P.xyz;
                bool _7698;
                if (lOk)
                {
                    _7698 = l2P.w < 0.25f;
                }
                else
                {
                    _7698 = lOk;
                }
                bool _7709;
                if (_7698)
                {
                    _7709 = abs(left.z - l2.z) < maxCont;
                }
                else
                {
                    _7709 = _7698;
                }
                bool _7720;
                if (_7709)
                {
                    _7720 = abs(p.z - l2.z) < maxCont2;
                }
                else
                {
                    _7720 = _7709;
                }
                bool _7737;
                if (_7720)
                {
                    _7737 = abs((p.z - left.z) - (left.z - l2.z)) < creaseTol;
                }
                else
                {
                    _7737 = _7720;
                }
                bool l2Ok = _7737;
                bool _7745;
                if (rOk)
                {
                    _7745 = r2P.w < 0.25f;
                }
                else
                {
                    _7745 = rOk;
                }
                bool _7756;
                if (_7745)
                {
                    _7756 = abs(r2.z - right.z) < maxCont;
                }
                else
                {
                    _7756 = _7745;
                }
                bool _7767;
                if (_7756)
                {
                    _7767 = abs(r2.z - p.z) < maxCont2;
                }
                else
                {
                    _7767 = _7756;
                }
                bool _7784;
                if (_7767)
                {
                    _7784 = abs((r2.z - right.z) - (right.z - p.z)) < creaseTol;
                }
                else
                {
                    _7784 = _7767;
                }
                bool r2Ok = _7784;
                bool _7792;
                if (uOk)
                {
                    _7792 = u2P.w < 0.25f;
                }
                else
                {
                    _7792 = uOk;
                }
                bool _7803;
                if (_7792)
                {
                    _7803 = abs(up.z - u2.z) < maxCont;
                }
                else
                {
                    _7803 = _7792;
                }
                bool _7814;
                if (_7803)
                {
                    _7814 = abs(p.z - u2.z) < maxCont2;
                }
                else
                {
                    _7814 = _7803;
                }
                bool _7831;
                if (_7814)
                {
                    _7831 = abs((p.z - up.z) - (up.z - u2.z)) < creaseTol;
                }
                else
                {
                    _7831 = _7814;
                }
                bool u2Ok = _7831;
                bool _7839;
                if (dOk)
                {
                    _7839 = d2P.w < 0.25f;
                }
                else
                {
                    _7839 = dOk;
                }
                bool _7850;
                if (_7839)
                {
                    _7850 = abs(d2.z - down.z) < maxCont;
                }
                else
                {
                    _7850 = _7839;
                }
                bool _7861;
                if (_7850)
                {
                    _7861 = abs(d2.z - p.z) < maxCont2;
                }
                else
                {
                    _7861 = _7850;
                }
                bool _7878;
                if (_7861)
                {
                    _7878 = abs((d2.z - down.z) - (down.z - p.z)) < creaseTol;
                }
                else
                {
                    _7878 = _7861;
                }
                bool d2Ok = _7878;
                if ((xSmooth && l2Ok) && r2Ok)
                {
                    dx = (r2 - l2) * 0.25f;
                }
                else
                {
                    if (((!xSmooth) && lOk) && rOk)
                    {
                        float _7901;
                        if (l2Ok)
                        {
                            _7901 = abs((p.z - left.z) - (left.z - l2.z));
                        }
                        else
                        {
                            _7901 = 10000.0f;
                        }
                        float errL = _7901;
                        float _7921;
                        if (r2Ok)
                        {
                            _7921 = abs((r2.z - right.z) - (right.z - p.z));
                        }
                        else
                        {
                            _7921 = 10000.0f;
                        }
                        float errR = _7921;
                        float3 _7941;
                        if (errR < errL)
                        {
                            float3 _7945;
                            if (r2Ok)
                            {
                                _7945 = (r2 - p) * 0.5f;
                            }
                            else
                            {
                                _7945 = right - p;
                            }
                            _7941 = _7945;
                        }
                        else
                        {
                            float3 _7959;
                            if (l2Ok)
                            {
                                _7959 = (p - l2) * 0.5f;
                            }
                            else
                            {
                                _7959 = p - left;
                            }
                            _7941 = _7959;
                        }
                        dx = _7941;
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
                        float _7994;
                        if (u2Ok)
                        {
                            _7994 = abs((p.z - up.z) - (up.z - u2.z));
                        }
                        else
                        {
                            _7994 = 10000.0f;
                        }
                        float errU = _7994;
                        float _8013;
                        if (d2Ok)
                        {
                            _8013 = abs((d2.z - down.z) - (down.z - p.z));
                        }
                        else
                        {
                            _8013 = 10000.0f;
                        }
                        float errD = _8013;
                        float3 _8033;
                        if (errD < errU)
                        {
                            float3 _8037;
                            if (d2Ok)
                            {
                                _8037 = (d2 - p) * 0.5f;
                            }
                            else
                            {
                                _8037 = down - p;
                            }
                            _8033 = _8037;
                        }
                        else
                        {
                            float3 _8051;
                            if (u2Ok)
                            {
                                _8051 = (p - u2) * 0.5f;
                            }
                            else
                            {
                                _8051 = p - up;
                            }
                            _8033 = _8051;
                        }
                        dy = _8033;
                    }
                }
                float zSum = p.z * 2.0f;
                float zW = 2.0f;
                bool _8076;
                if (lOk)
                {
                    _8076 = xSmooth || (!rOk);
                }
                else
                {
                    _8076 = lOk;
                }
                bool _8086;
                if (_8076)
                {
                    _8086 = abs(left.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _8086 = _8076;
                }
                if (_8086)
                {
                    zSum += left.z;
                    zW += 1.0f;
                }
                bool _8102;
                if (rOk)
                {
                    _8102 = xSmooth || (!lOk);
                }
                else
                {
                    _8102 = rOk;
                }
                bool _8112;
                if (_8102)
                {
                    _8112 = abs(right.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _8112 = _8102;
                }
                if (_8112)
                {
                    zSum += right.z;
                    zW += 1.0f;
                }
                bool _8128;
                if (uOk)
                {
                    _8128 = ySmooth || (!dOk);
                }
                else
                {
                    _8128 = uOk;
                }
                bool _8138;
                if (_8128)
                {
                    _8138 = abs(up.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _8138 = _8128;
                }
                if (_8138)
                {
                    zSum += up.z;
                    zW += 1.0f;
                }
                bool _8154;
                if (dOk)
                {
                    _8154 = ySmooth || (!uOk);
                }
                else
                {
                    _8154 = dOk;
                }
                bool _8164;
                if (_8154)
                {
                    _8164 = abs(down.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _8164 = _8154;
                }
                if (_8164)
                {
                    zSum += down.z;
                    zW += 1.0f;
                }
                bool _8175 = xSmooth && l2Ok;
                bool _8186;
                if (_8175)
                {
                    _8186 = abs(l2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _8186 = _8175;
                }
                if (_8186)
                {
                    zSum += (l2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _8198 = xSmooth && r2Ok;
                bool _8208;
                if (_8198)
                {
                    _8208 = abs(r2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _8208 = _8198;
                }
                if (_8208)
                {
                    zSum += (r2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _8220 = ySmooth && u2Ok;
                bool _8230;
                if (_8220)
                {
                    _8230 = abs(u2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _8230 = _8220;
                }
                if (_8230)
                {
                    zSum += (u2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _8242 = ySmooth && d2Ok;
                bool _8252;
                if (_8242)
                {
                    _8252 = abs(d2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _8252 = _8242;
                }
                if (_8252)
                {
                    zSum += (d2.z * 0.5f);
                    zW += 0.5f;
                }
                pSmooth.z = zSum / zW;
            }
            float3 rawCross = cross(dy, dx);
            float rawLen = length(rawCross);
            float3 _8276;
            if (rawLen > 9.9999997473787516355514526367188e-06f)
            {
                _8276 = rawCross / rawLen.xxx;
            }
            else
            {
                _8276 = float3(0.0f, 0.0f, 1.0f);
            }
            float3 n_1 = _8276;
            if (n_1.z < 0.0f)
            {
                n_1 = -n_1;
            }
            nSurf = n_1;
            gradJump = max(abs(dx.z) / max(dxSpan / scale, 0.5f), abs(dy.z) / max(dySpan / scale, 0.5f));
            float3 _8313;
            if (centre.w > 0.25f)
            {
                _8313 = n_1;
            }
            else
            {
                float3 param_22 = n_1;
                _8313 = wrappedNormal(param_22);
            }
            normal = _8313;
        }
    }
    uint _8325_dummy_parameter;
    int2 vSize = int2(spvTextureSize(voxelMap, uint(0), _8325_dummy_parameter));
    bool hasVoxels = vSize.x > 1;
    int _8332;
    if (hasVoxels)
    {
        int2 param_23 = vSize;
        _8332 = voxelAoRows(param_23);
    }
    else
    {
        _8332 = 1;
    }
    int vAoRows = _8332;
    int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
    float vTopMarginHalf = float(64 + (256 * vAoRows));
    int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
    float2 lotSz = max(ambient_drift.zw, 1.0f.xx);
    float occlusion = 1.0f;
    float3 bentNormal = normal;
    bool hasObjectGTAO = false;
    bool worldSpaceAO = true;
    float _8374;
    if (centre.w < 0.25f)
    {
        _8374 = (0.62000000476837158203125f - closedCentreDepth) / 0.0030000000260770320892333984375f;
    }
    else
    {
        _8374 = ((0.62000000476837158203125f - groundMap.Load(int3(fullPx, 0)).x) / 0.0030000000260770320892333984375f) + ambient_view.w;
    }
    float key = _8374;
    float2 param_24 = p.xy;
    float param_25 = key;
    bool param_26 = centre.w > 0.25f;
    float2 param_27 = ambient_frame.xy;
    float3 here = lotPoint(param_24, param_25, param_26, param_27);
    if (centre.w < 0.25f)
    {
        float3 param_28 = here;
        float4 param_29 = built;
        here = roomPoint(param_28, param_29);
    }
    float riseHere;
    if (centre.w > 0.25f)
    {
        riseHere = 0.0f;
    }
    else
    {
        bool _8426 = ambient_sunLot.w > 0.0f;
        bool _8434;
        if (_8426)
        {
            uint _8431_dummy_parameter;
            _8434 = int2(spvTextureSize(overheadMap, uint(0), _8431_dummy_parameter)).x > 1;
        }
        else
        {
            _8434 = _8426;
        }
        if (_8434)
        {
            float2 param_30 = pixel;
            float gAtHere = groundAt(param_30);
            float _8444;
            if (gAtHere > (-10000.0f))
            {
                float2 param_31 = p.xy;
                float param_32 = gAtHere / 27.7128124237060546875f;
                bool param_33 = true;
                float2 param_34 = ambient_frame.xy;
                _8444 = lotPoint(param_31, param_32, param_33, param_34).z;
            }
            else
            {
                float2 param_35 = here.xy;
                float param_36 = ambient_contact.w;
                _8444 = terrainBaseClamped(param_35, param_36);
            }
            float fallbackBaseZ = _8444;
            float2 param_37 = here.xy;
            float param_38 = fallbackBaseZ;
            float groundBaseZ = terrainBaseAt(param_37, param_38);
            riseHere = max(0.0f, here.z - groundBaseZ) * 40.0f;
        }
        else
        {
            float2 param_39 = pixel;
            bool _8486 = groundAt(param_39) < (-10000.0f);
            bool _8495;
            if (!_8486)
            {
                float2 param_40 = pixel + float2(0.0f, 4.0f);
                _8495 = groundAt(param_40) < (-10000.0f);
            }
            else
            {
                _8495 = _8486;
            }
            float _8496;
            if (_8495)
            {
                _8496 = max(20.0f, (here.z - ambient_contact.w) * 40.0f);
            }
            else
            {
                float2 param_41 = pixel;
                float param_42 = p.z;
                _8496 = riseAt(param_41, param_42);
            }
            riseHere = _8496;
        }
    }
    float _8524;
    if ((centre.w > 0.25f) || (riseHere >= 6.0f))
    {
        _8524 = 1.0f;
    }
    else
    {
        float2 param_43 = pixel;
        float param_44 = here.z;
        float param_45 = scale;
        _8524 = spriteFlatness(param_43, param_44, param_45);
    }
    float onGround = (1.0f - smoothstep(2.0f, 6.0f, riseHere)) * _8524;
    float4 param_46 = lift;
    float3 snowOffset = snowSurfaceOffset(param_46);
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
    int2 param_47 = hereCell;
    int param_48 = 0;
    float param_49 = here.z;
    float hereBase0 = floorAt(param_47, param_48, param_49);
    int candUpperRow = clamp(int(floor(((here.z - hereBase0) / 2.9500000476837158203125f) + 0.5f)), 1, max(1, (storiesCount - 1)));
    float _8589;
    if (candUpperRow < storiesCount)
    {
        int2 param_50 = hereCell;
        int param_51 = candUpperRow;
        float param_52 = -100.0f;
        _8589 = floorAt(param_50, param_51, param_52);
    }
    else
    {
        _8589 = -100.0f;
    }
    float floor2Z = _8589;
    float _8605;
    if (floor2Z > (-50.0f))
    {
        _8605 = (1.0f - smoothstep(0.07999999821186065673828125f, 0.2199999988079071044921875f, abs(here.z - floor2Z))) * smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
    }
    else
    {
        _8605 = 0.0f;
    }
    float onLevel2Floor = _8605;
    float _8625;
    if (floor2Z > (-50.0f))
    {
        _8625 = floor2Z;
    }
    else
    {
        float _8633;
        if (candUpperRow < storiesCount)
        {
            _8633 = hereBase0 + (float(candUpperRow) * 2.9500000476837158203125f);
        }
        else
        {
            _8633 = -100.0f;
        }
        _8625 = _8633;
    }
    float seamZ = _8625;
    float rimKeyShift = smoothstep(0.449999988079071044921875f, 0.75f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f))) * 0.100000001490116119384765625f;
    bool _8651 = builtKind == 1;
    bool _8660;
    if (_8651)
    {
        int2 param_53 = hereCell;
        int param_54 = 1;
        int param_55 = 0;
        _8660 = maskCatAt(param_53, param_54, param_55) != 0;
    }
    else
    {
        _8660 = _8651;
    }
    bool _8669;
    if (_8660)
    {
        _8669 = abs(here.z - hereBase0) < 0.1500000059604644775390625f;
    }
    else
    {
        _8669 = _8660;
    }
    float _8670;
    if (_8669)
    {
        _8670 = smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
    }
    else
    {
        _8670 = 0.0f;
    }
    float onRaisedFloor = _8670;
    onGround = max(onGround, onRaisedFloor);
    float slabRim = 0.0f;
    float slabDz = 0.0f;
    bool _8690 = ((builtKind == 0) || (builtKind == 1)) && (!onSnow);
    bool _8696;
    if (_8690)
    {
        _8696 = centre.w < 0.25f;
    }
    else
    {
        _8696 = _8690;
    }
    bool _8699 = _8696 && (seamZ > (-50.0f));
    bool _8707;
    if (_8699)
    {
        _8707 = here.z >= (seamZ - 0.0599999986588954925537109375f);
    }
    else
    {
        _8707 = _8699;
    }
    bool _8715;
    if (_8707)
    {
        _8715 = here.z <= (seamZ + 0.23999999463558197021484375f);
    }
    else
    {
        _8715 = _8707;
    }
    if (_8715)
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
            float _8803 = matchArchWall(param_61, param_62, param_63, param_64, param_65, param_66);
            float3 tmpPos = param_65;
            float2 tmpN = param_66;
            float rimWall = _8803;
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
    uint _8823_dummy_parameter;
    bool _8831 = ((int2(spvTextureSize(simMaskMap, uint(0), _8823_dummy_parameter)).x <= 1) && (onDynamicSim < 0.9900000095367431640625f)) && hasVoxels;
    bool _8837;
    if (_8831)
    {
        _8837 = ambient_shadowView.w > 0.5f;
    }
    else
    {
        _8837 = _8831;
    }
    bool _8843;
    if (_8837)
    {
        _8843 = centre.w < 0.25f;
    }
    else
    {
        _8843 = _8837;
    }
    if (_8843)
    {
        float2 wpSelf = ambient_shadowView.xy + (p.xy * ambient_shadowView.z);
        bool _8861 = wpSelf.x >= ambient_dynShadowBounds.x;
        bool _8869;
        if (_8861)
        {
            _8869 = wpSelf.y >= ambient_dynShadowBounds.y;
        }
        else
        {
            _8869 = _8861;
        }
        bool _8877;
        if (_8869)
        {
            _8877 = wpSelf.x <= ambient_dynShadowBounds.z;
        }
        else
        {
            _8877 = _8869;
        }
        bool _8885;
        if (_8877)
        {
            _8885 = wpSelf.y <= ambient_dynShadowBounds.w;
        }
        else
        {
            _8885 = _8877;
        }
        if (_8885)
        {
            uint _8891_dummy_parameter;
            float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _8891_dummy_parameter)));
            bool _8895 = all(bool2(wpSelf.x >= 0.0f.xx.x, wpSelf.y >= 0.0f.xx.y));
            bool _8902;
            if (_8895)
            {
                _8902 = all(bool2(wpSelf.x < wSize.x, wpSelf.y < wSize.y));
            }
            else
            {
                _8902 = _8895;
            }
            if (_8902)
            {
                float wSelf = worldDepthMap.Load(int3(clamp(int2(floor(wpSelf)), int2(0, 0), int2(wSize) - int2(1, 1)), 0)).x;
                bool _8920 = wSelf < 0.99989998340606689453125f;
                bool _8930;
                if (_8920)
                {
                    _8930 = abs(((0.62000000476837158203125f - wSelf) / 0.0030000000260770320892333984375f) - key) < 0.07999999821186065673828125f;
                }
                else
                {
                    _8930 = _8920;
                }
                if (_8930)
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
        float2 param_67 = p.xy;
        float param_68 = key;
        float2 param_69 = matchedWallN;
        matchedWallPos = builtWallPoint(param_67, param_68, param_69);
        archWallMatch = 1.0f;
    }
    else
    {
        bool _8965 = builtKind == 0;
        bool _8974;
        if (!_8965)
        {
            _8974 = (builtKind == 1) && (slabRim > 0.5f);
        }
        else
        {
            _8974 = _8965;
        }
        bool _8979 = (_8974 && worldSpaceAO) && (!onSnow);
        bool _8985;
        if (_8979)
        {
            _8985 = centre.w < 0.25f;
        }
        else
        {
            _8985 = _8979;
        }
        if (((_8985 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f))
        {
            float _9002;
            if (hasVertGrad && (slabRim < 0.5f))
            {
                _9002 = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
            }
            else
            {
                _9002 = 0.0f;
            }
            float upCheck = _9002;
            float wallStoryRel = max(0.0f, (here.z - hereBase0) - (floor(max(0.0f, (here.z - hereBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f) * 2.9500000476837158203125f));
            float midWallBand = smoothstep(0.4600000083446502685546875f, 0.60000002384185791015625f, wallStoryRel) * (1.0f - smoothstep(2.6700000762939453125f, 2.809999942779541015625f, wallStoryRel));
            float upLo = lerp(0.2800000011920928955078125f, 0.560000002384185791015625f, midWallBand);
            float upHi = lerp(0.439999997615814208984375f, 0.7200000286102294921875f, midWallBand);
            if (upCheck < upHi)
            {
                float wallKey = key - (slabRim * rimKeyShift);
                float _9070;
                if (slabRim > 0.5f)
                {
                    _9070 = 0.0f;
                }
                else
                {
                    _9070 = nSurf.x;
                }
                float3 param_70 = here + float3(0.0f, 0.0f, slabDz);
                float2 param_71 = p.xy - float2(0.0f, 40.0f * slabDz);
                float param_72 = wallKey + (0.800000011920928955078125f * slabDz);
                float param_73 = _9070;
                float3 param_74;
                float2 param_75;
                float _9083 = matchArchWall(param_70, param_71, param_72, param_73, param_74, param_75);
                matchedWallPos = param_74;
                matchedWallN = param_75;
                archWallMatch = _9083;
                if (archWallMatch > 0.001000000047497451305389404296875f)
                {
                    if (slabRim > 0.5f)
                    {
                        matchedWallPos.z = here.z;
                    }
                    archWallMatch *= (1.0f - smoothstep(upLo, upHi, upCheck));
                    float _9107;
                    if (slabRim > 0.5f)
                    {
                        _9107 = 0.0f;
                    }
                    else
                    {
                        _9107 = smoothstep(0.02999999932944774627685546875f, 0.100000001490116119384765625f, dot(here.xy - matchedWallPos.xy, matchedWallN));
                    }
                    float frontOfWall = _9107;
                    if (hasVoxels && (frontOfWall > 0.001000000047497451305389404296875f))
                    {
                        float3 param_76 = here;
                        int2 param_77 = vSize;
                        int param_78 = vHalfH;
                        float param_79 = vTopMarginHalf;
                        int2 param_80 = vSliceMax;
                        float2 param_81 = lotSz;
                        float param_82 = 0.07999999821186065673828125f;
                        float selfHull = frontOfWall * dualViewHullSolid(param_76, param_77, param_78, param_79, param_80, param_81, param_82);
                        archWallMatch *= (1.0f - smoothstep(0.180000007152557373046875f, 0.579999983310699462890625f, selfHull));
                    }
                }
            }
        }
    }
    bool _9155 = ((!onSnow) && hasVertGrad) && (archWallMatch < 0.5f);
    bool _9161;
    if (_9155)
    {
        _9161 = centre.w < 0.25f;
    }
    else
    {
        _9161 = _9155;
    }
    bool _9164 = _9161 && (onLevel2Floor < 0.25f);
    bool _9170;
    if (_9164)
    {
        _9170 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _9170 = _9164;
    }
    bool _9174 = _9170 && (riseHere > 108.0f);
    bool _9181;
    if (_9174)
    {
        float3 param_83 = here;
        _9181 = indoors(param_83) < 0.20000000298023223876953125f;
    }
    else
    {
        _9181 = _9174;
    }
    float _9182;
    if (_9181)
    {
        _9182 = (smoothstep(108.0f, 116.0f, riseHere) * smoothstep(0.319999992847442626953125f, 0.60000002384185791015625f, dot(normal, float3(0.0f, -0.866025388240814208984375f, 0.5f)))) * (1.0f - archWallMatch);
    }
    else
    {
        _9182 = 0.0f;
    }
    float highRoof = _9182;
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
    float2 _9247;
    if (length(nLot.xy) > 0.1500000059604644775390625f)
    {
        _9247 = normalize(nLot.xy);
    }
    else
    {
        _9247 = 0.0f.xx;
    }
    float2 horizN = _9247;
    float gableWall = 0.0f;
    bool _9264 = ((worldSpaceAO && (!onSnow)) && hasVertGrad) && (archWallMatch < 0.9900000095367431640625f);
    bool _9270;
    if (_9264)
    {
        _9270 = centre.w < 0.25f;
    }
    else
    {
        _9270 = _9264;
    }
    bool _9279 = ((_9270 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f);
    bool _9285;
    if (_9279)
    {
        _9285 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _9285 = _9279;
    }
    bool _9289 = _9285 && (riseHere > 102.0f);
    bool _9296;
    if (_9289)
    {
        float3 param_84 = here;
        _9296 = indoors(param_84) < 0.20000000298023223876953125f;
    }
    else
    {
        _9296 = _9289;
    }
    if (_9296)
    {
        float upAbs = abs(nUp);
        bool _9303 = upAbs < 0.319999992847442626953125f;
        bool _9310;
        if (_9303)
        {
            _9310 = length(nLot.xy) > 0.5f;
        }
        else
        {
            _9310 = _9303;
        }
        if (_9310)
        {
            gableWall = (smoothstep(102.0f, 112.0f, riseHere) * (1.0f - smoothstep(0.180000007152557373046875f, 0.319999992847442626953125f, upAbs))) * (1.0f - archWallMatch);
            if (hasVoxels && (gableWall > 0.001000000047497451305389404296875f))
            {
                float3 param_85 = here;
                int2 param_86 = vSize;
                int param_87 = vHalfH;
                float param_88 = vTopMarginHalf;
                int2 param_89 = vSliceMax;
                float2 param_90 = lotSz;
                float param_91 = 0.1599999964237213134765625f;
                float gHull = dualViewHullSolid(param_85, param_86, param_87, param_88, param_89, param_90, param_91);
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
            float3 param_92 = wallViewN;
            normal = normalize(lerp(normal, wrappedNormal(param_92), archWallMatch.xxx));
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
        float3 param_93 = hereSurf + float3(insideOffset, 0.0f);
        inside = indoors(param_93);
    }
    float isObjectSprite = (((float(centre.w < 0.25f) * (1.0f - onFlatFloor)) * (1.0f - isVertical)) * (1.0f - roofCalm)) * (1.0f - onDynamicSim);
    float3 pLamp = float3(p.xy, ((here.x + here.y) + (0.800000011920928955078125f * here.z)) * 27.7128124237060546875f);
    int count = 0;
    float2 param_94 = pixel;
    uint2 candidates = lampsAt(param_94);
    while (((candidates.x | candidates.y) != 0u) && (count < 4))
    {
        uint2 param_95 = candidates;
        int _9525 = nextLamp(param_95);
        candidates = param_95;
        int index = _9525;
        float4 lamp = ambient_lamps[index];
        bool isFire = lamp.w < 0.0f;
        if (distance(float3(lamp.xy, lamp.z * 27.7128124237060546875f), pLamp) >= (ambient_lamp.y * (isFire ? 1.5f : 1.35000002384185791015625f)))
        {
            continue;
        }
        float2 param_96 = lamp.xy;
        float param_97 = lamp.z;
        bool param_98 = false;
        float2 param_99 = ambient_frame.xy;
        float3 lampLot = lotPoint(param_96, param_97, param_98, param_99);
        bool _9569 = roofCalm > 0.20000000298023223876953125f;
        bool _9584;
        if (!_9569)
        {
            bool _9574 = inside < 0.25f;
            bool _9583;
            if (_9574)
            {
                _9583 = hereSurf.z > (lampLot.z + 1.0f);
            }
            else
            {
                _9583 = _9574;
            }
            _9584 = _9583;
        }
        else
        {
            _9584 = _9569;
        }
        bool _9591;
        if (_9584)
        {
            float3 param_100 = lampLot;
            _9591 = indoors(param_100) > 0.25f;
        }
        else
        {
            _9591 = _9584;
        }
        if (_9591)
        {
            continue;
        }
        float3 param_101 = hereSurf;
        float3 param_102 = lampLot;
        float param_103 = onFlatFloor;
        float sameSide = lampFloorVis(param_101, param_102, param_103);
        if (sameSide <= 0.00999999977648258209228515625f)
        {
            continue;
        }
        float3 param_104 = hereSurf;
        float3 param_105 = lampLot;
        float param_106 = onFlatFloor;
        float2 param_107 = horizN;
        sameSide *= lampWallVis(param_104, param_105, param_106, param_107);
        if (sameSide <= 0.00999999977648258209228515625f)
        {
            continue;
        }
        int4 _9627 = count.xxxx;
        bool4 lane = bool4(int4(0, 1, 2, 3).x == _9627.x, int4(0, 1, 2, 3).y == _9627.y, int4(0, 1, 2, 3).z == _9627.z, int4(0, 1, 2, 3).w == _9627.w);
        float4 _9641 = ((float(index) * 16.0f) + (0.5f * max(1.0f, floor((sameSide * 31.0f) + 0.5f)))).xxxx;
        slots = float4(lane.x ? _9641.x : slots.x, lane.y ? _9641.y : slots.y, lane.z ? _9641.z : slots.z, lane.w ? _9641.w : slots.w);
        float3 param_108 = hereSurf;
        float3 param_109 = 0.0f.xxx;
        float3 param_110 = lampLot;
        float param_111 = onFlatFloor;
        float param_112 = isVertical;
        float param_113 = nUp;
        float2 param_114 = lerp(horizN, 0.0f.xx, onDynamicSim.xx);
        bool param_115 = isFire;
        float param_116 = onDynamicSim;
        float shade = sameSide * lampMarch(param_108, param_109, param_110, param_111, param_112, param_113, param_114, param_115, param_116);
        float4 _9670 = shade.xxxx;
        shades = float4(lane.x ? _9670.x : shades.x, lane.y ? _9670.y : shades.y, lane.z ? _9670.z : shades.z, lane.w ? _9670.w : shades.w);
        count++;
    }
    float4 param_117 = shades;
    shades = bytesToTarget(param_117);
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.slots = slots;
    stage_output.shades = shades;
    return stage_output;
}
