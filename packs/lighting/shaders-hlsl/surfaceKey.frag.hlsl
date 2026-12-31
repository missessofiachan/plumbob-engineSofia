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

Texture2D<float4> depthMap : register(t0, space2);
SamplerState _depthMap_sampler : register(s0, space2);
Texture2D<float4> simMaskMap : register(t1, space2);
SamplerState _simMaskMap_sampler : register(s1, space2);
Texture2D<float4> liftMap : register(t2, space2);
SamplerState _liftMap_sampler : register(s2, space2);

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

float4 surfaceKeyAt(int2 texel, float s)
{
    float2 param = float2(texel);
    float param_1 = s;
    int2 at = clamp(int2(floor(termPixel(param, param_1))), int2(0, 0), max((int2(ambient_extent.xy) - int2(1, 1)), int2(0, 0)));
    uint depth = uint(min(depthMap.Load(int3(at, 0)).x * 1048576.0f, 1048575.0f));
    uint _148_dummy_parameter;
    float _152;
    if (int2(spvTextureSize(simMaskMap, uint(0), _148_dummy_parameter)).x > 1)
    {
        _152 = simMaskMap.Load(int3(at, 0)).x;
    }
    else
    {
        _152 = 0.0f;
    }
    float cover = _152;
    uint _166_dummy_parameter;
    float4 _169;
    if (int2(spvTextureSize(liftMap, uint(0), _166_dummy_parameter)).x > 1)
    {
        _169 = liftMap.Load(int3(at, 0));
    }
    else
    {
        _169 = 0.0f.xxxx;
    }
    float4 snow = _169;
    uint rest = (uint((cover * 127.0f) + 0.5f) + (131u * uint(max(0.0f, dot(snow, float4(1.0f, 2.0f, 4.0f, 8.0f)) + 16.0f) * 50.0f))) & 4095u;
    return float4(uint4(depth, depth >> uint(8), (depth >> uint(16)) | (rest << uint(4)), rest >> uint(4)) & uint4(255u, 255u, 255u, 255u)) / 255.0f.xxxx;
}

float4 bytesToTarget(float4 v)
{
    float3 c = floor((clamp(v.xyz, 0.0f.xxx, 1.0f.xxx) * 255.0f) + 0.5f.xxx) / 255.0f.xxx;
    return float4(lerp(c / 12.9200000762939453125f.xxx, pow((c + 0.054999999701976776123046875f.xxx) / 1.05499994754791259765625f.xxx, 2.400000095367431640625f.xxx), step(0.040449999272823333740234375f.xxx, c)), v.w);
}

void frag_main()
{
    float _236;
    if (ambient_extent.w > 0.5f)
    {
        _236 = ambient_extent.w;
    }
    else
    {
        _236 = 1.0f;
    }
    int2 param = int2(gl_FragCoord.xy);
    float param_1 = _236;
    float4 param_2 = surfaceKeyAt(param, param_1);
    color = bytesToTarget(param_2);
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
