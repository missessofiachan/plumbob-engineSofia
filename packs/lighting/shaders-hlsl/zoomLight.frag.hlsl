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

void frag_main()
{
    float _58;
    if (ambient_extent.w > 0.5f)
    {
        _58 = ambient_extent.w;
    }
    else
    {
        _58 = 1.0f;
    }
    float s = _58;
    float2 limit = max(ambient_extent.xy - 1.0f.xx, 0.0f.xx);
    float2 param = floor(gl_FragCoord.xy);
    float param_1 = s;
    float2 pixel = clamp(floor(termPixel(param, param_1)), 0.0f.xx, limit) + 0.5f.xx;
    float2 scene = (pixel - ambient_view.xy) / ambient_view.z.xx;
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
