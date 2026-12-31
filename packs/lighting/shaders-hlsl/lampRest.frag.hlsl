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
Texture2D<float4> slotMap : register(t12, space2);
SamplerState _slotMap_sampler : register(s12, space2);
Texture2D<float4> builtSurfaceMap : register(t10, space2);
SamplerState _builtSurfaceMap_sampler : register(s10, space2);

static float4 gl_FragCoord;
static float4 rest;

struct SPIRV_Cross_Input
{
    float4 gl_FragCoord : SV_Position;
};

struct SPIRV_Cross_Output
{
    float4 rest : SV_Target0;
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

uint spvPackHalf2x16(float2 value)
{
    uint2 Packed = f32tof16(value);
    return Packed.x | (Packed.y << 16);
}

float2 spvUnpackHalf2x16(uint value)
{
    return f16tof32(uint2(value & 0xffff, value >> 16));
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
    uint _6915_dummy_parameter;
    float _6918;
    if (int2(spvTextureSize(simMaskMap, uint(0), _6915_dummy_parameter)).x > 1)
    {
        _6918 = simMaskMap.Load(int3(at, 0)).x;
    }
    else
    {
        _6918 = 0.0f;
    }
    float cover = _6918;
    uint _6932_dummy_parameter;
    float4 _6935;
    if (int2(spvTextureSize(seasonalSurface, uint(0), _6932_dummy_parameter)).x > 1)
    {
        _6935 = seasonalSurface.Load(int3(at, 0));
    }
    else
    {
        _6935 = 0.0f.xxxx;
    }
    float4 snow = _6935;
    uint rest_1 = (uint((cover * 127.0f) + 0.5f) + (131u * uint(max(0.0f, dot(snow, float4(1.0f, 2.0f, 4.0f, 8.0f)) + 16.0f) * 50.0f))) & 4095u;
    return float4(uint4(depth, depth >> uint(8), (depth >> uint(16)) | (rest_1 << uint(4)), rest_1 >> uint(4)) & uint4(255u, 255u, 255u, 255u)) / 255.0f.xxxx;
}

bool keyChanged(int2 texel, float s)
{
    uint _6988_dummy_parameter;
    float4 param = keyMap.Load(int3(clamp(texel, int2(0, 0), int2(spvTextureSize(keyMap, uint(0), _6988_dummy_parameter)) - int2(1, 1)), 0));
    float4 kept = bytesFromTarget(param);
    int2 param_1 = texel;
    float param_2 = s;
    float4 _7003 = abs(kept - surfaceKeyAt(param_1, param_2));
    return any(bool4(_7003.x > 0.00196078442968428134918212890625f.xxxx.x, _7003.y > 0.00196078442968428134918212890625f.xxxx.y, _7003.z > 0.00196078442968428134918212890625f.xxxx.z, _7003.w > 0.00196078442968428134918212890625f.xxxx.w));
}

bool surfaceKept(int2 texel)
{
    uint _7012_dummy_parameter;
    if (int2(spvTextureSize(keyMap, uint(0), _7012_dummy_parameter)).x <= 1)
    {
        return false;
    }
    float _7022;
    if (ambient_extent.w > 0.5f)
    {
        _7022 = ambient_extent.w;
    }
    else
    {
        _7022 = 1.0f;
    }
    float s = _7022;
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
        bool _7082 = keyChanged(param_2, param_3);
        bool _7094;
        if (!_7082)
        {
            int2 param_4 = texel - int2(r, 0);
            float param_5 = s;
            _7094 = keyChanged(param_4, param_5);
        }
        else
        {
            _7094 = _7082;
        }
        bool _7106;
        if (!_7094)
        {
            int2 param_6 = texel + int2(0, r);
            float param_7 = s;
            _7106 = keyChanged(param_6, param_7);
        }
        else
        {
            _7106 = _7094;
        }
        bool _7118;
        if (!_7106)
        {
            int2 param_8 = texel - int2(0, r);
            float param_9 = s;
            _7118 = keyChanged(param_8, param_9);
        }
        else
        {
            _7118 = _7106;
        }
        if (_7118)
        {
            return false;
        }
    }
    return true;
}

float lampBitsToHalf(uint bits)
{
    float v = spvUnpackHalf2x16((bits & 16383u) + 8192u).x;
    float _6842;
    if ((bits & 16384u) != 0u)
    {
        _6842 = -v;
    }
    else
    {
        _6842 = v;
    }
    return _6842;
}

void noSurface()
{
    uint param = 0u;
    uint param_1 = 0u;
    rest = float4(0.0f, 0.0f, lampBitsToHalf(param), lampBitsToHalf(param_1));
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
    bool _624 = rawDepth >= 1.0f;
    bool _639;
    if (_624)
    {
        bool _628 = dR2 >= 1.0f;
        bool _638;
        if (!_628)
        {
            _638 = abs(dL2 - dR2) >= 0.00179999996908009052276611328125f;
        }
        else
        {
            _638 = _628;
        }
        _639 = _638;
    }
    else
    {
        _639 = _624;
    }
    if (_639)
    {
        return rawDepth;
    }
    float dU2 = min(depthMap.Load(int3(clamp(fullPx - int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx - int2(0, s2), int2(0, 0), limitPx), 0)).x);
    float dD2 = min(depthMap.Load(int3(clamp(fullPx + int2(0, s1), int2(0, 0), limitPx), 0)).x, depthMap.Load(int3(clamp(fullPx + int2(0, s2), int2(0, 0), limitPx), 0)).x);
    if (rawDepth >= 1.0f)
    {
        bool _695 = max(dU2, dD2) < 1.0f;
        bool _703;
        if (_695)
        {
            _703 = abs(dU2 - dD2) < 0.00179999996908009052276611328125f;
        }
        else
        {
            _703 = _695;
        }
        if (_703)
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
    bool _786 = bridge < 1.0f;
    bool _794;
    if (_786)
    {
        _794 = (rawDepth - bridge) > 0.000349999987520277500152587890625f;
    }
    else
    {
        _794 = _786;
    }
    return _794 ? bridge : rawDepth;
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
    float _382;
    if (terrain)
    {
        _382 = ((16.0f * key) - local.y) / 40.0f;
    }
    else
    {
        _382 = ((16.0f * key) - local.y) / 52.799999237060546875f;
    }
    float h = _382;
    float _405;
    if (terrain)
    {
        _405 = key;
    }
    else
    {
        _405 = key - (0.800000011920928955078125f * h);
    }
    float s = _405;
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
    int _1143;
    if ((orient & 1) == 0)
    {
        _1143 = int(ambient_drift.w + 0.5f);
    }
    else
    {
        _1143 = int(ambient_drift.z + 0.5f);
    }
    int hTiles = _1143;
    int margin = int(ambient_frame.w + 0.5f);
    int _1164;
    if (hTiles > 0)
    {
        _1164 = hTiles + (2 * margin);
    }
    else
    {
        _1164 = size.x;
    }
    return _1164;
}

int indoorStories(int2 size, int bandH)
{
    int _1180;
    if (size.x <= 1)
    {
        _1180 = 2;
    }
    else
    {
        _1180 = max(1, (size.y / (2 * bandH)));
    }
    return _1180;
}

int4 indoorData(int2 at, int row, int width, int bandH)
{
    bool _1230 = width <= 1;
    bool _1237;
    if (!_1230)
    {
        _1237 = at.x < 0;
    }
    else
    {
        _1237 = _1230;
    }
    bool _1244;
    if (!_1237)
    {
        _1244 = at.y < 0;
    }
    else
    {
        _1244 = _1237;
    }
    bool _1252;
    if (!_1244)
    {
        _1252 = at.x >= width;
    }
    else
    {
        _1252 = _1244;
    }
    bool _1260;
    if (!_1252)
    {
        _1260 = at.y >= bandH;
    }
    else
    {
        _1260 = _1252;
    }
    if (_1260)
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
    uint _1452_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1452_dummy_parameter));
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
    float _1480;
    if (code == 0)
    {
        _1480 = fallback;
    }
    else
    {
        _1480 = (ambient_contact.w + (float(row) * 2.9500000476837158203125f)) + (float(code - 1) / 8.0f);
    }
    return _1480;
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
    bool _1971 = built.w > 0.100000001490116119384765625f;
    bool _1978;
    if (!_1971)
    {
        _1978 = built.x < 0.5f;
    }
    else
    {
        _1978 = _1971;
    }
    if (_1978)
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
    float _1031;
    if (ground < 1.0f)
    {
        _1031 = (((0.62000000476837158203125f - ground) / 0.0030000000260770320892333984375f) + ambient_view.w) * 27.7128124237060546875f;
    }
    else
    {
        _1031 = -100000.0f;
    }
    return _1031;
}

float terrainBaseClamped(float2 _point, float fallback)
{
    float2 size = ambient_drift.zw;
    bool _2207 = size.x <= 0.0f;
    bool _2214;
    if (!_2207)
    {
        _2214 = size.y <= 0.0f;
    }
    else
    {
        _2214 = _2207;
    }
    if (_2214)
    {
        return fallback;
    }
    int orientation = int(ambient_clouds.z + 0.5f);
    float2 _2227;
    if (orientation == 1)
    {
        _2227 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2241;
        if (orientation == 2)
        {
            _2241 = size - _point;
        }
        else
        {
            float2 _2250;
            if (orientation == 3)
            {
                _2250 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2250 = _point;
            }
            _2241 = _2250;
        }
        _2227 = _2241;
    }
    float2 source = _2227;
    uint _2269_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2269_dummy_parameter));
    bool _2276 = mapSize.y >= (mapSize.x * 2);
    bool _2282;
    if (_2276)
    {
        _2282 = mapSize.x > 1;
    }
    else
    {
        _2282 = _2276;
    }
    int2 _2283;
    if (_2282)
    {
        _2283 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2283 = mapSize;
    }
    int2 baseSize = _2283;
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
    float2 _2067;
    if (orientation == 1)
    {
        _2067 = float2(_point.y, size.y - _point.x);
    }
    else
    {
        float2 _2081;
        if (orientation == 2)
        {
            _2081 = size - _point;
        }
        else
        {
            float2 _2090;
            if (orientation == 3)
            {
                _2090 = float2(size.x - _point.y, _point.x);
            }
            else
            {
                _2090 = _point;
            }
            _2081 = _2090;
        }
        _2067 = _2081;
    }
    float2 source = _2067;
    bool _2109 = any(bool2(source.x < 0.0f.xx.x, source.y < 0.0f.xx.y));
    bool _2117;
    if (!_2109)
    {
        _2117 = any(bool2(source.x >= size.x, source.y >= size.y));
    }
    else
    {
        _2117 = _2109;
    }
    if (_2117)
    {
        return fallback;
    }
    uint _2126_dummy_parameter;
    int2 mapSize = int2(spvTextureSize(overheadMap, uint(0), _2126_dummy_parameter));
    bool _2133 = mapSize.y >= (mapSize.x * 2);
    bool _2139;
    if (_2133)
    {
        _2139 = mapSize.x > 1;
    }
    else
    {
        _2139 = _2133;
    }
    int2 _2140;
    if (_2139)
    {
        _2140 = int2(mapSize.x, mapSize.x);
    }
    else
    {
        _2140 = mapSize;
    }
    int2 baseSize = _2140;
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
    float _3390;
    if (slope > 0.100000001490116119384765625f)
    {
        _3390 = max(0.0f, (z - ground) / ((slope * 4.0f) / 3.0f));
    }
    else
    {
        _3390 = 0.0f;
    }
    return _3390;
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
    float3 _1048;
    if (lift.z > 0.5f)
    {
        _1048 = float3(1.25f, 1.25f, 1.0f) * lift.y;
    }
    else
    {
        _1048 = 0.0f.xxx;
    }
    return _1048;
}

