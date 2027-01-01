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

Texture2D<float4> depthMap : register(t2, space2);
SamplerState _depthMap_sampler : register(s2, space2);
Texture2D<float4> groundMap : register(t3, space2);
SamplerState _groundMap_sampler : register(s3, space2);
Texture2D<float4> builtSurfaceMap : register(t4, space2);
SamplerState _builtSurfaceMap_sampler : register(s4, space2);
Texture2D<float4> previousLightMap : register(t0, space2);
SamplerState _previousLightMap_sampler : register(s0, space2);
Texture2D<float4> previousTermMap : register(t1, space2);
SamplerState _previousTermMap_sampler : register(s1, space2);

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

float2 termShift(float s)
{
    return mod(floor(ambient_view.xy + 0.5f.xx), s.xx);
}

float2 termPixel(float2 texel, float s)
{
    float param = s;
    return (texel * s) + termShift(param);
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
    bool _102 = abs(other - depth) <= reach;
    bool _118;
    if (_102)
    {
        float4 _112 = abs(builtSurfaceMap.Load(int3(at, 0)) - surface);
        _118 = all(bool4(_112.x < 0.119999997317790985107421875f.xxxx.x, _112.y < 0.119999997317790985107421875f.xxxx.y, _112.z < 0.119999997317790985107421875f.xxxx.z, _112.w < 0.119999997317790985107421875f.xxxx.w));
    }
    else
    {
        _118 = _102;
    }
    return _118;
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
    float _250;
    if (ambient_extent.w > 0.5f)
    {
        _250 = ambient_extent.w;
    }
    else
    {
        _250 = 1.0f;
    }
    float s = _250;
    float2 limit = max(ambient_extent.xy - 1.0f.xx, 0.0f.xx);
    float2 param = floor(gl_FragCoord.xy);
    float param_1 = s;
    float2 pixel = clamp(floor(termPixel(param, param_1)), 0.0f.xx, limit);
    int2 param_2 = int2(pixel);
    int2 param_3 = int2(limit);
    float2 scene = (((pixel + 0.5f.xx) + surfaceInterior(param_2, param_3)) - ambient_view.xy) / ambient_view.z.xx;
    float2 previous = clamp((scene * ambient_previousView.z) + ambient_previousView.xy, 0.5f.xx, limit + 0.5f.xx);
    color = float4(previousLightMap.Load(int3(int2(previous), 0)).xyz, previousTermMap.SampleLevel(_previousTermMap_sampler, previous / ambient_extent.xy, 0.0f).w);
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