int indoorStories()
{
    uint _1197_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1197_dummy_parameter));
    int2 param = size;
    int2 param_1 = size;
    int param_2 = indoorBandH(param);
    return indoorStories(param_1, param_2);
}

float matchArchWall(float3 rawHere, float2 sceneXY, float rawKey, float nSurfX, out float3 outWallPos, out float2 outWallN)
{
    outWallPos = rawHere;
    outWallN = 0.0f.xx;
    uint _2356_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _2356_dummy_parameter));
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
    float _2500;
    int _2548;
    int _2555;
    int _2577;
    float _2598;
    float _2721;
    float _2742;
    float2 _2762;
    float2 _2769;
    float2 _2780;
    float2 _2796;
    float2 _2807;
    float2 _2814;
    bool _2971;
    float _3132;
    for (int cy = 0; cy <= 1; cy++)
    {
        for (int cx = 0; cx <= 1; cx++)
        {
            int2 cell = baseCell + int2(cx, cy);
            bool _2449 = cell.x < 0;
            bool _2456;
            if (!_2449)
            {
                _2456 = cell.y < 0;
            }
            else
            {
                _2456 = _2449;
            }
            bool _2465;
            if (!_2456)
            {
                _2465 = cell.x >= mSize.x;
            }
            else
            {
                _2465 = _2456;
            }
            bool _2473;
            if (!_2465)
            {
                _2473 = cell.y >= bandH;
            }
            else
            {
                _2473 = _2465;
            }
            if (_2473)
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
                _2500 = terrainBaseAt(param_11, param_12);
            }
            else
            {
                _2500 = ambient_contact.w + (float(baseCode - 1) / 8.0f);
            }
            float base0 = _2500;
            int rBase = clamp(int(floor((shifted.z - base0) / 2.9500000476837158203125f)), 0, stories - 1);
            int wBits = 0;
            for (int rOff = 0; rOff <= 2; rOff++)
            {
                if (rOff == 0)
                {
                    _2548 = rBase;
                }
                else
                {
                    if (rOff == 1)
                    {
                        _2555 = rBase - 1;
                    }
                    else
                    {
                        _2555 = rBase + 1;
                    }
                    _2548 = _2555;
                }
                int r = _2548;
                if ((r < 0) || (r >= stories))
                {
                    continue;
                }
                if (r == 0)
                {
                    _2577 = baseCode;
                }
                else
                {
                    int2 param_13 = cell;
                    int param_14 = 1;
                    int param_15 = r;
                    int2 param_16 = mSize;
                    int param_17 = bandH;
                    int param_18 = stories;
                    _2577 = maskCatFast(param_13, param_14, param_15, param_16, param_17, param_18);
                }
                int rowCode = _2577;
                if (rowCode == 0)
                {
                    _2598 = base0 + (float(r) * 2.9500000476837158203125f);
                }
                else
                {
                    _2598 = (ambient_contact.w + (float(r) * 2.9500000476837158203125f)) + (float(rowCode - 1) / 8.0f);
                }
                float floorZ = _2598;
                bool _2624 = shifted.z < (floorZ - 0.1599999964237213134765625f);
                bool _2635;
                if (!_2624)
                {
                    _2635 = shifted.z > ((floorZ + 2.9500000476837158203125f) + 0.07999999821186065673828125f);
                }
                else
                {
                    _2635 = _2624;
                }
                if (_2635)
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
                bool2 _2716 = (d <= 1).xx;
                float2 wn = float2(_2716.x ? float2(1.0f, 0.0f).x : float2(0.0f, 1.0f).x, _2716.y ? float2(1.0f, 0.0f).y : float2(0.0f, 1.0f).y);
                if (d <= 1)
                {
                    _2721 = clamp(atS.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _2721 = clamp(atS.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pS = _2721;
                if (d <= 1)
                {
                    _2742 = clamp(atR.y - cMin.y, -0.20000000298023223876953125f, 1.0f);
                }
                else
                {
                    _2742 = clamp(atR.x - cMin.x, -0.20000000298023223876953125f, 1.0f);
                }
                float pR = _2742;
                if (d == 0)
                {
                    _2762 = cMin;
                }
                else
                {
                    if (d == 1)
                    {
                        _2769 = float2(cMax.x, cMin.y);
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _2780 = cMin;
                        }
                        else
                        {
                            _2780 = float2(cMin.x, cMax.y);
                        }
                        _2769 = _2780;
                    }
                    _2762 = _2769;
                }
                float2 segA = _2762;
                if (d == 0)
                {
                    _2796 = float2(cMin.x, cMax.y);
                }
                else
                {
                    if (d == 1)
                    {
                        _2807 = cMax;
                    }
                    else
                    {
                        if (d == 2)
                        {
                            _2814 = float2(cMax.x, cMin.y);
                        }
                        else
                        {
                            _2814 = cMax;
                        }
                        _2807 = _2814;
                    }
                    _2796 = _2807;
                }
                float2 segB = _2796;
                float2 clS = lerp(segA, segB, pS.xx);
                float2 clR = lerp(segA, segB, pR.xx);
                float dS = length(atS - clS);
                float dR = length(atR - clR);
                bool useR = (dot(atR - clR, wn) >= (-0.0199999995529651641845703125f)) && (dR < dS);
                float dist = useR ? dR : dS;
                float w = 1.0f - smoothstep(0.07999999821186065673828125f, 0.1599999964237213134765625f, dist);
                if (w > 0.0f)
                {
                    bool2 _2878 = useR.xx;
                    float2 closest = float2(_2878.x ? clR.x : clS.x, _2878.y ? clR.y : clS.y);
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
                            _2971 = (column > 0.0f) || (column < (-1.0f));
                        }
                        else
                        {
                            _2971 = (column < 0.0f) || (column > 1.0f);
                        }
                        bestOverhangs = _2971;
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
                    bool2 _3089 = useR_1.xx;
                    float2 closest_1 = float2(_3089.x ? clR_1.x : clS_1.x, _3089.y ? clR_1.y : clS_1.y);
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
                        _3132 = (camDelta_1 < (-0.20000000298023223876953125f)) ? 0.449999988079071044921875f : 0.14000000059604644775390625f;
                    }
                    else
                    {
                        _3132 = 0.0f;
                    }
                    float endPen_1 = _3132;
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
                    bool2 _3271 = useR_2.xx;
                    float2 closest_2 = float2(_3271.x ? clR_2.x : clS_2.x, _3271.y ? clR_2.y : clS_2.y);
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
    bool _1645 = max(n.x, n.y) > 0.89999997615814208984375f;
    bool _1656;
    if (_1645)
    {
        _1656 = max(abs(delta.x), abs(delta.y)) < 0.100000001490116119384765625f;
    }
    else
    {
        _1656 = _1645;
    }
    if (_1656)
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
    bool _4213 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _4223;
    if (!_4213)
    {
        _4223 = op0.x >= float(oSize.x);
    }
    else
    {
        _4223 = _4213;
    }
    bool _4232;
    if (!_4223)
    {
        _4232 = op0.y >= float(halfH);
    }
    else
    {
        _4232 = _4223;
    }
    if (_4232)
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
    bool _4297 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _4307;
    if (!_4297)
    {
        _4307 = op1.x >= float(oSize.x);
    }
    else
    {
        _4307 = _4297;
    }
    bool _4316;
    if (!_4307)
    {
        _4316 = op1.y >= float(halfH);
    }
    else
    {
        _4316 = _4307;
    }
    if (_4316)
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
    uint _1731_dummy_parameter;
    int2 mSize = int2(spvTextureSize(indoorMap, uint(0), _1731_dummy_parameter));
    int2 param = mSize;
    int bandH = indoorBandH(param);
    int2 param_1 = mSize;
    int param_2 = bandH;
    int stories = indoorStories(param_1, param_2);
    float2 cell = (lot.xy + ambient_frame.w.xx) - 0.5f.xx;
    int2 base = int2(floor(cell));
    float2 f = clamp(((frac(cell) - 0.5f.xx) / 0.20000000298023223876953125f.xx) + 0.5f.xx, 0.0f.xx, 1.0f.xx);
    float sum = 0.0f;
    float _1781;
    float _1794;
    float2 _1928;
    float2 _1934;
    for (int i = 0; i < 4; i++)
    {
        if ((i & 1) == 1)
        {
            _1781 = f.x;
        }
        else
        {
            _1781 = 1.0f - f.x;
        }
        if ((i >> 1) == 1)
        {
            _1794 = f.y;
        }
        else
        {
            _1794 = 1.0f - f.y;
        }
        float weight = _1781 * _1794;
        int2 at = base + int2(i & 1, i >> 1);
        int2 param_3 = at;
        int param_4 = 0;
        int param_5 = mSize.x;
        int param_6 = bandH;
        int4 data = indoorData(param_3, param_4, param_5, param_6);
        bool _1824 = i == 0;
        bool _1831;
        if (_1824)
        {
            int4 param_7 = data;
            _1831 = structureDistance(param_7) >= 2;
        }
        else
        {
            _1831 = _1824;
        }
        if (_1831)
        {
            return 0.0f;
        }
        int baseCode = data.y;
        bool _1839 = baseCode == 0;
        bool _1847;
        if (!_1839)
        {
            _1847 = (data.w & 2) == 0;
        }
        else
        {
            _1847 = _1839;
        }
        if (_1847)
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
            _1928 = float2(1.0f, -1.0f);
        }
        else
        {
            if (part == 2)
            {
                _1934 = float2(-1.0f, 1.0f);
            }
            else
            {
                bool2 _1940 = (part == 3).xx;
                _1934 = float2(_1940.x ? (-1.0f).xx.x : 1.0f.xx.x, _1940.y ? (-1.0f).xx.y : 1.0f.xx.y);
            }
            _1928 = _1934;
        }
        float2 toward = _1928;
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
    float _6729;
    if (s.isFire)
    {
        _6729 = 1.41999995708465576171875f + (0.07999999821186065673828125f * s.flicker01);
    }
    else
    {
        _6729 = 1.35000002384185791015625f;
    }
    float lampReach = ambient_lamp.y * _6729;
    if (s._distance >= lampReach)
    {
        return s;
    }
    float3 direction = toLamp / max(s._distance, 9.9999997473787516355514526367188e-05f).xxx;
    s.normD = clamp(s._distance / max(lampReach, 9.9999997473787516355514526367188e-05f), 0.0f, 1.0f);
    s.win = clamp(1.0f - (s.normD * s.normD), 0.0f, 1.0f);
    s.falloff = (1.12000000476837158203125f * (s.win * s.win)) / (1.0f + ((11.0f * s.normD) * s.normD));
    s.nearBulb = 1.0f - smoothstep(14.0f, 34.0f, s._distance);
    float _6797;
    if (s.isFire)
    {
        _6797 = clamp((dot(lampNormal, direction) * 0.64999997615814208984375f) + 0.3499999940395355224609375f, 0.0f, 1.0f);
    }
    else
    {
        _6797 = clamp((dot(lampNormal, direction) * 0.7200000286102294921875f) + 0.2800000011920928955078125f, 0.0f, 1.0f);
    }
    float facing = _6797;
    s.raw = (s.strength * s.falloff) * lerp(facing, 1.0f, s.nearBulb);
    return s;
}

int4 indoorCell(int2 at, int row)
{
    uint _1287_dummy_parameter;
    int2 size = int2(spvTextureSize(indoorMap, uint(0), _1287_dummy_parameter));
    int2 param = size;
    int bandH = indoorBandH(param);
    bool _1293 = row < 0;
    bool _1304;
    if (!_1293)
    {
        int2 param_1 = size;
        int param_2 = bandH;
        _1304 = row >= indoorStories(param_1, param_2);
    }
    else
    {
        _1304 = _1293;
    }
    if (_1304)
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
    float2 _2031;
    if (part == 1)
    {
        _2031 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _2037;
        if (part == 2)
        {
            _2037 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _2043 = (part == 3).xx;
            _2037 = float2(_2043.x ? (-1.0f).xx.x : 1.0f.xx.x, _2043.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _2031 = _2037;
    }
    float2 toward = _2031;
    return dot(localU - 0.5f.xx, toward) >= 0.0f;
}

float lampFoundationVis(float3 here, float3 lampLot, float topZ)
{
    bool3 _4685 = (here.z < lampLot.z).xxx;
    float3 lo = float3(_4685.x ? here.x : lampLot.x, _4685.y ? here.y : lampLot.y, _4685.z ? here.z : lampLot.z);
    bool3 _4695 = (here.z < lampLot.z).xxx;
    float3 hi = float3(_4695.x ? lampLot.x : here.x, _4695.y ? lampLot.y : here.y, _4695.z ? lampLot.z : here.z);
    if (topZ < (-1000.0f))
    {
        return 1.0f;
    }
    float depth = topZ - lo.z;
    bool _4709 = depth < 0.0599999986588954925537109375f;
    bool _4719;
    if (!_4709)
    {
        _4719 = hi.z < (topZ + 0.0500000007450580596923828125f);
    }
    else
    {
        _4719 = _4709;
    }
    if (_4719)
    {
        return 1.0f;
    }
    float t = depth / (hi.z - lo.z);
    float2 dirXY = hi.xy - lo.xy;
    float lenXY = length(dirXY);
    float2 _4750;
    if (lenXY > 9.9999997473787516355514526367188e-05f)
    {
        _4750 = (dirXY / lenXY.xx) * 0.039999999105930328369140625f;
    }
    else
    {
        _4750 = 0.0f.xx;
    }
    float2 p = ((lo.xy + (dirXY * t)) + _4750) + ambient_frame.w.xx;
    int2 c = int2(floor(p));
    int2 param = c;
    int param_1 = 0;
    int4 slab = indoorCell(param, param_1);
    bool _4778 = (slab.z & 8) == 0;
    bool _4794;
    if (!_4778)
    {
        int param_2 = slab.y;
        int param_3 = 0;
        float param_4 = topZ - 1.0f;
        _4794 = abs(floorHeight(param_2, param_3, param_4) - topZ) > 0.20000000298023223876953125f;
    }
    else
    {
        _4794 = _4778;
    }
    bool _4809;
    if (!_4794)
    {
        int param_5 = slab.z & 7;
        float2 param_6 = p - float2(c);
        _4809 = !inCellPart(param_5, param_6);
    }
    else
    {
        _4809 = _4794;
    }
    if (_4809)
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
    float _4981;
    for (int s = sMin; s <= sMax; s++)
    {
        float nomZ = base0 + (float(s) * 2.9500000476837158203125f);
        bool _4940 = nomZ > (zMin + 0.0500000007450580596923828125f);
        bool _4947;
        if (_4940)
        {
            _4947 = nomZ < (zMax - 0.0500000007450580596923828125f);
        }
        else
        {
            _4947 = _4940;
        }
        bool between = _4947;
        bool _4950 = onFlatFloor > 0.5f;
        bool _4959;
        if (_4950)
        {
            _4959 = lampLot.z < (here.z - 0.20000000298023223876953125f);
        }
        else
        {
            _4959 = _4950;
        }
        bool _4968;
        if (_4959)
        {
            _4968 = abs(here.z - nomZ) < 0.23999999463558197021484375f;
        }
        else
        {
            _4968 = _4959;
        }
        bool underReceiverFloor = _4968;
        if ((!between) && (!underReceiverFloor))
        {
            continue;
        }
        if (abs(dz) > 9.9999997473787516355514526367188e-05f)
        {
            _4981 = clamp((nomZ - lampLot.z) / dz, 0.0f, 1.0f);
        }
        else
        {
            _4981 = 1.0f;
        }
        float t = _4981;
        float2 p = lerp(lampLot.xy, here.xy, t.xx) + ambient_frame.w.xx;
        int2 c = int2(floor(p));
        int2 param_9 = c;
        int param_10 = s;
        int4 slab = indoorCell(param_9, param_10);
        int param_11 = slab.y;
        int param_12 = s;
        float param_13 = nomZ;
        float slabZ = floorHeight(param_11, param_12, param_13);
        bool _5028 = slabZ > (zMin + 0.0500000007450580596923828125f);
        bool _5035;
        if (_5028)
        {
            _5035 = slabZ < (zMax - 0.0500000007450580596923828125f);
        }
        else
        {
            _5035 = _5028;
        }
        bool slabBetween = _5035;
        bool _5038 = onFlatFloor > 0.5f;
        bool _5046;
        if (_5038)
        {
            _5046 = lampLot.z < (slabZ - 0.20000000298023223876953125f);
        }
        else
        {
            _5046 = _5038;
        }
        bool _5055;
        if (_5046)
        {
            _5055 = abs(here.z - slabZ) < 0.23999999463558197021484375f;
        }
        else
        {
            _5055 = _5046;
        }
        bool slabUnderFloor = _5055;
        bool _5058 = slabBetween || slabUnderFloor;
        bool _5064;
        if (_5058)
        {
            _5064 = slab.y != 0;
        }
        else
        {
            _5064 = _5058;
        }
        bool _5077;
        if (_5064)
        {
            int param_14 = slab.z & 7;
            float2 param_15 = p - float2(c);
            _5077 = inCellPart(param_14, param_15);
        }
        else
        {
            _5077 = _5064;
        }
        if (_5077)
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
    float2 _1384;
    if (part == 1)
    {
        _1384 = float2(1.0f, -1.0f);
    }
    else
    {
        float2 _1392;
        if (part == 2)
        {
            _1392 = float2(-1.0f, 1.0f);
        }
        else
        {
            bool2 _1402 = (part == 3).xx;
            _1392 = float2(_1402.x ? (-1.0f).xx.x : 1.0f.xx.x, _1402.y ? (-1.0f).xx.y : 1.0f.xx.y);
        }
        _1384 = _1392;
    }
    float2 toward = _1384;
    return (dot(localU - 0.5f.xx, toward) >= 0.0f) ? room : 0;
}

int rayRoom(int2 cell, int4 ground, int row, float2 localU)
{
    bool _1418 = ground.y == 0;
    bool _1426;
    if (!_1418)
    {
        _1426 = (ground.w & 2) == 0;
    }
    else
    {
        _1426 = _1418;
    }
    if (_1426)
    {
        return 0;
    }
    int4 _1432;
    if (row == 0)
    {
        _1432 = ground;
    }
    else
    {
        int2 param = cell;
        int param_1 = row;
        _1432 = indoorCell(param, param_1);
    }
    int4 param_2 = _1432;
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
    uint _5121_dummy_parameter;
    int2 maskTexSize = int2(spvTextureSize(indoorMap, uint(0), _5121_dummy_parameter));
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
    float _5275;
    int _5331;
    float _5352;
    float _5375;
    float _5451;
    int2 _5523;
    float2 _5601;
    for (int i = 0; i < 28; i++)
    {
        bool _5215 = cell.x < 0;
        bool _5221;
        if (_5215)
        {
            _5221 = stepDir.x <= 0;
        }
        else
        {
            _5221 = _5215;
        }
        bool _5236;
        if (!_5221)
        {
            bool _5229 = cell.x >= maskTexSize.x;
            bool _5235;
            if (_5229)
            {
                _5235 = stepDir.x >= 0;
            }
            else
            {
                _5235 = _5229;
            }
            _5236 = _5235;
        }
        else
        {
            _5236 = _5221;
        }
        bool _5249;
        if (!_5236)
        {
            bool _5242 = cell.y < 0;
            bool _5248;
            if (_5242)
            {
                _5248 = stepDir.y <= 0;
            }
            else
            {
                _5248 = _5242;
            }
            _5249 = _5248;
        }
        else
        {
            _5249 = _5236;
        }
        bool _5263;
        if (!_5249)
        {
            bool _5256 = cell.y >= maskBandH;
            bool _5262;
            if (_5256)
            {
                _5262 = stepDir.y >= 0;
            }
            else
            {
                _5262 = _5256;
            }
            _5263 = _5262;
        }
        else
        {
            _5263 = _5249;
        }
        if (_5263)
        {
            break;
        }
        bool alongX = next.x < next.y;
        if (alongX)
        {
            _5275 = next.x;
        }
        else
        {
            _5275 = next.y;
        }
        float t = _5275;
        float segEnd = min(t, maxT);
        int cellCode0 = cellData.y;
        if ((segEnd > tPrev) && (cellCode0 != 0))
        {
            float zMid = here.z + ((0.5f * (tPrev + segEnd)) * rise);
            float cellBase0 = ambient_contact.w + (float(cellCode0 - 1) / 8.0f);
            int rowCell = clamp(int(floor(((zMid - cellBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
            if (rowCell == 0)
            {
                _5331 = cellData.z;
            }
            else
            {
                int2 param_9 = cell;
                int param_10 = 2;
                int param_11 = rowCell;
                _5331 = maskCatAt(param_9, param_10, param_11);
            }
            int part = _5331 & 7;
            if (part != 0)
            {
                if (part <= 2)
                {
                    _5352 = direction.x - direction.y;
                }
                else
                {
                    _5352 = direction.x + direction.y;
                }
                float denom = _5352;
                if (abs(denom) > 9.9999997473787516355514526367188e-05f)
                {
                    if (part <= 2)
                    {
                        _5375 = ((start.y - float(cell.y)) - (start.x - float(cell.x))) / denom;
                    }
                    else
                    {
                        _5375 = ((1.0f - (start.x - float(cell.x))) - (start.y - float(cell.y))) / denom;
                    }
                    float tDiag = _5375;
                    bool _5415 = tDiag > max(tPrev, 0.02999999932944774627685546875f);
                    bool _5422;
                    if (_5415)
                    {
                        _5422 = tDiag <= (segEnd + 9.9999997473787516355514526367188e-05f);
                    }
                    else
                    {
                        _5422 = _5415;
                    }
                    if (_5422)
                    {
                        float2 uDiag = (start + (direction * tDiag)) - float2(cell);
                        bool _5438 = all(bool2(uDiag.x >= (-0.00999999977648258209228515625f).xx.x, uDiag.y >= (-0.00999999977648258209228515625f).xx.y));
                        bool _5445;
                        if (_5438)
                        {
                            _5445 = all(bool2(uDiag.x <= 1.0099999904632568359375f.xx.x, uDiag.y <= 1.0099999904632568359375f.xx.y));
                        }
                        else
                        {
                            _5445 = _5438;
                        }
                        if (_5445)
                        {
                            if (rowCell == 0)
                            {
                                _5451 = cellBase0;
                            }
                            else
                            {
                                int2 param_12 = cell;
                                int param_13 = rowCell;
                                float param_14 = cellBase0 + (float(rowCell) * 2.9500000476837158203125f);
                                _5451 = floorAt(param_12, param_13, param_14);
                            }
                            float floorH = _5451;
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
            _5523 = int2(stepDir.x, 0);
        }
        else
        {
            _5523 = int2(0, stepDir.y);
        }
        int2 to = cell + _5523;
        int2 param_15 = to;
        int param_16 = 0;
        int param_17 = maskTexSize.x;
        int param_18 = maskBandH;
        int4 toData = indoorData(param_15, param_16, param_17, param_18);
        int toCode0 = toData.y;
        bool _5549 = t > 0.02999999932944774627685546875f;
        bool _5559;
        if (_5549)
        {
            _5559 = ((cellData.w | toData.w) & 2) != 0;
        }
        else
        {
            _5559 = _5549;
        }
        bool _5566;
        if (_5559)
        {
            _5566 = (cellCode0 | toCode0) != 0;
        }
        else
        {
            _5566 = _5559;
        }
        if (_5566)
        {
            float zCross = here.z + (t * rise);
            int param_19 = cellCode0;
            int param_20 = toCode0;
            float base0 = wallBase(param_19, param_20);
            int row = clamp(int(floor(((zCross - base0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f)), 0, stories - 1);
            float2 crossing = start + (direction * t);
            if (alongX)
            {
                _5601 = float2(float(stepDir.x), 0.0f);
            }
            else
            {
                _5601 = float2(0.0f, float(stepDir.y));
            }
            float2 edgeStep = _5601;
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
            bool _5648 = roomA != roomB;
            bool _5656;
            if (_5648)
            {
                _5656 = (roomA > 0) || (roomB > 0);
            }
            else
            {
                _5656 = _5648;
            }
            if (_5656)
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
    bool _3456 = xy.x < (-0.449999988079071044921875f);
    bool _3463;
    if (!_3456)
    {
        _3463 = xy.y < (-0.449999988079071044921875f);
    }
    else
    {
        _3463 = _3456;
    }
    bool _3473;
    if (!_3463)
    {
        _3473 = xy.x > (lotSz.x + 0.449999988079071044921875f);
    }
    else
    {
        _3473 = _3463;
    }
    bool _3483;
    if (!_3473)
    {
        _3483 = xy.y > (lotSz.y + 0.449999988079071044921875f);
    }
    else
    {
        _3483 = _3473;
    }
    if (_3483)
    {
        return false;
    }
    float2 param = xy;
    int param_1 = size;
    int2 cell = voxelCell(param, param_1);
    int2 delta = abs(cell - cachedCell);
    bool _3500 = cachedBounds.x == 0;
    bool _3511;
    if (_3500)
    {
        _3511 = max(delta.x, delta.y) < cachedBounds.y;
    }
    else
    {
        _3511 = _3500;
    }
    if (_3511)
    {
        return false;
    }
    int2 param_2 = cell;
    int2 param_3 = cachedCell;
    int4 param_4 = cachedBounds;
    int4 _3522 = voxelColumn(param_2, param_3, param_4);
    cachedCell = param_3;
    cachedBounds = param_4;
    int4 bounds = _3522;
    bool _3527 = bounds.x == 0;
    bool _3541;
    if (!_3527)
    {
        _3541 = qMinZ > ((float(bounds.x - 1) * 0.125f) - 3.61999988555908203125f);
    }
    else
    {
        _3541 = _3527;
    }
    if (_3541)
    {
        return false;
    }
    bool _3547 = bounds.y > 0;
    bool _3559;
    if (_3547)
    {
        _3559 = qMaxZ < ((float(bounds.y - 1) * 0.125f) - 4.38000011444091796875f);
    }
    else
    {
        _3559 = _3547;
    }
    if (_3559)
    {
        return false;
    }
    bool _3565 = bounds.z == 0;
    bool _3577;
    if (!_3565)
    {
        _3577 = qMinZ > ((float(bounds.z - 1) * 0.125f) - 3.61999988555908203125f);
    }
    else
    {
        _3577 = _3565;
    }
    if (_3577)
    {
        bool _3582 = bounds.w == 0;
        bool _3594;
        if (!_3582)
        {
            _3594 = qMaxZ < ((float(bounds.w - 1) * 0.125f) - 4.38000011444091796875f);
        }
        else
        {
            _3594 = _3582;
        }
        if (_3594)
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
    bool _3664 = maxR < 0.5f;
    bool _3675;
    if (!_3664)
    {
        _3675 = (maxR - 14.8999996185302734375f) < (kMin - pad);
    }
    else
    {
        _3675 = _3664;
    }
    if (_3675)
    {
        return 0.0f;
    }
    float4 gG = 0.0f.xxxx;
    bool _3685 = (kMin - pad) < (-15.0f);
    bool _3705;
    if (!_3685)
    {
        float4 param = floor(gR + 0.5f.xxxx) - 16.0f.xxxx;
        float param_1 = kMin - pad;
        float param_2 = kMin + kTop;
        _3705 = hullNeedsFraction(param, param_1, param_2);
    }
    else
    {
        _3705 = _3685;
    }
    if (_3705)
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
    bool _3913 = any(bool2(op0.x < 0.0f.xx.x, op0.y < 0.0f.xx.y));
    bool _3923;
    if (!_3913)
    {
        _3923 = op0.x >= float(oSize.x);
    }
    else
    {
        _3923 = _3913;
    }
    bool _3932;
    if (!_3923)
    {
        _3932 = op0.y >= float(halfH);
    }
    else
    {
        _3932 = _3923;
    }
    if (_3932)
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
    bool _4020 = any(bool2(op1.x < 0.0f.xx.x, op1.y < 0.0f.xx.y));
    bool _4030;
    if (!_4020)
    {
        _4030 = op1.x >= float(oSize.x);
    }
    else
    {
        _4030 = _4020;
    }
    bool _4039;
    if (!_4030)
    {
        _4039 = op1.y >= float(halfH);
    }
    else
    {
        _4039 = _4030;
    }
    if (_4039)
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
    float2 _4438 = (-marginPx).xx;
    bool _4440 = any(bool2(op0Mid.x < _4438.x, op0Mid.y < _4438.y));
    bool _4452;
    if (!_4440)
    {
        _4452 = op0Mid.x >= (float(oSize.x) + marginPx);
    }
    else
    {
        _4452 = _4440;
    }
    bool _4463;
    if (!_4452)
    {
        _4463 = op0Mid.y >= (float(halfH) + marginPx);
    }
    else
    {
        _4463 = _4452;
    }
    if (_4463)
    {
        return;
    }
    float3 qBMid = float3(lotSz.y - qMid.y, qMid.x, qMid.z);
    float2 op1Mid = float2(((qBMid.x - qBMid.y) + lotSz.x) * 16.0f, (((qBMid.x + qBMid.y) * 8.0f) - (qBMid.z * 20.0f)) + topMarginHalf);
    float2 _4504 = (-marginPx).xx;
    bool _4506 = any(bool2(op1Mid.x < _4504.x, op1Mid.y < _4504.y));
    bool _4518;
    if (!_4506)
    {
        _4518 = op1Mid.x >= (float(oSize.x) + marginPx);
    }
    else
    {
        _4518 = _4506;
    }
    bool _4529;
    if (!_4518)
    {
        _4529 = op1Mid.y >= (float(halfH) + marginPx);
    }
    else
    {
        _4529 = _4518;
    }
    if (_4529)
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
    float3 _4619[4] = { -offA, -offB, offB, offA };
    float3 offsets[4] = _4619;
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
        float4 _4668 = min(laneLit, (1.0f - occ).xxxx);
        int4 _4671 = i.xxxx;
        bool4 _4672 = bool4(int4(0, 1, 2, 3).x == _4671.x, int4(0, 1, 2, 3).y == _4671.y, int4(0, 1, 2, 3).z == _4671.z, int4(0, 1, 2, 3).w == _4671.w);
        laneLit = float4(_4672.x ? _4668.x : laneLit.x, _4672.y ? _4668.y : laneLit.y, _4672.z ? _4668.z : laneLit.z, _4672.w ? _4668.w : laneLit.w);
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
    uint _5833_dummy_parameter;
    float2 gridSize = float2(int2(spvTextureSize(heightMap, uint(0), _5833_dummy_parameter)));
    int2 hMax = int2(gridSize) - int2(1, 1);
    uint _5843_dummy_parameter;
    int2 vSize = int2(spvTextureSize(voxelMap, uint(0), _5843_dummy_parameter));
    bool hasVoxels = vSize.x > 1;
    float2 invVSize = 1.0f.xx / float2(max(vSize, int2(1, 1)));
    uint _5859_dummy_parameter;
    float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _5859_dummy_parameter)));
    int _5863;
    if (hasVoxels)
    {
        int2 param = vSize;
        _5863 = voxelAoRows(param);
    }
    else
    {
        _5863 = 1;
    }
    int vAoRows = _5863;
    int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
    uint _5882_dummy_parameter;
    int columnSize = int2(spvTextureSize(contactMap, uint(0), _5882_dummy_parameter)).x;
    bool hasColBounds = hasVoxels && (columnSize > 1);
    int2 cachedColumn = int2(-1, -1);
    int4 cachedBounds = int4(0, 0, 0, 0);
    float vTopMarginHalf = float(64 + (256 * vAoRows));
    int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
    float2 lotSz = max(ambient_drift.zw, 1.0f.xx);
    float2 rayProj = float2(32.0f * (outDir.x - outDir.y), (16.0f * (outDir.x + outDir.y)) - (40.0f * outDir.z));
    float projLen = length(rayProj);
    float2 _5933;
    if (projLen > 0.001000000047497451305389404296875f)
    {
        _5933 = rayProj / projLen.xx;
    }
    else
    {
        _5933 = float2(1.0f, 0.0f);
    }
    float2 rayDirPx = _5933;
    float2 rayPerp = float2(-rayDirPx.y, rayDirPx.x);
    float wScale = max(ambient_shadowView.z, 0.5f);
    float drBase = clamp(1.5f / max(projLen, 20.0f), 0.05200000107288360595703125f, 0.0719999969005584716796875f);
    float spanR = rEnd - rStart;
    float farAccel = max(0.0f, (spanR - (32.0f * drBase)) / 496.0f);
    float signedKeyRate = (outDir.x + outDir.y) + (0.800000011920928955078125f * outDir.z);
    float keyRate = abs(signedKeyRate);
    float keyPerPx = signedKeyRate / max(projLen * wScale, 1.0f);
    float horizLen = length(outDir.xy);
    float2 _6001;
    if (horizLen > 9.9999997473787516355514526367188e-05f)
    {
        _6001 = outDir.xy / horizLen.xx;
    }
    else
    {
        _6001 = float2(1.0f, 0.0f);
    }
    float2 lampAzimuth = _6001;
    float2 _6014;
    if (horizLen > 9.9999997473787516355514526367188e-05f)
    {
        _6014 = (float2(-outDir.y, outDir.x) / horizLen.xx) * 1.4500000476837158203125f;
    }
    else
    {
        _6014 = float2(1.4500000476837158203125f, 0.0f);
    }
    float2 perpTexel = _6014;
    float lightRadiusScenePx = isFire ? 11.0f : 7.0f;
    float2 diskJitter = 0.0f.xx;
    bool3 _6043 = (abs(outDir.z) < 0.920000016689300537109375f).xxx;
    float3 refAxis = float3(_6043.x ? float3(0.0f, 0.0f, 1.0f).x : float3(1.0f, 0.0f, 0.0f).x, _6043.y ? float3(0.0f, 0.0f, 1.0f).y : float3(1.0f, 0.0f, 0.0f).y, _6043.z ? float3(0.0f, 0.0f, 1.0f).z : float3(1.0f, 0.0f, 0.0f).z);
    float3 coneU = normalize(cross(outDir, refAxis));
    float3 coneV = cross(outDir, coneU);
    float4 laneLit = 1.0f.xxxx;
    float2 simLaneLit = 1.0f.xx;
    float lampChebRate = max(max(abs(outDir.x), abs(outDir.y)), 9.9999997473787516355514526367188e-05f);
    float r = rStart;
    float solidRun = 0.0f;
    float lit = 1.0f;
    float _6179;
    float _6283;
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
            bool _6123 = lampSampleMode(param_1, param_2, param_3) == 1;
            bool _6129;
            if (_6123)
            {
                _6129 = qStart.x >= 0.0f;
            }
            else
            {
                _6129 = _6123;
            }
            bool _6135;
            if (_6129)
            {
                _6135 = qStart.y >= 0.0f;
            }
            else
            {
                _6135 = _6129;
            }
            bool _6143;
            if (_6135)
            {
                _6143 = qStart.x < lotSz.x;
            }
            else
            {
                _6143 = _6135;
            }
            bool _6151;
            if (_6143)
            {
                _6151 = qStart.y < lotSz.y;
            }
            else
            {
                _6151 = _6143;
            }
            if (_6151)
            {
                float2 param_4 = qStart.xy;
                int param_5 = columnSize;
                int2 param_6 = voxelCell(param_4, param_5);
                int2 param_7 = cachedColumn;
                int4 param_8 = cachedBounds;
                int4 _6166 = voxelColumn(param_6, param_7, param_8);
                cachedColumn = param_7;
                cachedBounds = param_8;
                int4 column = _6166;
                if (column.x == 0)
                {
                    int dCheb = column.y;
                    if (dCheb >= 2)
                    {
                        _6179 = min(r + max(dr, (float(dCheb - 1) * 0.125f) / lampChebRate), rEnd);
                    }
                    else
                    {
                        _6179 = rNext;
                    }
                    r = _6179;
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
            bool _6233 = all(bool2(texel.x >= 1.0f.xx.x, texel.y >= 1.0f.xx.y));
            bool _6242;
            if (_6233)
            {
                float2 _6239 = gridSize - 1.0f.xx;
                _6242 = all(bool2(texel.x <= _6239.x, texel.y <= _6239.y));
            }
            else
            {
                _6242 = _6233;
            }
            if (_6242)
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
                        _6283 = smoothstep(0.4199999868869781494140625f, 0.7200000286102294921875f, radial);
                    }
                    else
                    {
                        _6283 = (1.0f - smoothstep(0.2599999904632568359375f, 0.4199999868869781494140625f, radial)) * smoothstep(0.5f, 0.680000007152557373046875f, lampLot.z - q.z);
                    }
                    sourceFade *= _6283;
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
                        bool _6355 = !hasColBounds;
                        bool _6383;
                        if (!_6355)
                        {
                            float2 param_12 = q.xy;
                            float param_13 = q.z - halfDz;
                            float param_14 = q.z + halfDz;
                            int param_15 = columnSize;
                            float2 param_16 = lotSz;
                            int2 param_17 = cachedColumn;
                            int4 param_18 = cachedBounds;
                            bool _6380 = voxelColumnOverlap(param_12, param_13, param_14, param_15, param_16, param_17, param_18);
                            cachedColumn = param_17;
                            cachedBounds = param_18;
                            _6383 = _6380;
                        }
                        else
                        {
                            _6383 = _6355;
                        }
                        if (_6383)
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
                        bool _6442 = !hasColBounds;
                        bool _6497;
                        if (!_6442)
                        {
                            float2 param_34 = qA.xy;
                            float param_35 = q.z - halfDz;
                            float param_36 = q.z + halfDz;
                            int param_37 = columnSize;
                            float2 param_38 = lotSz;
                            int2 param_39 = cachedColumn;
                            int4 param_40 = cachedBounds;
                            bool _6467 = voxelColumnOverlap(param_34, param_35, param_36, param_37, param_38, param_39, param_40);
                            cachedColumn = param_39;
                            cachedBounds = param_40;
                            bool _6496;
                            if (_6467)
                            {
                                float2 param_41 = qB.xy;
                                float param_42 = q.z - halfDz;
                                float param_43 = q.z + halfDz;
                                int param_44 = columnSize;
                                float2 param_45 = lotSz;
                                int2 param_46 = cachedColumn;
                                int4 param_47 = cachedBounds;
                                bool _6493 = voxelColumnOverlap(param_41, param_42, param_43, param_44, param_45, param_46, param_47);
                                cachedColumn = param_46;
                                cachedBounds = param_47;
                                _6496 = _6493;
                            }
                            else
                            {
                                _6496 = _6467;
                            }
                            _6497 = _6496;
                        }
                        else
                        {
                            _6497 = _6442;
                        }
                        if (_6497)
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

void frag_main()
{
    int2 param = int2(gl_FragCoord.xy);
    if (surfaceKept(param))
    {
        discard;
    }
    noSurface();
    float fourth = slotMap.Load(int3(int2(gl_FragCoord.xy), 0)).w;
    if (fourth < 0.0f)
    {
        return;
    }
    float _7162;
    if (ambient_extent.w > 0.5f)
    {
        _7162 = ambient_extent.w;
    }
    else
    {
        _7162 = 1.0f;
    }
    float ambScale = _7162;
    float2 param_1 = floor(gl_FragCoord.xy);
    float param_2 = ambScale;
    float2 rawPx = termPixel(param_1, param_2);
    bool _7183 = rawPx.x >= (ambient_extent.x + ambScale);
    bool _7194;
    if (!_7183)
    {
        _7194 = rawPx.y >= (ambient_extent.y + ambScale);
    }
    else
    {
        _7194 = _7183;
    }
    if (_7194)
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
    bool _7235 = ambient_drift.y <= 0.0f;
    bool _7243;
    if (_7235)
    {
        uint _7240_dummy_parameter;
        _7243 = int2(spvTextureSize(seasonalSurface, uint(0), _7240_dummy_parameter)).x > 1;
    }
    else
    {
        _7243 = _7235;
    }
    float4 _7244;
    if (_7243)
    {
        _7244 = seasonalSurface.Load(int3(fullPx, 0));
    }
    else
    {
        _7244 = 0.0f.xxxx;
    }
    float4 lift = _7244;
    bool onSnow = lift.z > 0.5f;
    float4 built = builtSurfaceMap.Load(int3(fullPx, 0));
    int kind = int((built.w * 4.0f) + 0.5f);
    int2 param_4 = fullPx;
    int2 param_5 = limitPx;
    int param_6 = kind;
    bool param_7 = onSnow;
    float4 param_8 = centre;
    float _7280 = receiverDepth(param_4, param_5, param_6, param_7, param_8);
    centre = param_8;
    float closedCentreDepth = _7280;
    int builtKind = ((centre.w < 0.25f) && (!onSnow)) ? kind : 0;
    float3 p = centre.xyz;
    float3 pSmooth = p;
    bool hasVertGrad = true;
    bool _7300 = centre.w < 0.25f;
    bool _7308;
    if (_7300)
    {
        uint _7305_dummy_parameter;
        _7308 = int2(spvTextureSize(simMaskMap, uint(0), _7305_dummy_parameter)).x > 1;
    }
    else
    {
        _7308 = _7300;
    }
    float4 _7309;
    if (_7308)
    {
        _7309 = simMaskMap.Load(int3(fullPx, 0));
    }
    else
    {
        _7309 = 0.0f.xxxx;
    }
    float4 sim = _7309;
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
            float _7374;
            if (isSprite)
            {
                _7374 = clamp(2.599999904632568359375f * scale, max(2.599999904632568359375f, ambScale * 1.35000002384185791015625f), max(5.5f, 2.599999904632568359375f * scale));
            }
            else
            {
                _7374 = clamp(1.75f * scale, max(1.75f, ambScale), max(4.0f, 1.75f * scale));
            }
            float _step = _7374;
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
            bool _7448 = leftP.w < 0.75f;
            bool _7456;
            if (_7448)
            {
                _7456 = (leftP.w < 0.25f) == isSprite;
            }
            else
            {
                _7456 = _7448;
            }
            bool _7467;
            if (_7456)
            {
                _7467 = abs(p.z - left.z) < maxCont;
            }
            else
            {
                _7467 = _7456;
            }
            bool lOk = _7467;
            bool _7471 = rightP.w < 0.75f;
            bool _7479;
            if (_7471)
            {
                _7479 = (rightP.w < 0.25f) == isSprite;
            }
            else
            {
                _7479 = _7471;
            }
            bool _7490;
            if (_7479)
            {
                _7490 = abs(right.z - p.z) < maxCont;
            }
            else
            {
                _7490 = _7479;
            }
            bool rOk = _7490;
            bool _7494 = upP.w < 0.75f;
            bool _7502;
            if (_7494)
            {
                _7502 = (upP.w < 0.25f) == isSprite;
            }
            else
            {
                _7502 = _7494;
            }
            bool _7513;
            if (_7502)
            {
                _7513 = abs(p.z - up.z) < maxCont;
            }
            else
            {
                _7513 = _7502;
            }
            bool uOk = _7513;
            bool _7517 = downP.w < 0.75f;
            bool _7525;
            if (_7517)
            {
                _7525 = (downP.w < 0.25f) == isSprite;
            }
            else
            {
                _7525 = _7517;
            }
            bool _7536;
            if (_7525)
            {
                _7536 = abs(down.z - p.z) < maxCont;
            }
            else
            {
                _7536 = _7525;
            }
            bool dOk = _7536;
            float creaseTol = max(2.2000000476837158203125f, (0.550000011920928955078125f * _step) / max(scale, 0.25f));
            float dLx = p.z - left.z;
            float dRx = right.z - p.z;
            float dUy = p.z - up.z;
            float dDy = down.z - p.z;
            bool _7572 = lOk && rOk;
            bool _7581;
            if (_7572)
            {
                _7581 = abs(dRx - dLx) < creaseTol;
            }
            else
            {
                _7581 = _7572;
            }
            bool _7589;
            if (_7581)
            {
                _7589 = (dRx * dLx) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _7589 = _7581;
            }
            bool xSmooth = _7589;
            bool _7593 = uOk && dOk;
            bool _7602;
            if (_7593)
            {
                _7602 = abs(dDy - dUy) < creaseTol;
            }
            else
            {
                _7602 = _7593;
            }
            bool _7609;
            if (_7602)
            {
                _7609 = (dDy * dUy) >= (-0.0500000007450580596923828125f);
            }
            else
            {
                _7609 = _7602;
            }
            bool ySmooth = _7609;
            float dxSpan = _step;
            float dySpan = _step;
            float3 _7616;
            if (xSmooth)
            {
                _7616 = (right - left) * 0.5f;
            }
            else
            {
                float3 _7625;
                if (lOk)
                {
                    _7625 = p - left;
                }
                else
                {
                    float3 _7633;
                    if (rOk)
                    {
                        _7633 = right - p;
                    }
                    else
                    {
                        _7633 = float3(_step / max(scale, 0.25f), 0.0f, 0.0f);
                    }
                    _7625 = _7633;
                }
                _7616 = _7625;
            }
            float3 dx = _7616;
            float3 _7650;
            if (ySmooth)
            {
                _7650 = (down - up) * 0.5f;
            }
            else
            {
                float3 _7659;
                if (uOk)
                {
                    _7659 = p - up;
                }
                else
                {
                    float3 _7667;
                    if (dOk)
                    {
                        _7667 = down - p;
                    }
                    else
                    {
                        _7667 = float3(0.0f, _step / max(scale, 0.25f), 0.0f);
                    }
                    _7659 = _7667;
                }
                _7650 = _7659;
            }
            float3 dy = _7650;
            float fineStep = max(1.0f, ambScale);
            bool _7689 = (!lOk) && (!rOk);
            bool _7696;
            if (_7689)
            {
                _7696 = _step > (fineStep + 0.5f);
            }
            else
            {
                _7696 = _7689;
            }
            if (_7696)
            {
                float fineMaxCont = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_14 = pixel - float2(fineStep, 0.0f);
                float4 lfP = positionAt(param_14);
                float2 param_15 = pixel + float2(fineStep, 0.0f);
                float4 rfP = positionAt(param_15);
                bool _7724 = lfP.w < 0.75f;
                bool _7732;
                if (_7724)
                {
                    _7732 = (lfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _7732 = _7724;
                }
                bool _7743;
                if (_7732)
                {
                    _7743 = abs(p.z - lfP.z) < fineMaxCont;
                }
                else
                {
                    _7743 = _7732;
                }
                bool lfOk = _7743;
                bool _7747 = rfP.w < 0.75f;
                bool _7755;
                if (_7747)
                {
                    _7755 = (rfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _7755 = _7747;
                }
                bool _7766;
                if (_7755)
                {
                    _7766 = abs(rfP.z - p.z) < fineMaxCont;
                }
                else
                {
                    _7766 = _7755;
                }
                bool rfOk = _7766;
                if (lfOk || rfOk)
                {
                    dxSpan = fineStep;
                    float3 _7776;
                    if (lfOk && rfOk)
                    {
                        _7776 = (rfP.xyz - lfP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _7787;
                        if (lfOk)
                        {
                            _7787 = p - lfP.xyz;
                        }
                        else
                        {
                            _7787 = rfP.xyz - p;
                        }
                        _7776 = _7787;
                    }
                    dx = _7776;
                }
            }
            hasVertGrad = uOk || dOk;
            bool _7808 = (!uOk) && (!dOk);
            bool _7815;
            if (_7808)
            {
                _7815 = _step > (fineStep + 0.5f);
            }
            else
            {
                _7815 = _7808;
            }
            if (_7815)
            {
                float fineMaxCont_1 = max(1.7999999523162841796875f, (1.35000002384185791015625f * fineStep) / max(scale, 0.25f));
                float2 param_16 = pixel - float2(0.0f, fineStep);
                float4 ufP = positionAt(param_16);
                float2 param_17 = pixel + float2(0.0f, fineStep);
                float4 dfP = positionAt(param_17);
                bool _7842 = ufP.w < 0.75f;
                bool _7850;
                if (_7842)
                {
                    _7850 = (ufP.w < 0.25f) == isSprite;
                }
                else
                {
                    _7850 = _7842;
                }
                bool _7861;
                if (_7850)
                {
                    _7861 = abs(p.z - ufP.z) < fineMaxCont_1;
                }
                else
                {
                    _7861 = _7850;
                }
                bool ufOk = _7861;
                bool _7865 = dfP.w < 0.75f;
                bool _7873;
                if (_7865)
                {
                    _7873 = (dfP.w < 0.25f) == isSprite;
                }
                else
                {
                    _7873 = _7865;
                }
                bool _7884;
                if (_7873)
                {
                    _7884 = abs(dfP.z - p.z) < fineMaxCont_1;
                }
                else
                {
                    _7884 = _7873;
                }
                bool dfOk = _7884;
                hasVertGrad = ufOk || dfOk;
                if (hasVertGrad)
                {
                    dySpan = fineStep;
                    float3 _7895;
                    if (ufOk && dfOk)
                    {
                        _7895 = (dfP.xyz - ufP.xyz) * 0.5f;
                    }
                    else
                    {
                        float3 _7906;
                        if (ufOk)
                        {
                            _7906 = p - ufP.xyz;
                        }
                        else
                        {
                            _7906 = dfP.xyz - p;
                        }
                        _7895 = _7906;
                    }
                    dy = _7895;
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
                bool _7982;
                if (lOk)
                {
                    _7982 = l2P.w < 0.25f;
                }
                else
                {
                    _7982 = lOk;
                }
                bool _7993;
                if (_7982)
                {
                    _7993 = abs(left.z - l2.z) < maxCont;
                }
                else
                {
                    _7993 = _7982;
                }
                bool _8004;
                if (_7993)
                {
                    _8004 = abs(p.z - l2.z) < maxCont2;
                }
                else
                {
                    _8004 = _7993;
                }
                bool _8021;
                if (_8004)
                {
                    _8021 = abs((p.z - left.z) - (left.z - l2.z)) < creaseTol;
                }
                else
                {
                    _8021 = _8004;
                }
                bool l2Ok = _8021;
                bool _8029;
                if (rOk)
                {
                    _8029 = r2P.w < 0.25f;
                }
                else
                {
                    _8029 = rOk;
                }
                bool _8040;
                if (_8029)
                {
                    _8040 = abs(r2.z - right.z) < maxCont;
                }
                else
                {
                    _8040 = _8029;
                }
                bool _8051;
                if (_8040)
                {
                    _8051 = abs(r2.z - p.z) < maxCont2;
                }
                else
                {
                    _8051 = _8040;
                }
                bool _8068;
                if (_8051)
                {
                    _8068 = abs((r2.z - right.z) - (right.z - p.z)) < creaseTol;
                }
                else
                {
                    _8068 = _8051;
                }
                bool r2Ok = _8068;
                bool _8076;
                if (uOk)
                {
                    _8076 = u2P.w < 0.25f;
                }
                else
                {
                    _8076 = uOk;
                }
                bool _8087;
                if (_8076)
                {
                    _8087 = abs(up.z - u2.z) < maxCont;
                }
                else
                {
                    _8087 = _8076;
                }
                bool _8098;
                if (_8087)
                {
                    _8098 = abs(p.z - u2.z) < maxCont2;
                }
                else
                {
                    _8098 = _8087;
                }
                bool _8115;
                if (_8098)
                {
                    _8115 = abs((p.z - up.z) - (up.z - u2.z)) < creaseTol;
                }
                else
                {
                    _8115 = _8098;
                }
                bool u2Ok = _8115;
                bool _8123;
                if (dOk)
                {
                    _8123 = d2P.w < 0.25f;
                }
                else
                {
                    _8123 = dOk;
                }
                bool _8134;
                if (_8123)
                {
                    _8134 = abs(d2.z - down.z) < maxCont;
                }
                else
                {
                    _8134 = _8123;
                }
                bool _8145;
                if (_8134)
                {
                    _8145 = abs(d2.z - p.z) < maxCont2;
                }
                else
                {
                    _8145 = _8134;
                }
                bool _8162;
                if (_8145)
                {
                    _8162 = abs((d2.z - down.z) - (down.z - p.z)) < creaseTol;
                }
                else
                {
                    _8162 = _8145;
                }
                bool d2Ok = _8162;
                if ((xSmooth && l2Ok) && r2Ok)
                {
                    dx = (r2 - l2) * 0.25f;
                }
                else
                {
                    if (((!xSmooth) && lOk) && rOk)
                    {
                        float _8185;
                        if (l2Ok)
                        {
                            _8185 = abs((p.z - left.z) - (left.z - l2.z));
                        }
                        else
                        {
                            _8185 = 10000.0f;
                        }
                        float errL = _8185;
                        float _8205;
                        if (r2Ok)
                        {
                            _8205 = abs((r2.z - right.z) - (right.z - p.z));
                        }
                        else
                        {
                            _8205 = 10000.0f;
                        }
                        float errR = _8205;
                        float3 _8225;
                        if (errR < errL)
                        {
                            float3 _8229;
                            if (r2Ok)
                            {
                                _8229 = (r2 - p) * 0.5f;
                            }
                            else
                            {
                                _8229 = right - p;
                            }
                            _8225 = _8229;
                        }
                        else
                        {
                            float3 _8243;
                            if (l2Ok)
                            {
                                _8243 = (p - l2) * 0.5f;
                            }
                            else
                            {
                                _8243 = p - left;
                            }
                            _8225 = _8243;
                        }
                        dx = _8225;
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
                        float _8278;
                        if (u2Ok)
                        {
                            _8278 = abs((p.z - up.z) - (up.z - u2.z));
                        }
                        else
                        {
                            _8278 = 10000.0f;
                        }
                        float errU = _8278;
                        float _8297;
                        if (d2Ok)
                        {
                            _8297 = abs((d2.z - down.z) - (down.z - p.z));
                        }
                        else
                        {
                            _8297 = 10000.0f;
                        }
                        float errD = _8297;
                        float3 _8317;
                        if (errD < errU)
                        {
                            float3 _8321;
                            if (d2Ok)
                            {
                                _8321 = (d2 - p) * 0.5f;
                            }
                            else
                            {
                                _8321 = down - p;
                            }
                            _8317 = _8321;
                        }
                        else
                        {
                            float3 _8335;
                            if (u2Ok)
                            {
                                _8335 = (p - u2) * 0.5f;
                            }
                            else
                            {
                                _8335 = p - up;
                            }
                            _8317 = _8335;
                        }
                        dy = _8317;
                    }
                }
                float zSum = p.z * 2.0f;
                float zW = 2.0f;
                bool _8360;
                if (lOk)
                {
                    _8360 = xSmooth || (!rOk);
                }
                else
                {
                    _8360 = lOk;
                }
                bool _8370;
                if (_8360)
                {
                    _8370 = abs(left.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _8370 = _8360;
                }
                if (_8370)
                {
                    zSum += left.z;
                    zW += 1.0f;
                }
                bool _8386;
                if (rOk)
                {
                    _8386 = xSmooth || (!lOk);
                }
                else
                {
                    _8386 = rOk;
                }
                bool _8396;
                if (_8386)
                {
                    _8396 = abs(right.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _8396 = _8386;
                }
                if (_8396)
                {
                    zSum += right.z;
                    zW += 1.0f;
                }
                bool _8412;
                if (uOk)
                {
                    _8412 = ySmooth || (!dOk);
                }
                else
                {
                    _8412 = uOk;
                }
                bool _8422;
                if (_8412)
                {
                    _8422 = abs(up.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _8422 = _8412;
                }
                if (_8422)
                {
                    zSum += up.z;
                    zW += 1.0f;
                }
                bool _8438;
                if (dOk)
                {
                    _8438 = ySmooth || (!uOk);
                }
                else
                {
                    _8438 = dOk;
                }
                bool _8448;
                if (_8438)
                {
                    _8448 = abs(down.z - p.z) < 2.2000000476837158203125f;
                }
                else
                {
                    _8448 = _8438;
                }
                if (_8448)
                {
                    zSum += down.z;
                    zW += 1.0f;
                }
                bool _8459 = xSmooth && l2Ok;
                bool _8470;
                if (_8459)
                {
                    _8470 = abs(l2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _8470 = _8459;
                }
                if (_8470)
                {
                    zSum += (l2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _8482 = xSmooth && r2Ok;
                bool _8492;
                if (_8482)
                {
                    _8492 = abs(r2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _8492 = _8482;
                }
                if (_8492)
                {
                    zSum += (r2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _8504 = ySmooth && u2Ok;
                bool _8514;
                if (_8504)
                {
                    _8514 = abs(u2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _8514 = _8504;
                }
                if (_8514)
                {
                    zSum += (u2.z * 0.5f);
                    zW += 0.5f;
                }
                bool _8526 = ySmooth && d2Ok;
                bool _8536;
                if (_8526)
                {
                    _8536 = abs(d2.z - p.z) < 3.0799999237060546875f;
                }
                else
                {
                    _8536 = _8526;
                }
                if (_8536)
                {
                    zSum += (d2.z * 0.5f);
                    zW += 0.5f;
                }
                pSmooth.z = zSum / zW;
            }
            float3 rawCross = cross(dy, dx);
            float rawLen = length(rawCross);
            float3 _8560;
            if (rawLen > 9.9999997473787516355514526367188e-06f)
            {
                _8560 = rawCross / rawLen.xxx;
            }
            else
            {
                _8560 = float3(0.0f, 0.0f, 1.0f);
            }
            float3 n_1 = _8560;
            if (n_1.z < 0.0f)
            {
                n_1 = -n_1;
            }
            nSurf = n_1;
            gradJump = max(abs(dx.z) / max(dxSpan / scale, 0.5f), abs(dy.z) / max(dySpan / scale, 0.5f));
            float3 _8597;
            if (centre.w > 0.25f)
            {
                _8597 = n_1;
            }
            else
            {
                float3 param_22 = n_1;
                _8597 = wrappedNormal(param_22);
            }
            normal = _8597;
        }
    }
    uint _8609_dummy_parameter;
    int2 vSize = int2(spvTextureSize(voxelMap, uint(0), _8609_dummy_parameter));
    bool hasVoxels = vSize.x > 1;
    int _8616;
    if (hasVoxels)
    {
        int2 param_23 = vSize;
        _8616 = voxelAoRows(param_23);
    }
    else
    {
        _8616 = 1;
    }
    int vAoRows = _8616;
    int vHalfH = ((vSize.x / 2) + 128) + (256 * vAoRows);
    float vTopMarginHalf = float(64 + (256 * vAoRows));
    int2 vSliceMax = int2(vSize.x - 1, vHalfH - 1);
    float2 lotSz = max(ambient_drift.zw, 1.0f.xx);
    float occlusion = 1.0f;
    float3 bentNormal = normal;
    bool hasObjectGTAO = false;
    bool worldSpaceAO = true;
    float _8658;
    if (centre.w < 0.25f)
    {
        _8658 = (0.62000000476837158203125f - closedCentreDepth) / 0.0030000000260770320892333984375f;
    }
    else
    {
        _8658 = ((0.62000000476837158203125f - groundMap.Load(int3(fullPx, 0)).x) / 0.0030000000260770320892333984375f) + ambient_view.w;
    }
    float key = _8658;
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
        bool _8710 = ambient_sunLot.w > 0.0f;
        bool _8718;
        if (_8710)
        {
            uint _8715_dummy_parameter;
            _8718 = int2(spvTextureSize(overheadMap, uint(0), _8715_dummy_parameter)).x > 1;
        }
        else
        {
            _8718 = _8710;
        }
        if (_8718)
        {
            float2 param_30 = pixel;
            float gAtHere = groundAt(param_30);
            float _8728;
            if (gAtHere > (-10000.0f))
            {
                float2 param_31 = p.xy;
                float param_32 = gAtHere / 27.7128124237060546875f;
                bool param_33 = true;
                float2 param_34 = ambient_frame.xy;
                _8728 = lotPoint(param_31, param_32, param_33, param_34).z;
            }
            else
            {
                float2 param_35 = here.xy;
                float param_36 = ambient_contact.w;
                _8728 = terrainBaseClamped(param_35, param_36);
            }
            float fallbackBaseZ = _8728;
            float2 param_37 = here.xy;
            float param_38 = fallbackBaseZ;
            float groundBaseZ = terrainBaseAt(param_37, param_38);
            riseHere = max(0.0f, here.z - groundBaseZ) * 40.0f;
        }
        else
        {
            float2 param_39 = pixel;
            bool _8770 = groundAt(param_39) < (-10000.0f);
            bool _8779;
            if (!_8770)
            {
                float2 param_40 = pixel + float2(0.0f, 4.0f);
                _8779 = groundAt(param_40) < (-10000.0f);
            }
            else
            {
                _8779 = _8770;
            }
            float _8780;
            if (_8779)
            {
                _8780 = max(20.0f, (here.z - ambient_contact.w) * 40.0f);
            }
            else
            {
                float2 param_41 = pixel;
                float param_42 = p.z;
                _8780 = riseAt(param_41, param_42);
            }
            riseHere = _8780;
        }
    }
    float _8808;
    if ((centre.w > 0.25f) || (riseHere >= 6.0f))
    {
        _8808 = 1.0f;
    }
    else
    {
        float2 param_43 = pixel;
        float param_44 = here.z;
        float param_45 = scale;
        _8808 = spriteFlatness(param_43, param_44, param_45);
    }
    float onGround = (1.0f - smoothstep(2.0f, 6.0f, riseHere)) * _8808;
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
    float _8873;
    if (candUpperRow < storiesCount)
    {
        int2 param_50 = hereCell;
        int param_51 = candUpperRow;
        float param_52 = -100.0f;
        _8873 = floorAt(param_50, param_51, param_52);
    }
    else
    {
        _8873 = -100.0f;
    }
    float floor2Z = _8873;
    float _8889;
    if (floor2Z > (-50.0f))
    {
        _8889 = (1.0f - smoothstep(0.07999999821186065673828125f, 0.2199999988079071044921875f, abs(here.z - floor2Z))) * smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
    }
    else
    {
        _8889 = 0.0f;
    }
    float onLevel2Floor = _8889;
    float _8909;
    if (floor2Z > (-50.0f))
    {
        _8909 = floor2Z;
    }
    else
    {
        float _8917;
        if (candUpperRow < storiesCount)
        {
            _8917 = hereBase0 + (float(candUpperRow) * 2.9500000476837158203125f);
        }
        else
        {
            _8917 = -100.0f;
        }
        _8909 = _8917;
    }
    float seamZ = _8909;
    float rimKeyShift = smoothstep(0.449999988079071044921875f, 0.75f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f))) * 0.100000001490116119384765625f;
    bool _8935 = builtKind == 1;
    bool _8944;
    if (_8935)
    {
        int2 param_53 = hereCell;
        int param_54 = 1;
        int param_55 = 0;
        _8944 = maskCatAt(param_53, param_54, param_55) != 0;
    }
    else
    {
        _8944 = _8935;
    }
    bool _8953;
    if (_8944)
    {
        _8953 = abs(here.z - hereBase0) < 0.1500000059604644775390625f;
    }
    else
    {
        _8953 = _8944;
    }
    float _8954;
    if (_8953)
    {
        _8954 = smoothstep(0.550000011920928955078125f, 0.819999992847442626953125f, dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f)));
    }
    else
    {
        _8954 = 0.0f;
    }
    float onRaisedFloor = _8954;
    onGround = max(onGround, onRaisedFloor);
    float slabRim = 0.0f;
    float slabDz = 0.0f;
    bool _8974 = ((builtKind == 0) || (builtKind == 1)) && (!onSnow);
    bool _8980;
    if (_8974)
    {
        _8980 = centre.w < 0.25f;
    }
    else
    {
        _8980 = _8974;
    }
    bool _8983 = _8980 && (seamZ > (-50.0f));
    bool _8991;
    if (_8983)
    {
        _8991 = here.z >= (seamZ - 0.0599999986588954925537109375f);
    }
    else
    {
        _8991 = _8983;
    }
    bool _8999;
    if (_8991)
    {
        _8999 = here.z <= (seamZ + 0.23999999463558197021484375f);
    }
    else
    {
        _8999 = _8991;
    }
    if (_8999)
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
            float _9087 = matchArchWall(param_61, param_62, param_63, param_64, param_65, param_66);
            float3 tmpPos = param_65;
            float2 tmpN = param_66;
            float rimWall = _9087;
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
    uint _9107_dummy_parameter;
    bool _9115 = ((int2(spvTextureSize(simMaskMap, uint(0), _9107_dummy_parameter)).x <= 1) && (onDynamicSim < 0.9900000095367431640625f)) && hasVoxels;
    bool _9121;
    if (_9115)
    {
        _9121 = ambient_shadowView.w > 0.5f;
    }
    else
    {
        _9121 = _9115;
    }
    bool _9127;
    if (_9121)
    {
        _9127 = centre.w < 0.25f;
    }
    else
    {
        _9127 = _9121;
    }
    if (_9127)
    {
        float2 wpSelf = ambient_shadowView.xy + (p.xy * ambient_shadowView.z);
        bool _9145 = wpSelf.x >= ambient_dynShadowBounds.x;
        bool _9153;
        if (_9145)
        {
            _9153 = wpSelf.y >= ambient_dynShadowBounds.y;
        }
        else
        {
            _9153 = _9145;
        }
        bool _9161;
        if (_9153)
        {
            _9161 = wpSelf.x <= ambient_dynShadowBounds.z;
        }
        else
        {
            _9161 = _9153;
        }
        bool _9169;
        if (_9161)
        {
            _9169 = wpSelf.y <= ambient_dynShadowBounds.w;
        }
        else
        {
            _9169 = _9161;
        }
        if (_9169)
        {
            uint _9175_dummy_parameter;
            float2 wSize = float2(int2(spvTextureSize(worldDepthMap, uint(0), _9175_dummy_parameter)));
            bool _9179 = all(bool2(wpSelf.x >= 0.0f.xx.x, wpSelf.y >= 0.0f.xx.y));
            bool _9186;
            if (_9179)
            {
                _9186 = all(bool2(wpSelf.x < wSize.x, wpSelf.y < wSize.y));
            }
            else
            {
                _9186 = _9179;
            }
            if (_9186)
            {
                float wSelf = worldDepthMap.Load(int3(clamp(int2(floor(wpSelf)), int2(0, 0), int2(wSize) - int2(1, 1)), 0)).x;
                bool _9204 = wSelf < 0.99989998340606689453125f;
                bool _9214;
                if (_9204)
                {
                    _9214 = abs(((0.62000000476837158203125f - wSelf) / 0.0030000000260770320892333984375f) - key) < 0.07999999821186065673828125f;
                }
                else
                {
                    _9214 = _9204;
                }
                if (_9214)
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
        bool _9249 = builtKind == 0;
        bool _9258;
        if (!_9249)
        {
            _9258 = (builtKind == 1) && (slabRim > 0.5f);
        }
        else
        {
            _9258 = _9249;
        }
        bool _9263 = (_9258 && worldSpaceAO) && (!onSnow);
        bool _9269;
        if (_9263)
        {
            _9269 = centre.w < 0.25f;
        }
        else
        {
            _9269 = _9263;
        }
        if (((_9269 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f))
        {
            float _9286;
            if (hasVertGrad && (slabRim < 0.5f))
            {
                _9286 = dot(nSurf, float3(0.0f, -0.866025388240814208984375f, 0.5f));
            }
            else
            {
                _9286 = 0.0f;
            }
            float upCheck = _9286;
            float wallStoryRel = max(0.0f, (here.z - hereBase0) - (floor(max(0.0f, (here.z - hereBase0) + 0.0500000007450580596923828125f) / 2.9500000476837158203125f) * 2.9500000476837158203125f));
            float midWallBand = smoothstep(0.4600000083446502685546875f, 0.60000002384185791015625f, wallStoryRel) * (1.0f - smoothstep(2.6700000762939453125f, 2.809999942779541015625f, wallStoryRel));
            float upLo = lerp(0.2800000011920928955078125f, 0.560000002384185791015625f, midWallBand);
            float upHi = lerp(0.439999997615814208984375f, 0.7200000286102294921875f, midWallBand);
            if (upCheck < upHi)
            {
                float wallKey = key - (slabRim * rimKeyShift);
                float _9353;
                if (slabRim > 0.5f)
                {
                    _9353 = 0.0f;
                }
                else
                {
                    _9353 = nSurf.x;
                }
                float3 param_70 = here + float3(0.0f, 0.0f, slabDz);
                float2 param_71 = p.xy - float2(0.0f, 40.0f * slabDz);
                float param_72 = wallKey + (0.800000011920928955078125f * slabDz);
                float param_73 = _9353;
                float3 param_74;
                float2 param_75;
                float _9366 = matchArchWall(param_70, param_71, param_72, param_73, param_74, param_75);
                matchedWallPos = param_74;
                matchedWallN = param_75;
                archWallMatch = _9366;
                if (archWallMatch > 0.001000000047497451305389404296875f)
                {
                    if (slabRim > 0.5f)
                    {
                        matchedWallPos.z = here.z;
                    }
                    archWallMatch *= (1.0f - smoothstep(upLo, upHi, upCheck));
                    float _9390;
                    if (slabRim > 0.5f)
                    {
                        _9390 = 0.0f;
                    }
                    else
                    {
                        _9390 = smoothstep(0.02999999932944774627685546875f, 0.100000001490116119384765625f, dot(here.xy - matchedWallPos.xy, matchedWallN));
                    }
                    float frontOfWall = _9390;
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
    bool _9438 = ((!onSnow) && hasVertGrad) && (archWallMatch < 0.5f);
    bool _9444;
    if (_9438)
    {
        _9444 = centre.w < 0.25f;
    }
    else
    {
        _9444 = _9438;
    }
    bool _9447 = _9444 && (onLevel2Floor < 0.25f);
    bool _9453;
    if (_9447)
    {
        _9453 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _9453 = _9447;
    }
    bool _9457 = _9453 && (riseHere > 108.0f);
    bool _9464;
    if (_9457)
    {
        float3 param_83 = here;
        _9464 = indoors(param_83) < 0.20000000298023223876953125f;
    }
    else
    {
        _9464 = _9457;
    }
    float _9465;
    if (_9464)
    {
        _9465 = (smoothstep(108.0f, 116.0f, riseHere) * smoothstep(0.319999992847442626953125f, 0.60000002384185791015625f, dot(normal, float3(0.0f, -0.866025388240814208984375f, 0.5f)))) * (1.0f - archWallMatch);
    }
    else
    {
        _9465 = 0.0f;
    }
    float highRoof = _9465;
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
    float2 _9530;
    if (length(nLot.xy) > 0.1500000059604644775390625f)
    {
        _9530 = normalize(nLot.xy);
    }
    else
    {
        _9530 = 0.0f.xx;
    }
    float2 horizN = _9530;
    float gableWall = 0.0f;
    bool _9547 = ((worldSpaceAO && (!onSnow)) && hasVertGrad) && (archWallMatch < 0.9900000095367431640625f);
    bool _9553;
    if (_9547)
    {
        _9553 = centre.w < 0.25f;
    }
    else
    {
        _9553 = _9547;
    }
    bool _9562 = ((_9553 && (onFlatFloor < 0.5f)) && (onDynamicSim < 0.5f)) && (roofSnow < 0.5f);
    bool _9568;
    if (_9562)
    {
        _9568 = ambient_sunLot.w > 0.0f;
    }
    else
    {
        _9568 = _9562;
    }
    bool _9572 = _9568 && (riseHere > 102.0f);
    bool _9579;
    if (_9572)
    {
        float3 param_84 = here;
        _9579 = indoors(param_84) < 0.20000000298023223876953125f;
    }
    else
    {
        _9579 = _9572;
    }
    if (_9579)
    {
        float upAbs = abs(nUp);
        bool _9586 = upAbs < 0.319999992847442626953125f;
        bool _9593;
        if (_9586)
        {
            _9593 = length(nLot.xy) > 0.5f;
        }
        else
        {
            _9593 = _9586;
        }
        if (_9593)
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
    float lampWrap = lerp(max(0.36000001430511474609375f, 0.7799999713897705078125f * isObjectSprite), 0.37999999523162841796875f, onAvatarMask);
    float3 spriteLampNormal = normalize(lerp(nSurf, float3(0.0f, 0.0f, 1.0f), lampWrap.xxx));
    float3 _9804;
    if (centre.w > 0.25f)
    {
        _9804 = nSurf;
    }
    else
    {
        _9804 = normalize(lerp(spriteLampNormal, nSurf, onLevel2Floor.xxx));
    }
    float3 lampNormal = _9804;
    if (((centre.w > 0.25f) && (kind != 2)) && (onGround > 0.5f))
    {
        float2 param_94 = pixel;
        float3 param_95 = lampNormal;
        lampNormal = groundLampNormal(param_94, param_95);
    }
    int first = int(fourth * 0.0625f) + 1;
    uint2 seen = uint2(0u, 0u);
    float2 total = 0.0f.xx;
    float2 param_96 = pixel;
    uint2 candidates = lampsAt(param_96);
    float2 _10025;
    while ((candidates.x | candidates.y) != 0u)
    {
        uint2 param_97 = candidates;
        int _9859 = nextLamp(param_97);
        candidates = param_97;
        int index = _9859;
        if (index < first)
        {
            continue;
        }
        int param_98 = index;
        float3 param_99 = pLamp;
        float3 param_100 = lampNormal;
        bool param_101 = true;
        LampShade s = shadeLamp(param_98, param_99, param_100, param_101);
        if (s.raw < 0.00120000005699694156646728515625f)
        {
            continue;
        }
        float2 param_102 = s.lamp.xy;
        float param_103 = s.lamp.z;
        bool param_104 = false;
        float2 param_105 = ambient_frame.xy;
        float3 lampLot = lotPoint(param_102, param_103, param_104, param_105);
        bool _9898 = roofCalm > 0.20000000298023223876953125f;
        bool _9913;
        if (!_9898)
        {
            bool _9903 = inside < 0.25f;
            bool _9912;
            if (_9903)
            {
                _9912 = hereSurf.z > (lampLot.z + 1.0f);
            }
            else
            {
                _9912 = _9903;
            }
            _9913 = _9912;
        }
        else
        {
            _9913 = _9898;
        }
        bool _9920;
        if (_9913)
        {
            float3 param_106 = lampLot;
            _9920 = indoors(param_106) > 0.25f;
        }
        else
        {
            _9920 = _9913;
        }
        if (_9920)
        {
            continue;
        }
        float3 param_107 = hereSurf;
        float3 param_108 = lampLot;
        float param_109 = onFlatFloor;
        float sameSide = lampFloorVis(param_107, param_108, param_109);
        if (sameSide <= 0.00999999977648258209228515625f)
        {
            continue;
        }
        float3 param_110 = hereSurf;
        float3 param_111 = lampLot;
        float param_112 = onFlatFloor;
        float2 param_113 = horizN;
        sameSide *= lampWallVis(param_110, param_111, param_112, param_113);
        if (sameSide <= 0.00999999977648258209228515625f)
        {
            continue;
        }
        float contrib = s.raw * sameSide;
        if (contrib < 0.00120000005699694156646728515625f)
        {
            continue;
        }
        int bit = index - first;
        if ((bit < 30) && (sameSide > 0.5f))
        {
            uint flag = 1u << uint(bit % 15);
            if (bit < 15)
            {
                seen.x |= flag;
            }
            else
            {
                seen.y |= flag;
            }
        }
        float3 param_114 = hereSurf;
        float3 param_115 = 0.0f.xxx;
        float3 param_116 = lampLot;
        float param_117 = onFlatFloor;
        float param_118 = isVertical;
        float param_119 = nUp;
        float2 param_120 = lerp(horizN, 0.0f.xx, onDynamicSim.xx);
        bool param_121 = s.isFire;
        float param_122 = onDynamicSim;
        float part = (contrib * smoothstep(0.00120000005699694156646728515625f, 0.0035000001080334186553955078125f, contrib)) * lampMarch(param_114, param_115, param_116, param_117, param_118, param_119, param_120, param_121, param_122);
        if (s.isFire)
        {
            _10025 = float2(0.0f, part);
        }
        else
        {
            _10025 = float2(part, 0.0f);
        }
        total += _10025;
    }
    uint param_123 = seen.x;
    uint param_124 = seen.y;
    rest = float4(total, lampBitsToHalf(param_123), lampBitsToHalf(param_124));
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.rest = rest;
    return stage_output;
}
