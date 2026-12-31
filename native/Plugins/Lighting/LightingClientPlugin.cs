using System.Diagnostics;
using System.Numerics;
using System.Runtime.InteropServices;
using System.Text.Json;
using SimsNative.Plugins;

namespace Local.Lighting;

public sealed class LightingClientPlugin : ISimsClientPlugin
{
    private const string Assets = "Downloads/local.lighting/shaders/";
    private const int MaxLamps = 64;
    private const int UniformVec4Count = 20 + MaxLamps;
    private const int CasterRows = 64;
    private const int CasterColumns = 128;
    private const int LampGridSize = 32;
    private const int CacheSlots = 2;
    private const int SunBands = 12;
    private const int LampBands = 4;
    private const int ZoomStrips = 3;
    private const int SunFilterPad = 10;
    // Keep in sync with RADIUS in Shaders/objectAo.frag
    private const float AoReach = 30f;
    private static readonly string[] TermSlotKeys = ["term0", "term1"];
    private static readonly string[] SunSlotKeys = ["sun0", "sun1"];
    private static readonly string[] SunStaticKeys = ["sunStatic0", "sunStatic1"];
    private static readonly string[] SunSurfaceKeys = ["sunSurface0", "sunSurface1"];
    private static readonly string[] SunKeyKeys = ["sunKey0", "sunKey1"];
    private static readonly string[] LampKeyKeys = ["lampKey0", "lampKey1"];
    private static readonly string[] LampSlotKeys = ["lampSlot0", "lampSlot1"];
    private static readonly string[] LampShadeKeys = ["lampShade0", "lampShade1"];
    private static readonly string[] LampRestKeys = ["lampRest0", "lampRest1"];
    private static readonly string[] AoSlotKeys = ["ao0", "ao1"];
    private static readonly string[] LightKeys = ["light0", "light1"];
    private static readonly string[] BounceKeys = ["bounce0", "bounce1"];
    private static readonly PluginRenderStage[] ActiveStages = [PluginRenderStage.Lighting];
    private static readonly PluginRenderStage[] EmptyStages = [];

    private readonly record struct StaticLightCacheKey(
        int House,
        long SceneRevision,
        ulong HostRenderSignature,
        int CameraOrientation,
        int ViewLevel,
        bool RoofsVisible,
        Vector2 ViewportOrigin,
        float ViewportScale,
        int Width,
        int Height,
        int SurfaceKey,
        int LiftVersion,
        ulong UniformHash);

    private struct CacheSlotState
    {
        public bool Valid;
        public StaticLightCacheKey Key;
        public PluginPlacementOverlay? Placement;
        public long AnimSeq;
        public long DynSpriteSeq;
        public long PrintSeq;
        public long UseStamp;
        public int DirtyCount;
        public byte DirtyPrintMask;
        public Vector4 Dirty0;
        public Vector4 Dirty1;
        public Vector4 Dirty2;
        public Vector4 Dirty3;

        public readonly bool HasPendingDirty => DirtyCount > 0;

        public readonly Vector4 GetDirty(int index) => index switch
        {
            0 => Dirty0,
            1 => Dirty1,
            2 => Dirty2,
            _ => Dirty3,
        };

        public void SetDirty(int index, Vector4 value)
        {
            switch (index)
            {
                case 0: Dirty0 = value; break;
                case 1: Dirty1 = value; break;
                case 2: Dirty2 = value; break;
                default: Dirty3 = value; break;
            }
        }

        public void AddDirtyBox(Vector4 box, bool isPrint = false)
        {
            static float Area(Vector4 b) => MathF.Max(0f, b.Z - b.X) * MathF.Max(0f, b.W - b.Y);
            static Vector4 Union(Vector4 a, Vector4 b) => new(
                MathF.Min(a.X, b.X), MathF.Min(a.Y, b.Y), MathF.Max(a.Z, b.Z), MathF.Max(a.W, b.W));

            for (int i = 0; i < DirtyCount; i++)
            {
                Vector4 cur = GetDirty(i);
                if (cur.Z + 24f >= box.X && box.Z + 24f >= cur.X && cur.W + 24f >= box.Y && box.W + 24f >= cur.Y)
                {
                    SetDirty(i, Union(cur, box));
                    if (!isPrint)
                        DirtyPrintMask &= (byte)~(1 << i);
                    return;
                }
            }

            if (DirtyCount < 4)
            {
                int idx = DirtyCount++;
                SetDirty(idx, box);
                if (isPrint)
                    DirtyPrintMask |= (byte)(1 << idx);
                else
                    DirtyPrintMask &= (byte)~(1 << idx);
                return;
            }

            Span<Vector4> tmp = stackalloc Vector4[5];
            Span<bool> tmpPrint = stackalloc bool[5];
            for (int i = 0; i < 4; i++)
            {
                tmp[i] = GetDirty(i);
                tmpPrint[i] = (DirtyPrintMask & (1 << i)) != 0;
            }
            tmp[4] = box;
            tmpPrint[4] = isPrint;

            int bestI = 0, bestJ = 1;
            float bestPenalty = float.MaxValue;
            for (int i = 0; i < 5; i++)
            {
                for (int j = i + 1; j < 5; j++)
                {
                    Vector4 u = Union(tmp[i], tmp[j]);
                    float penalty = Area(u) - Area(tmp[i]) - Area(tmp[j]);
                    if (penalty < bestPenalty)
                    {
                        bestPenalty = penalty;
                        bestI = i;
                        bestJ = j;
                    }
                }
            }

            tmp[bestI] = Union(tmp[bestI], tmp[bestJ]);
            tmpPrint[bestI] = tmpPrint[bestI] && tmpPrint[bestJ];
            int outIdx = 0;
            byte nextMask = 0;
            for (int i = 0; i < 5; i++)
            {
                if (i != bestJ)
                {
                    if (tmpPrint[i])
                        nextMask |= (byte)(1 << outIdx);
                    SetDirty(outIdx++, tmp[i]);
                }
            }
            DirtyPrintMask = nextMask;
            DirtyCount = 4;
        }
    }

    private readonly record struct SceneCopyKey(long TermVersion, int ColorSignature, long Animation, long Sprites, float Seconds);

    private sealed class ViewCache
    {
        public int Width;
        public int Height;
        public long UseStamp;
        public (int House, long Rev, ulong HostSig, int Orient, int Level, bool Roofs, Vector2 Origin, float Scale, int W, int H, int SurfKey, int LiftVer, ulong UniformHash) BounceCacheKey;
        public bool HasBounceCache;
        public Vector4 SkyBodyLight;
        public Vector4 SkyBodyTiles;
        public readonly CacheSlotState[] AmbSlots = new CacheSlotState[CacheSlots];
        public readonly CacheSlotState[] SunSlots = new CacheSlotState[CacheSlots];
        public readonly CacheSlotState[] LampSlots = new CacheSlotState[CacheSlots];
        public readonly CacheSlotState[] AoSlots = new CacheSlotState[CacheSlots];
        public int ActiveAmbSlot;
        public int ActiveSunSlot;
        public int ActiveAoSlot;
        public int AoDepthSlot = -1;
        public readonly long[] TermVersion = new long[CacheSlots];
        public readonly long[] LightVersions = new long[CacheSlots];
        public readonly CacheSlotState[] LightStates = new CacheSlotState[CacheSlots];
        public SceneCopyKey? SceneCopy;
        public bool CopyIsLit;
        public int LastPanHouse;
        public Vector2 LastPanOrigin;
        public float LastPanScale;
        public int PanCooldownFrames;
        public int PanStreakFrames;
        public int LatchedMinutes = -1;
        public float LatchedCover = -1f;
        public float LatchedRain = -1f;
        public float LatchedWetness = -1f;
        public float LatchedRise = 6f;
        public float LatchedSet = 20f;
        public float Speed3HoldElapsed;
        public int TargetMinutes = -1;
        public int NextMinutes = -1;
        public int NextSunBand;
        public int NextSunFrames;
        public bool WeatherDue;
        public PluginPointLight[]? ShownLamps;
        public PluginPointLight[]? NextLamps;
        public int LampBand;
        public int LampBandFrames;
        public int LampBandSlot;
        public StaticLightCacheKey? HeldKey;
        public bool WasZooming;
        public int ZoomStrip;

        // Bounced light around moved furniture that is still to be redrawn, a slice per frame.
        public readonly PluginPixelRect[] LateLight = new PluginPixelRect[6];
        public int LateCount;
        public int LateSlot;

        public bool LampBandsPending => LampBand < LampBands && LampBandFrames < 3 * LampBands;

        public void InvalidateLighting()
        {
            ShownLamps = null;
            NextLamps = null;
            HeldKey = null;
            Array.Clear(AmbSlots);
            Array.Clear(SunSlots);
            Array.Clear(LampSlots);
            Array.Clear(AoSlots);
            Array.Clear(LightStates);
            SceneCopy = null;
            AoDepthSlot = -1;
            HasBounceCache = false;
            NextMinutes = -1;
            LateCount = 0;
        }

        public void AddLate(ReadOnlySpan<PluginPixelRect> added, int slot, long waste)
        {
            Span<PluginPixelRect> rects = stackalloc PluginPixelRect[LateLight.Length + added.Length];
            LateLight.AsSpan(0, LateCount).CopyTo(rects);
            added.CopyTo(rects[LateCount..]);
            LateCount = FitRects(rects[..(LateCount + added.Length)], LateLight.Length, waste);
            rects[..LateCount].CopyTo(LateLight);
            LateSlot = slot;
        }

        public PluginPixelRect TakeLate(long area)
        {
            ref PluginPixelRect last = ref LateLight[LateCount - 1];
            int rows = (int)Math.Clamp(area / Math.Max(1, last.Width), 1, last.Height);
            var slice = last with { Height = rows };
            if (rows == last.Height)
                LateCount--;
            else
                last = last with { Y = last.Y + rows, Height = last.Height - rows };
            return slice;
        }
    }

    private IClientPluginContext _context = null!;
    private Dictionary<string, float> _defaults = new(StringComparer.Ordinal);
    private bool _enabled = true;
    private bool _shadows = true;
    private bool _ao = true;
    private bool _cycle = true;
    private bool _atmosphere = true;
    private bool _grass3d = true;
    private int _minutes = 720;

    private readonly ViewCache[] _views = [new(), new()];
    private ViewCache _view = null!;
    private long _termWriteClock;
    private long _cacheUseClock;
    private double _runningClockSeconds;
    private int _lastFireTick = int.MinValue;
    private long _lastRenderTimestamp;
    private float _frameTimeEma = 0.016f;
    private int _slowFrameStreak;
    private int _fastFrameStreak;
    private int _adaptiveScaleBoost;

    public void Initialize(IClientPluginContext context)
    {
        _context = context;
        _defaults = JsonSerializer.Deserialize<Dictionary<string, float>>(context.ReadPluginData("lighting.json"))
            ?? throw new InvalidDataException("Missing lighting.json");
        PublishBlackboard(sun: new Vector3(1f, 0f, 0f), shadowStrength: 0.56f, nightGlow: 0f);
    }

    public bool SuppressVanillaRoomLighting => _enabled;

    public IReadOnlyList<PluginRenderStage> RenderStages => _enabled ? ActiveStages : EmptyStages;

    public void OnServerState(ReadOnlySpan<byte> data)
    {
        try
        {
            using var doc = JsonDocument.Parse(data.ToArray());
            var root = doc.RootElement;
            if (root.TryGetProperty("enabled", out var enEl) && (enEl.ValueKind is JsonValueKind.True or JsonValueKind.False))
                _enabled = enEl.GetBoolean();
            if (root.TryGetProperty("shadows", out var shEl) && (shEl.ValueKind is JsonValueKind.True or JsonValueKind.False))
                _shadows = shEl.GetBoolean();
            if (root.TryGetProperty("ao", out var aoEl) && (aoEl.ValueKind is JsonValueKind.True or JsonValueKind.False))
                _ao = aoEl.GetBoolean();
            if (root.TryGetProperty("cycle", out var cyEl) && (cyEl.ValueKind is JsonValueKind.True or JsonValueKind.False))
                _cycle = cyEl.GetBoolean();
            if (root.TryGetProperty("atmosphere", out var air) && air.ValueKind is JsonValueKind.True or JsonValueKind.False)
                _atmosphere = air.GetBoolean();
            if (root.TryGetProperty("grass3d", out var grass) && grass.ValueKind is JsonValueKind.True or JsonValueKind.False)
                _grass3d = grass.GetBoolean();
            if (root.TryGetProperty("minutes", out var mEl) && mEl.TryGetInt32(out int m))
                _minutes = Math.Clamp(m, 0, 1439);
        }
        catch (JsonException)
        {
        }

        if (!_enabled)
            PublishBlackboard(new Vector3(1f, 0f, 0f), 0f, 0f);
        else
            PublishBlackboard(
                new Vector3(
                    Sky("lighting.sunUp", 1f),
                    Sky("lighting.sunToward", 0f),
                    Sky("lighting.sunRight", 0f)),
                _shadows ? 0.56f : 0f,
                Sky("lighting.nightGlow", 0f));
    }

    private float Default(string key, float fallback = 0f) =>
        _defaults.TryGetValue(key, out float v) ? v : fallback;

    private float Sky(string key, float fallback = 0f) =>
        _context.Blackboard.TryGetValue(key, out float v) && float.IsFinite(v) ? v : fallback;

    private static float Smooth(float x)
    {
        x = Math.Clamp(x, 0f, 1f);
        return x * x * (3f - 2f * x);
    }

    private void PublishBlackboard(Vector3 sun, float shadowStrength, float nightGlow)
    {
        float air = _enabled && _cycle && _atmosphere ? 1f : 0f;
        if (Sky("lighting.atmosphere", -1f) != air)
            _context.SetBlackboardValue("lighting.atmosphere", air);
        _context.SetBlackboardValue("lighting.active", _enabled ? 1f : 0f);
        _context.SetBlackboardValue("lighting.grass3d", _enabled && _grass3d ? 1f : 0f);
        _context.SetBlackboardValue("lighting.shadows", _enabled ? shadowStrength : 0f);
        _context.SetBlackboardValue("lighting.sunUp", sun.X);
        _context.SetBlackboardValue("lighting.sunToward", sun.Y);
        _context.SetBlackboardValue("lighting.sunRight", sun.Z);
        _context.SetBlackboardValue("lighting.nightGlow", _enabled ? nightGlow : 0f);
    }

    private int SelectView(int width, int height)
    {
        int index = Array.FindIndex(_views, v => v.Width == width && v.Height == height);
        if (index < 0)
        {
            index = _views[0].UseStamp <= _views[1].UseStamp ? 0 : 1;
            _views[index] = new ViewCache { Width = width, Height = height };
        }
        _view = _views[index];
        _view.UseStamp = ++_cacheUseClock;
        return index;
    }

    private static float LightningFlash(float seconds, float rain, bool thunder, out Vector3 boltInLot)
    {
        static float Fract(float v) => v - MathF.Floor(v);
        static float Hash12(float x, float y)
        {
            var r = new Vector3(Fract(x * 0.1031f), Fract(y * 0.1031f), Fract(x * 0.1031f));
            r += new Vector3(Vector3.Dot(r, new Vector3(r.Y, r.Z, r.X) + new Vector3(33.33f)));
            return Fract((r.X + r.Y) * r.Z);
        }

        // Keep the timing in sync with the lightning in Seasons' atmosphere.frag.
        float slot = MathF.Floor(seconds / 7f);
        float azimuth = 2f * MathF.PI * Hash12(slot, 13f);
        float elevation = 0.50f + 0.35f * Hash12(slot, 17f);
        boltInLot = new Vector3(
            MathF.Sin(elevation),
            MathF.Cos(elevation) * MathF.Cos(azimuth),
            MathF.Cos(elevation) * MathF.Sin(azimuth));
        if (Hash12(slot, 3f) > (thunder ? 0.55f : (rain - 0.6f) * 1.6f))
            return 0f;
        float dt = seconds - slot * 7f - 1f - 4f * Hash12(slot, 7f);
        if (dt < 0f)
            return 0f;
        float flash = MathF.Exp(-dt * 10f) + (dt < 0.18f ? 0f : 0.7f * MathF.Exp(-(dt - 0.18f) * 9f));
        return MathF.Round(Math.Clamp(flash, 0f, 1f) * 64f) / 64f;
    }

    private void AdvanceMinutes(bool canPrepare)
    {
        int gap = Math.Abs(_view.TargetMinutes - _view.LatchedMinutes);
        gap = Math.Min(gap, 1440 - gap);
        if (!canPrepare || _view.LatchedMinutes < 0 || gap == 0 || gap > 30)
        {
            _view.LatchedMinutes = _view.TargetMinutes;
            _view.NextMinutes = -1;
        }
        else if (_view.NextMinutes < 0)
        {
            _view.NextMinutes = _view.TargetMinutes;
            _view.NextSunBand = 0;
            _view.NextSunFrames = 0;
        }
        else if (_view.NextSunBand >= SunBands || ++_view.NextSunFrames > 3 * SunBands)
        {
            _view.LatchedMinutes = _view.NextMinutes;
            _view.NextMinutes = -1;
        }
    }

    private static PluginTextureFormat KeptFormat(string[] keys) =>
        keys == SunStaticKeys || keys == SunKeyKeys || keys == LampShadeKeys || keys == LampKeyKeys
            ? PluginTextureFormat.ColorSrgb8
            : PluginTextureFormat.Float16Rgba;

    // A switched lamp shows once its kept maps are built, which takes a few frames.
    private PluginLotRenderState LatchLamps(PluginLotRenderState scene, bool canWait)
    {
        var shown = _view.ShownLamps;
        bool same = shown is not null && shown.SequenceEqual(scene.Lights);
        if (!same && shown is not null && canWait && _view.HeldKey is null && scene.Lights.Count > 0)
        {
            if (_view.NextLamps is null)
            {
                _view.NextLamps = [.. scene.Lights];
                _view.LampBand = 0;
                _view.LampBandFrames = 0;
            }
            if (_view.LampBandsPending && _view.NextLamps.SequenceEqual(scene.Lights))
                return scene with { Lights = shown };
        }
        if (!same)
            _view.ShownLamps = [.. scene.Lights];
        _view.NextLamps = null;
        return scene;
    }

    private static void FillLamps(Span<Vector4> slots, IReadOnlyList<PluginPointLight> lights)
    {
        // Fires come first so they get one of the four places per pixel that keep their own flicker.
        int count = Math.Min(lights.Count, MaxLamps);
        int nextFire = 0;
        int nextLamp = 0;
        slots.Clear();
        for (int i = 0; i < count; i++)
            nextLamp += lights[i].SignedIntensity < 0f ? 1 : 0;
        for (int i = 0; i < count; i++)
        {
            var l = lights[i];
            slots[l.SignedIntensity < 0f ? nextFire++ : nextLamp++] = new Vector4(l.X, l.Y, l.Toward, l.SignedIntensity);
        }
    }

    private (Vector3 View, Vector3 Tiles, float Reach) SunVectors(Vector3 inLot)
    {
        var up = new Vector3(0f, -0.8660254f, 0.5f);
        var toward = new Vector3(0f, 0.5f, 0.8660254f);
        var right = new Vector3(1f, 0f, 0f);
        Vector3 view = up * inLot.X + toward * inLot.Y + right * inLot.Z;
        view /= MathF.Max(1e-6f, view.Length());

        float invSqrt2 = 1f / MathF.Sqrt(2f);
        var tiles = new Vector3((inLot.Y + inLot.Z) * invSqrt2, (inLot.Y - inLot.Z) * invSqrt2, inLot.X);
        tiles /= MathF.Max(1e-6f, tiles.Length());
        float reach = MathF.Min(34f, MathF.Max(Default("reach", 14f), 10.0f) / MathF.Max(0.22f, inLot.X));
        return (view, tiles, reach);
    }

    public void Render(IPluginRenderContext render)
    {
        if (!_enabled || render.Stage != PluginRenderStage.Lighting)
            return;

        var scene = render.Scene;
        if (scene.TimeOverrideSeconds is float overrideSec)
            _runningClockSeconds = overrideSec;
        else
            _runningClockSeconds = (_runningClockSeconds + scene.DeltaSeconds) % 3600.0;
        float seconds = scene.TimeOverrideSeconds ?? (float)_runningClockSeconds;

        bool shadowsOn = _shadows && scene.ShadowsEnabled;
        bool aoOn = _ao;
        bool cycleOn = _cycle;

        static float Q128(float v) => MathF.Round(v * 128f) / 128f;
        float wStep = scene.Speed >= 3 ? 32f : 128f;
        float rawCover = MathF.Round(Math.Clamp(Sky("sky.cloudCover"), 0f, 1f) * wStep) / wStep;
        float rawRain = MathF.Round(Math.Clamp(Sky("sky.precipitation"), 0f, 1f) * wStep) / wStep;
        float rawWetness = MathF.Round(Math.Clamp(Sky("sky.wetness"), 0f, 1f) * wStep) / wStep;
        float snowPack = Sky("sky.snowPack") > 0.5f ? 1f : 0f;
        float snowfall = Sky("sky.snowfall") >= 0.5f ? 1f : 0f;
        float thunder = Sky("sky.thunder") > 0.5f ? 1f : 0f;
        float rawRise = MathF.Round(Sky("sky.sunrise", 6f) * 64f) / 64f;
        float rawSet = MathF.Round(Sky("sky.sunset", 20f) * 64f) / 64f;
        float elevationScale = Sky("sky.elevationScale", 0.8f);
        float tintWeatherScale = Q128(Sky("sky.tintScale", 1f));
        float cloudHeight = MathF.Round(Sky("sky.cloudHeight", Default("cloudHeight", 18f)) * 16f) / 16f;

        var sceneColor = render.AcquireSceneBuffer(SceneBufferKind.SceneColor);
        int viewIndex = SelectView(sceneColor.Width, sceneColor.Height);
        bool samePanContext = scene.House == _view.LastPanHouse && MathF.Abs(scene.ViewportScale - _view.LastPanScale) <= 1e-5f;
        if (!samePanContext)
            _view.PanCooldownFrames = 0;
        else if (scene.ViewportOrigin != _view.LastPanOrigin)
            _view.PanCooldownFrames = 16;
        else if (_view.PanCooldownFrames > 0)
            _view.PanCooldownFrames--;

        bool activelyPanning = _view.PanCooldownFrames > 0;
        _view.LastPanHouse = scene.House;
        _view.LastPanOrigin = scene.ViewportOrigin;
        _view.LastPanScale = scene.ViewportScale;
        bool wasZooming = _view.WasZooming;
        _view.WasZooming = scene.IsZoomInterpolating;
        scene = LatchLamps(scene, samePanContext && !activelyPanning && !scene.HasBuildOverlay && scene.DebugViewMode == 0);
        if (activelyPanning)
        {
            _view.PanStreakFrames++;
            _view.NextSunFrames = 0;
            _view.Speed3HoldElapsed = 0f;
            if (_view.LatchedMinutes < 0 || Math.Abs(_minutes - _view.LatchedMinutes) > 5 || _view.PanStreakFrames > 240)
            {
                _view.LatchedMinutes = _minutes;
                _view.TargetMinutes = _minutes;
                _view.NextMinutes = -1;
                _view.LatchedCover = rawCover;
                _view.LatchedRain = rawRain;
                _view.LatchedWetness = rawWetness;
                _view.LatchedRise = rawRise;
                _view.LatchedSet = rawSet;
            }
        }
        else if (scene.Speed >= 3)
        {
            _view.PanStreakFrames = 0;
            float realDt = MathF.Min((float)scene.DeltaSeconds / Math.Max(1, scene.Speed), 0.1f);
            _view.Speed3HoldElapsed += realDt;
            if (_view.LatchedMinutes < 0 || _view.Speed3HoldElapsed >= 0.30f || Math.Abs(_minutes - _view.LatchedMinutes) > 30)
            {
                _view.Speed3HoldElapsed = 0f;
                _view.TargetMinutes = (_minutes / 5) * 5;
                _view.WeatherDue = true;
            }
        }
        else
        {
            _view.PanStreakFrames = 0;
            _view.Speed3HoldElapsed = 0f;
            int minStep = scene.Speed == 2 ? 2 : 1;
            _view.TargetMinutes = minStep > 1 ? (_minutes / minStep) * minStep : _minutes;
            _view.WeatherDue = true;
        }
        if (!activelyPanning)
        {
            AdvanceMinutes(shadowsOn && cycleOn
                && scene.DebugViewMode == 0
                && !scene.HasBuildOverlay
                && !scene.IsZoomInterpolating
                && scene.SunDirectionOverride is null
                && scene.LotHeightFrame.HasValue);
            if (_view.WeatherDue && (scene.Speed < 3 || _view.NextMinutes < 0))
            {
                _view.WeatherDue = false;
                _view.LatchedCover = rawCover;
                _view.LatchedRain = rawRain;
                _view.LatchedWetness = rawWetness;
                _view.LatchedRise = rawRise;
                _view.LatchedSet = rawSet;
            }
        }

        float cover = _view.LatchedCover;
        float rain = _view.LatchedRain;
        float wetness = _view.LatchedWetness;
        float rise = _view.LatchedRise;
        float set = _view.LatchedSet;

        float shadowVal = shadowsOn ? 0.56f : 0f;
        float aoVal = aoOn ? 1.00f : 0f;
        float contactVal = aoOn && scene.ShadowsEnabled ? 0.62f : 0f;
        float windowVal = shadowsOn ? 1.55f : 0f;
        float lampVal = cycleOn ? 1.25f : 0f;
        float tintVal = cycleOn ? 0.78f * tintWeatherScale : 0f;
        float nightVal = cycleOn ? 0.15f : 1.0f;

        float hour = _view.LatchedMinutes / 60f;
        float sunRise = rise - 0.75f;
        float day = (hour - sunRise) / MathF.Max(1f, set - sunRise);
        float skyDim = 1f - 0.35f * cover - 0.15f * rain;
        float light = cycleOn
            ? Smooth((hour - rise + 0.75f) / 1.75f) * Smooth((set + 0.75f - hour) / 2.0f) * Math.Clamp(skyDim, 0.35f, 1f)
            : 1f;

        Vector3 SkyBody(float atHour, out float shadow, out float window)
        {
            float dayAt = (atHour - sunRise) / MathF.Max(1f, set - sunRise);
            bool sunIsUp = dayAt > 0f && dayAt < 1f;
            float nightSpan = 24f - (set - sunRise);
            float nightAge = atHour >= set ? atHour - set : atHour + (24f - set);
            float moonPhase = Math.Clamp(nightAge / MathF.Max(1f, nightSpan), 0f, 1f);
            float moonElevation = (0.18f + 0.65f * MathF.Sin(MathF.PI * moonPhase)) * 0.5f * MathF.PI * 0.75f;
            float moonAzimuth = MathF.Atan2(-0.25f, -1f) + (MathF.Atan2(0.85f, 0.35f) - MathF.Atan2(-0.25f, -1f)) * moonPhase;
            float moonGround = MathF.Cos(moonElevation);
            float moonUp = MathF.Sin(moonElevation);
            float moonToward = moonGround * (MathF.Cos(moonAzimuth) + MathF.Sin(moonAzimuth)) / MathF.Sqrt(2f);
            float moonRight = moonGround * (MathF.Cos(moonAzimuth) - MathF.Sin(moonAzimuth)) / MathF.Sqrt(2f);
            float moonClear = Math.Clamp(1f - cover * 1.15f, 0f, 1f) * Math.Clamp(1f - rain * 4f, 0f, 1f);
            float moonStrength = !sunIsUp ? Math.Min(1f, Math.Min(moonPhase / 0.12f, (1f - moonPhase) / 0.12f)) * moonClear : 0f;

            float bodyUp, bodyToward, bodyRight;
            if (sunIsUp || !cycleOn)
            {
                float sunDay = cycleOn ? dayAt : 0.42f;
                float elevation = (0.14f + 0.62f * MathF.Sin(MathF.PI * sunDay)) * 0.5f * MathF.PI * elevationScale;
                float azimuth = MathF.Atan2(0.2f, -1f) + (MathF.Atan2(1f, 0.2f) - MathF.Atan2(0.2f, -1f)) * sunDay;
                float ground = MathF.Cos(elevation);
                bodyUp = MathF.Sin(elevation);
                bodyToward = ground * (MathF.Cos(azimuth) + MathF.Sin(azimuth)) / MathF.Sqrt(2f);
                bodyRight = ground * (MathF.Cos(azimuth) - MathF.Sin(azimuth)) / MathF.Sqrt(2f);
                float directSunFade = Math.Max(0f, 1f - Math.Max(0f, cover - 0.35f) / 0.55f) * (1f - 0.7f * rain);
                float strength = (cycleOn ? Math.Min(1f, Math.Min(dayAt / 0.035f, (1f - dayAt) / 0.06f)) : 1f) * directSunFade;
                shadow = shadowVal * strength;
                window = windowVal * strength;
            }
            else
            {
                bodyUp = moonUp;
                bodyToward = moonToward;
                bodyRight = moonRight;
                shadow = shadowVal * 0.14f * moonStrength;
                window = windowVal * 0.08f * moonStrength;
            }
            return new Vector3(bodyUp, bodyToward, bodyRight);
        }

        Vector3 sunInLot = SkyBody(hour, out float shadowOut, out float windowOut);
        if (scene.SunDirectionOverride is { } fixedSun)
            sunInLot = fixedSun;
        float lampScale = 1f + (0.25f - 1f) * light;
        float baseLight = nightVal + (1f - nightVal) * light;
        float lampGain = lampVal * lampScale;
        float glow = cycleOn ? Math.Clamp((lampScale - 0.25f) / 0.75f, 0f, 1f) : 0f;
        float tint = tintVal * (1f - 0.75f * cover) * Smooth((light - nightVal) / MathF.Max(0.05f, 1f - nightVal));
        float dayProgress = cycleOn ? Math.Clamp(day, 0f, 1f) : 0.5f;
        bool thunderActive = (rain > 0.6f || thunder > 0.5f) && snowfall < 0.5f;
        Vector3 boltInLot = default;
        float flash = thunderActive
            ? LightningFlash(MathF.Ceiling(Sky("seasons.clock", seconds) * 30f) / 30f, rain, thunder > 0.5f, out boltInLot)
            : 0f;
        Vector3 skyBodyInLot = sunInLot;
        float skyBodyShadow = shadowOut;
        bool boltShadows = flash > 0f && shadowsOn && shadowOut < 0.06f;
        if (boltShadows)
        {
            sunInLot = boltInLot;
            shadowOut = MathF.Max(shadowOut, 0.002f);
        }
        PublishBlackboard(skyBodyInLot, MathF.Max(shadowOut, MathF.Max(aoVal, contactVal)), glow);

        var (sun, sunTiles, reach) = SunVectors(sunInLot);

        float orientation = scene.CameraOrientation;

        var sceneDepth = render.AcquireSceneBuffer(SceneBufferKind.SceneDepth);
        var groundDepth = render.AcquireSceneBuffer(SceneBufferKind.GroundDepth);
        var liftMap = render.TryGetSharedTexture("surface.lift", out var sharedLift)
            ? sharedLift
            : render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16);
        var simMask = render.AcquireSceneBuffer(SceneBufferKind.AvatarMask);

        long nowTs = Stopwatch.GetTimestamp();
        if (_lastRenderTimestamp != 0 && scene.DebugViewMode == 0)
        {
            float wallDt = (float)(nowTs - _lastRenderTimestamp) / Stopwatch.Frequency;
            if (wallDt is > 0.002f and < 0.25f)
            {
                _frameTimeEma += (wallDt - _frameTimeEma) * 0.12f;
                if (_frameTimeEma > 0.055f)
                {
                    _slowFrameStreak++;
                    _fastFrameStreak = 0;
                    if (_slowFrameStreak >= 30 && _adaptiveScaleBoost == 0)
                    {
                        _adaptiveScaleBoost = 1;
                        _slowFrameStreak = 0;
                    }
                }
                else if (_frameTimeEma < 0.022f)
                {
                    _fastFrameStreak++;
                    _slowFrameStreak = 0;
                    if (_fastFrameStreak >= 90 && _adaptiveScaleBoost > 0)
                    {
                        _adaptiveScaleBoost = 0;
                        _fastFrameStreak = 0;
                    }
                }
                else
                {
                    _slowFrameStreak = 0;
                    _fastFrameStreak = 0;
                }
            }
        }
        _lastRenderTimestamp = nowTs;

        bool highResolution = sceneColor.Width > 1280 || sceneColor.Height > 900;
        int baseScale = highResolution ? 2 : 1;
        int scaleBoost = highResolution && scene.IsZoomInterpolating ? 1 : _adaptiveScaleBoost;
        if (scene.ViewportScale < baseScale + 1) scaleBoost = 0;
        int scaleFactor = scene.DebugViewMode > 0 ? 1 : baseScale + scaleBoost;
        float ambScale = scaleFactor;
        int termW = (sceneColor.Width + scaleFactor - 1) / scaleFactor;
        int termH = (sceneColor.Height + scaleFactor - 1) / scaleFactor;

        int surfaceKey = snowPack > 0.5f ? 2 : 0;
        bool hasHeightFrame = scene.LotHeightFrame.HasValue;
        Span<Vector4> uniforms = stackalloc Vector4[UniformVec4Count];
        uniforms.Clear();
        uniforms[0] = new Vector4(scene.ViewportOrigin.X, scene.ViewportOrigin.Y, scene.ViewportScale, Default("groundOffset"));
        uniforms[1] = new Vector4(Default("radius", 38f), aoVal, shadowOut, Default("thickness", 16f));
        uniforms[2] = new Vector4(sun, reach);
        uniforms[3] = new Vector4(scene.CanvasSize.X, scene.CanvasSize.Y, scene.DebugViewMode, ambScale);
        uniforms[4] = new Vector4(scene.Lights.Count, Default("lampReach", 240f), lampGain, baseLight);
        uniforms[5] = new Vector4(Default("contactRadius", 10f), contactVal, hasHeightFrame ? windowOut : 0f, scene.IndoorBaseAltitude);
        uniforms[6] = scene.LotHeightFrame ?? new Vector4(0f, 0f, 1f, 0f);
        uniforms[7] = new Vector4(sunTiles, hasHeightFrame ? reach : 0f);
        bool atmosphere = _atmosphere && cycleOn && hasHeightFrame && scene.DebugViewMode == 0;
        uniforms[8] = new Vector4(cover, atmosphere ? 1f : 0f, orientation, cloudHeight);
        // The ambient pass uses all 16 samplers. A positive margin selects the scenery mask instead of snow lift at binding 5.
        int pavingMargin = atmosphere && wetness > 0f && liftMap.Width <= 1 ? scene.SurroundingsMargin : 0;
        uniforms[9] = new Vector4(atmosphere ? Sky("sky.season", -1f) : -1f, pavingMargin, scene.LotWidth, scene.LotHeight);
        uniforms[10] = new Vector4(rain, wetness, seconds, hasHeightFrame ? glow : 0f);
        uniforms[11] = new Vector4(tint, 0f, 0f, dayProgress);
        bool hasFireLight = false;
        Vector4 fireDirtyUnion = default;
        bool hasFireBox = false;
        float baseLampReach = Default("lampReach", 240f);
        int boundLamps = Math.Min(scene.Lights.Count, MaxLamps);
        FillLamps(uniforms.Slice(12, MaxLamps), scene.Lights);
        for (int i = 0; i < boundLamps; i++)
        {
            var l = scene.Lights[i];
            if (l.SignedIntensity < 0f && lampGain > 0.001f)
            {
                hasFireLight = true;
                float fr = 1.50f * baseLampReach * Math.Clamp(MathF.Sqrt(MathF.Abs(l.SignedIntensity) * lampGain), 0.35f, 1.0f);
                var fb = new Vector4(l.X - fr, l.Y - fr, l.X + fr, l.Y + fr);
                fireDirtyUnion = hasFireBox
                    ? new Vector4(MathF.Min(fireDirtyUnion.X, fb.X), MathF.Min(fireDirtyUnion.Y, fb.Y), MathF.Max(fireDirtyUnion.Z, fb.Z), MathF.Max(fireDirtyUnion.W, fb.W))
                    : fb;
                hasFireBox = true;
            }
        }
        int curFireTick = hasFireLight
            ? (activelyPanning && _lastFireTick != int.MinValue ? _lastFireTick : (int)MathF.Floor(seconds * 18f))
            : 0;
        bool fireTicked = hasFireLight && _lastFireTick != int.MinValue && curFireTick != _lastFireTick;
        _lastFireTick = hasFireLight ? curFireTick : int.MinValue;

        uniforms[10].Z = hasFireLight ? curFireTick / 18f : 0f;
        uniforms[11].Y = flash;
        uniforms[11].Z = boltShadows ? 1f : 0f;

        int ext = 12 + MaxLamps;
        float bounceActive = aoOn && hasHeightFrame ? 1f : 0f;
        uniforms[ext] = new Vector4(snowPack, snowfall, thunder, bounceActive);
        uniforms[ext + 1] = scene.WorldShadowViewport ?? Vector4.Zero;
        uniforms[ext + 2] = scene.WorldDynamicShadowBounds ?? new Vector4(-1e6f, -1e6f, 1e6f, 1e6f);
        uniforms[ext + 3] = scene.WorldVoxelShadowBounds ?? new Vector4(-1e6f, -1e6f, 1e6f, 1e6f);
        uniforms[ext + 4] = scene.WorldRoofShadowBounds ?? new Vector4(-1e6f, -1e6f, 1e6f, 1e6f);
        uniforms[ext + 5] = scene.WorldCasterZBounds ?? new Vector4(-64f, 64f, -64f, 64f);
        uniforms[ext + 6] = scene.WorldSceneryShadowViewport ?? Vector4.Zero;

        static ulong HashVectors(ReadOnlySpan<Vector4> vecs)
        {
            ReadOnlySpan<byte> bytes = MemoryMarshal.AsBytes(vecs);
            ulong h = 14695981039346656037UL;
            for (int b = 0; b < bytes.Length; b++)
                h = (h ^ bytes[b]) * 1099511628211UL;
            return h;
        }

        Span<Vector4> scratchUniforms = stackalloc Vector4[UniformVec4Count];
        uniforms.CopyTo(scratchUniforms);
        scratchUniforms[0] = new Vector4(0f, 0f, scene.ViewportScale, Default("groundOffset"));
        scratchUniforms[10].Z = 0f;
        scratchUniforms[ext + 2] = Vector4.Zero;
        // These bounds only skip empty space. A changed shadow volume always comes with a new revision or sequence.
        scratchUniforms[ext + 3] = Vector4.Zero;
        Vector4 roofHeights = uniforms[ext + 5] with { X = 0f, Y = 0f };
        scratchUniforms[ext + 5] = roofHeights;
        ulong ambientUniformHash = HashVectors(scratchUniforms);

        Vector2 bounceOriginBucket = new(
            MathF.Floor(scene.ViewportOrigin.X / 96f),
            MathF.Floor(scene.ViewportOrigin.Y / 96f));
        scratchUniforms[0] = new Vector4(bounceOriginBucket.X, bounceOriginBucket.Y, scene.ViewportScale, Default("groundOffset"));
        scratchUniforms[10].Z = hasFireLight ? MathF.Round(seconds * 2f) * 0.5f : 0f;
        scratchUniforms[11].Y = 0f;
        scratchUniforms[11].Z = 0f;
        if (boltShadows)
        {
            scratchUniforms[1].Z = skyBodyShadow;
            scratchUniforms[2] = _view.SkyBodyLight;
            scratchUniforms[7] = _view.SkyBodyTiles;
        }
        else
        {
            _view.SkyBodyLight = uniforms[2];
            _view.SkyBodyTiles = uniforms[7];
        }
        ulong bounceUniformHash = HashVectors(scratchUniforms);

        Span<Vector4> sunUniformSlice = stackalloc Vector4[14];
        sunUniformSlice[0] = new Vector4(0f, 0f, scene.ViewportScale, Default("groundOffset"));
        sunUniformSlice[1] = new Vector4(shadowOut > 0.001f ? 1f : 0f, scene.IndoorBaseAltitude, orientation, 0f);
        sunUniformSlice[2] = uniforms[2];
        sunUniformSlice[3] = uniforms[3];
        sunUniformSlice[4] = uniforms[6];
        sunUniformSlice[5] = uniforms[7];
        sunUniformSlice[6] = new Vector4(0f, 0f, scene.LotWidth, scene.LotHeight);
        sunUniformSlice[7] = uniforms[ext + 1];
        sunUniformSlice[8] = Vector4.Zero;
        sunUniformSlice[9] = uniforms[ext + 4];
        sunUniformSlice[10] = roofHeights;
        sunUniformSlice[11] = uniforms[ext + 6];
        sunUniformSlice[12] = Vector4.Zero;
        sunUniformSlice[13] = Vector4.Zero;
        ulong sunUniformHash = HashVectors(sunUniformSlice);

        Span<Vector4> aoUniformSlice = stackalloc Vector4[5];
        aoUniformSlice[0] = new Vector4(0f, 0f, scene.ViewportScale, 0f);
        aoUniformSlice[1] = new Vector4(0f, aoVal > 0.001f ? 1f : 0f, scene.VanillaLightingSuppressed ? 1f : 0f, 0f);
        aoUniformSlice[2] = uniforms[3];
        aoUniformSlice[3] = uniforms[6];
        aoUniformSlice[4] = new Vector4(0f, 0f, 0f, hasHeightFrame ? 1f : 0f);
        ulong aoUniformHash = HashVectors(aoUniformSlice);

        int liftVersion = sharedLift.Id != 0 ? (int)MathF.Round(Sky("seasons.liftVersion", 0f)) : 0;
        long printDirtySeq = sharedLift.Id != 0 ? (long)Math.Round(Sky("seasons.printDirtySeq", 0f)) : 0L;
        var nextAmbientStaticKey = new StaticLightCacheKey(
            scene.House,
            scene.SceneRevision,
            scene.HostRenderSignature,
            scene.CameraOrientation,
            scene.ViewLevel,
            scene.RoofsVisible,
            scene.ViewportOrigin,
            scene.ViewportScale,
            termW,
            termH,
            surfaceKey,
            liftVersion,
            ambientUniformHash);
        var nextSunStaticKey = nextAmbientStaticKey with { UniformHash = sunUniformHash };
        // Lamp strength over the day and flicker are left out: the kept lamp maps only hold what stands in the light's way.
        StaticLightCacheKey LampKey(ReadOnlySpan<Vector4> from)
        {
            Span<Vector4> slice = stackalloc Vector4[9 + MaxLamps];
            slice.Clear();
            slice[0] = new Vector4(0f, 0f, scene.ViewportScale, Default("groundOffset"));
            slice[1] = from[3];
            slice[2] = new Vector4(from[4].X, from[4].Y, scene.IndoorBaseAltitude, orientation);
            slice[3] = from[6];
            slice[4] = new Vector4(from[9].Y > 0f ? 1f : 0f, scene.LotWidth, scene.LotHeight, 0f);
            slice[5] = from[ext + 1];
            slice[7] = from[ext + 4];
            slice[8] = roofHeights;
            from.Slice(12, MaxLamps).CopyTo(slice[9..]);
            return nextAmbientStaticKey with { UniformHash = HashVectors(slice) };
        }

        var nextLampStaticKey = LampKey(uniforms);
        var nextAoStaticKey = nextAmbientStaticKey with { UniformHash = aoUniformHash };
        var nextBounceKey = (
            scene.House,
            scene.SceneRevision,
            scene.HostRenderSignature,
            scene.CameraOrientation,
            scene.ViewLevel,
            scene.RoofsVisible,
            bounceOriginBucket,
            scene.ViewportScale,
            termW,
            termH,
            surfaceKey,
            liftVersion,
            UniformHash: bounceUniformHash);

        bool TryPan(Vector2 previous, out int dx, out int dy)
        {
            // Match termShift in ambientUniforms.glsl, including negative origins.
            static int Grid(float x, int scale) => (int)MathF.Floor(MathF.Floor(x + 0.5f) / scale);

            var current = scene.ViewportOrigin;
            dx = Grid(current.X, scaleFactor) - Grid(previous.X, scaleFactor);
            dy = Grid(current.Y, scaleFactor) - Grid(previous.Y, scaleFactor);
            var delta = current - previous;
            return delta != Vector2.Zero && delta.X == MathF.Round(delta.X) && delta.Y == MathF.Round(delta.Y)
                && Math.Abs(dx) < termW / 2 && Math.Abs(dy) < termH / 2;
        }

        static void RollForwardSlotDirty(
            Span<CacheSlotState> slots,
            long prevAnim,
            long curAnim,
            long prevDyn,
            long curDyn,
            IReadOnlyList<Vector4>? animBoxes,
            long curPrint,
            Vector4? printBox)
        {
            bool hasAnimStep = (prevAnim != curAnim || prevDyn != curDyn) && animBoxes is not null;
            for (int i = 0; i < slots.Length; i++)
            {
                if (!slots[i].Valid)
                    continue;
                if (hasAnimStep && slots[i].AnimSeq == prevAnim && slots[i].DynSpriteSeq == prevDyn)
                {
                    slots[i].AnimSeq = curAnim;
                    slots[i].DynSpriteSeq = curDyn;
                    if (animBoxes is { Count: > 0 })
                    {
                        for (int b = 0; b < animBoxes.Count; b++)
                            slots[i].AddDirtyBox(animBoxes[b]);
                    }
                }
                if (printBox is { } pb && curPrint == slots[i].PrintSeq + 1)
                {
                    slots[i].PrintSeq = curPrint;
                    slots[i].AddDirtyBox(pb, isPrint: true);
                }
            }
        }

        bool keepsLamps = boundLamps > 0 && lampGain > 0.001f && hasHeightFrame && scene.DebugViewMode == 0 && !scene.IsZoomInterpolating
            && render.AcquireSceneBuffer(SceneBufferKind.VoxelMap).Width > 1;

        PluginTextureHandle term;
        bool lightCacheable = !scene.HasBuildOverlay
            || ((scene.CanCacheBuildLighting || scene.PlacementOverlay.HasValue) && !scene.IsZoomInterpolating && !hasFireLight);
        bool placementChanged = false;
        bool skipAmbientCompute = false;
        Span<PluginPixelRect> termScissorsBuf = stackalloc PluginPixelRect[14];
        Span<PluginPixelRect> sunFilterScissorsBuf = stackalloc PluginPixelRect[14];
        Span<PluginPixelRect> aoFilterScissorsBuf = stackalloc PluginPixelRect[12];
        int termScissorCount = 0;
        int sunFilterScissorCount = 0;
        int aoFilterScissorCount = 0;
        bool useAmbientScissor = false;
        bool useSunScissor = false;
        bool useAoScissor = false;
        int inPlaceSunSlot = -1;
        int panSunDonor = -1;
        int panSunDx = 0;
        int panSunDy = 0;
        int inPlaceAoSlot = -1;
        int panAoDonor = -1;
        int panAoDx = 0;
        int panAoDy = 0;
        Span<PluginTextureHandle> sunPool = stackalloc PluginTextureHandle[CacheSlots];
        bool sunPoolReady = false;
        Span<PluginTextureHandle> aoPool = stackalloc PluginTextureHandle[CacheSlots];
        bool aoPoolReady = false;
        int zoomSource = -1;
        bool lightHeld = false;
        bool zoomStrips = false;
        bool furnitureMoved = false;
        bool lateLightOnly = false;
        int movedLampSlot = -1;
        Span<PluginPixelRect> movedLampRects = stackalloc PluginPixelRect[8];
        int movedLampCount = 0;
        int lightDonor = -1;
        long lightDonorVersion = 0;
        CacheSlotState lightDonorState = default;
        int lightPanDx = 0;
        int lightPanDy = 0;

        if (scene.DebugViewMode > 0)
        {
            term = scene.DebugViewMode == 1
                ? render.GetOrCreateTarget("aoDbg0", sceneColor.Width, sceneColor.Height, PluginTextureFormat.ColorSrgb8, out _)
                : sceneColor;
            _view.InvalidateLighting();
        }
        else
        {
            Span<PluginTextureHandle> termPool = stackalloc PluginTextureHandle[CacheSlots];
            for (int i = 0; i < CacheSlots; i++)
            {
                termPool[i] = render.GetOrCreateTarget(TermSlotKeys[i], termW, termH, PluginTextureFormat.ColorSrgb8, out bool created);
                if (created)
                {
                    _view.AmbSlots[i].Valid = false;
                    _view.TermVersion[i] = ++_termWriteClock;
                }
            }
            if (shadowOut > 0.001f && hasHeightFrame)
            {
                for (int i = 0; i < CacheSlots; i++)
                {
                    sunPool[i] = render.GetOrCreateTarget(SunSlotKeys[i], termW, termH, PluginTextureFormat.Float16Rgba, out bool sc);
                    _ = render.GetOrCreateTarget(SunStaticKeys[i], termW, termH, PluginTextureFormat.ColorSrgb8, out bool staticCreated);
                    _ = render.GetOrCreateTarget(SunSurfaceKeys[i], termW, termH, PluginTextureFormat.Float16Rgba, out bool surfaceCreated);
                    _ = render.GetOrCreateTarget(SunKeyKeys[i], termW, termH, PluginTextureFormat.ColorSrgb8, out bool keyCreated);
                    if (sc || staticCreated || surfaceCreated || keyCreated)
                        _view.SunSlots[i].Valid = false;
                }
                sunPoolReady = true;
            }

            if (aoOn && hasHeightFrame)
            {
                for (int i = 0; i < CacheSlots; i++)
                {
                    aoPool[i] = render.GetOrCreateTarget(AoSlotKeys[i], termW, termH, PluginTextureFormat.MaskR8, out bool ac);
                    if (ac)
                        _view.AoSlots[i].Valid = false;
                }
                aoPoolReady = true;
            }

            if (!scene.HasBuildOverlay)
            {
                Vector4? curPrintBox = printDirtySeq > 0
                    ? new Vector4(
                        Sky("seasons.printDirtyMinX", -1e5f),
                        Sky("seasons.printDirtyMinY", -1e5f),
                        Sky("seasons.printDirtyMaxX", 1e5f),
                        Sky("seasons.printDirtyMaxY", 1e5f))
                    : null;
                foreach (var view in _views)
                {
                    RollForwardSlotDirty(
                        view.AmbSlots,
                        scene.PreviousAnimationSequence,
                        scene.AnimationSequence,
                        scene.PreviousDynamicSpriteSequence,
                        scene.DynamicSpriteSequence,
                        scene.AnimationDirtySceneBoxes,
                        printDirtySeq,
                        curPrintBox);
                    RollForwardSlotDirty(
                        view.SunSlots,
                        scene.PreviousAnimationSequence,
                        scene.AnimationSequence,
                        scene.PreviousDynamicSpriteSequence,
                        scene.DynamicSpriteSequence,
                        scene.AnimationDirtySceneBoxes,
                        printDirtySeq,
                        curPrintBox);
                    RollForwardSlotDirty(
                        view.LampSlots,
                        scene.PreviousAnimationSequence,
                        scene.AnimationSequence,
                        scene.PreviousDynamicSpriteSequence,
                        scene.DynamicSpriteSequence,
                        scene.AnimationDirtySceneBoxes,
                        printDirtySeq,
                        curPrintBox);
                    RollForwardSlotDirty(
                        view.AoSlots,
                        scene.PreviousAnimationSequence,
                        scene.AnimationSequence,
                        scene.PreviousDynamicSpriteSequence,
                        scene.DynamicSpriteSequence,
                        scene.AnimationDirtySceneBoxes,
                        0L,
                        null);
                    RollForwardSlotDirty(
                        view.LightStates,
                        scene.PreviousAnimationSequence,
                        scene.AnimationSequence,
                        scene.PreviousDynamicSpriteSequence,
                        scene.DynamicSpriteSequence,
                        scene.AnimationDirtySceneBoxes,
                        printDirtySeq,
                        curPrintBox);
                }
                if (fireTicked && hasFireBox)
                {
                    foreach (var view in _views)
                    {
                        for (int i = 0; i < CacheSlots; i++)
                        {
                            if (view.AmbSlots[i].Valid)
                                view.AmbSlots[i].AddDirtyBox(fireDirtyUnion);
                        }
                    }
                }
            }

            ref var previous = ref _view.LightStates[_view.ActiveAmbSlot];
            bool sameLot = !scene.HasBuildOverlay && previous.Valid
                && previous.Key == (nextAmbientStaticKey with
                {
                    HostRenderSignature = previous.Key.HostRenderSignature,
                    ViewportOrigin = previous.Key.ViewportOrigin,
                    ViewportScale = previous.Key.ViewportScale,
                    Width = previous.Key.Width,
                    Height = previous.Key.Height,
                    UniformHash = previous.Key.UniformHash
                });
            if (wasZooming && !scene.IsZoomInterpolating)
            {
                // Maps left over from an earlier visit to this view cost as much to touch up as to build again.
                for (int i = 0; i < CacheSlots; i++)
                {
                    if (_view.LampSlots[i].HasPendingDirty)
                        _view.LampSlots[i].Valid = false;
                }
            }
            bool lampMapsMissing = keepsLamps
                && !(_view.LampSlots[0].Valid && _view.LampSlots[0].Key == nextLampStaticKey)
                && !(_view.LampSlots[1].Valid && _view.LampSlots[1].Key == nextLampStaticKey);
            if (sameLot && lampMapsMissing && previous.Key.ViewportScale == scene.ViewportScale
                && previous.Key.ViewportOrigin == scene.ViewportOrigin
                && _view.HeldKey == nextLampStaticKey && _view.LampBandsPending)
            {
                lightHeld = true;
                skipAmbientCompute = true;
            }
            else if (sameLot && (scene.IsZoomInterpolating || (wasZooming && lampMapsMissing)))
            {
                zoomSource = _view.ActiveAmbSlot;
                _view.ActiveAmbSlot = 1 - zoomSource;
            }

            int exactAmbSlot = -1;
            bool needsBuildSun = scene.HasBuildOverlay && atmosphere && sunPoolReady;
            ref var activeSun = ref _view.SunSlots[_view.ActiveSunSlot];
            if (!lightHeld && lightCacheable && (!needsBuildSun || (activeSun.Valid && activeSun.Key == nextSunStaticKey)))
            {
                for (int i = 0; i < CacheSlots; i++)
                {
                    if (_view.AmbSlots[i].Valid
                        && !_view.AmbSlots[i].HasPendingDirty
                        && _view.AmbSlots[i].Key == nextAmbientStaticKey
                        && _view.AmbSlots[i].AnimSeq == scene.AnimationSequence
                        && _view.AmbSlots[i].DynSpriteSeq == scene.DynamicSpriteSequence
                        && _view.AmbSlots[i].PrintSeq == printDirtySeq)
                    {
                        exactAmbSlot = i;
                        break;
                    }
                }
            }

            if (!lightHeld && exactAmbSlot < 0 && scene.FurnitureChange is { } change && ReuseAroundFurniture(change, uniforms.Slice(12, boundLamps), uniforms[ext + 5].X, termScissorsBuf, sunFilterScissorsBuf, aoFilterScissorsBuf, movedLampRects))
            {
                furnitureMoved = true;
                useAmbientScissor = termScissorCount > 0;
                term = termPool[_view.ActiveAmbSlot];
                lightDonor = useAmbientScissor ? _view.ActiveAmbSlot : -1;
                lightDonorState = _view.AmbSlots[_view.ActiveAmbSlot];
                lightDonorVersion = _view.TermVersion[_view.ActiveAmbSlot];
                useSunScissor = sunPoolReady;
                inPlaceSunSlot = _view.ActiveSunSlot;
                useAoScissor = aoPoolReady;
                inPlaceAoSlot = _view.ActiveAoSlot;
                _view.HasBounceCache = false;
                _view.NextSunBand = 0;
            }
            else if (lightHeld)
            {
                _view.LateCount = 0;
                term = termPool[_view.ActiveAmbSlot];
            }
            else if (exactAmbSlot >= 0)
            {
                _view.ActiveAmbSlot = exactAmbSlot;
                _view.AmbSlots[exactAmbSlot].UseStamp = ++_cacheUseClock;
                term = termPool[exactAmbSlot];
                ref var cached = ref _view.AmbSlots[exactAmbSlot];
                bool overlayMoved = cached.Placement != scene.PlacementOverlay;
                if (_view.LateSlot != exactAmbSlot || !scene.HasBuildOverlay)
                    _view.LateCount = 0;
                skipAmbientCompute = !overlayMoved && _view.LateCount == 0;
                var previousPlacement = cached.Placement ?? scene.PlacementOverlay;
                var placement = scene.PlacementOverlay ?? cached.Placement;
                if (!skipAmbientCompute && scene.HasBuildOverlay && hasHeightFrame && sharedLift.Id == 0)
                {
                    placementChanged = true;
                    lateLightOnly = !overlayMoved;
                    if (overlayMoved && previousPlacement is { } from && placement is { } to)
                    {
                        termScissorCount = PlacementRects(termScissorsBuf, from, to, scene, termW, termH, scaleFactor, false);
                        if (termScissorCount > 0 && bounceActive > 0.5f)
                        {
                            Span<PluginPixelRect> ring = stackalloc PluginPixelRect[2];
                            int ringCount = PlacementRects(ring, from, to, scene, termW, termH, scaleFactor, true);
                            _view.AddLate(ring[..ringCount], exactAmbSlot, (long)termW * termH / 64);
                        }

                        ref var ao = ref _view.AoSlots[_view.ActiveAoSlot];
                        if (aoPoolReady && ao.Valid && !ao.HasPendingDirty && ao.Key == nextAoStaticKey
                            && ao.AnimSeq == scene.AnimationSequence && ao.DynSpriteSeq == scene.DynamicSpriteSequence)
                        {
                            aoFilterScissorCount = PlacementRects(aoFilterScissorsBuf, from, to, scene, termW, termH, scaleFactor, false);
                            useAoScissor = aoFilterScissorCount > 0;
                            inPlaceAoSlot = _view.ActiveAoSlot;
                        }
                    }
                    if (_view.LateCount > 0)
                        termScissorsBuf[termScissorCount++] = _view.TakeLate((long)termW * termH * 3 / 10);
                    if (termScissorCount > 0)
                    {
                        useAmbientScissor = true;
                        lightDonor = exactAmbSlot;
                        lightDonorState = cached;
                        lightDonorVersion = _view.TermVersion[exactAmbSlot];
                    }
                }
            }
            else
            {
                if (_view.LateCount > 0)
                {
                    _view.AmbSlots[_view.LateSlot].Valid = false;
                    _view.LateCount = 0;
                }
                int stationaryDeltaSlot = -1;
                int panDonorSlot = -1;
                long panDonorBestStamp = -1;
                int panDxTerm = 0;
                int panDyTerm = 0;

                if (!scene.HasBuildOverlay)
                {
                    for (int i = 0; i < CacheSlots; i++)
                    {
                        if (!_view.AmbSlots[i].Valid)
                            continue;
                        bool animOk = _view.AmbSlots[i].AnimSeq == scene.AnimationSequence
                            && _view.AmbSlots[i].DynSpriteSeq == scene.DynamicSpriteSequence
                            && _view.AmbSlots[i].PrintSeq == printDirtySeq;
                        if (!animOk)
                            continue;

                        if (_view.AmbSlots[i].Key == nextAmbientStaticKey)
                        {
                            stationaryDeltaSlot = i;
                            break;
                        }

                        var origin = _view.AmbSlots[i].Key.ViewportOrigin;
                        if (_view.AmbSlots[i].Key == (nextAmbientStaticKey with { ViewportOrigin = origin })
                            && _view.AmbSlots[i].UseStamp > panDonorBestStamp
                            && TryPan(origin, out int dx, out int dy))
                        {
                            panDonorSlot = i;
                            panDonorBestStamp = _view.AmbSlots[i].UseStamp;
                            panDxTerm = dx;
                            panDyTerm = dy;
                        }
                    }
                }

                int chosenDonor = stationaryDeltaSlot >= 0 ? stationaryDeltaSlot : panDonorSlot;
                bool isPanDonor = stationaryDeltaSlot < 0 && panDonorSlot >= 0;
                if (chosenDonor >= 0)
                {
                    ref CacheSlotState donor = ref _view.AmbSlots[chosenDonor];
                    Span<Vector4> rawBoxes = stackalloc Vector4[6];
                    Span<bool> rawPrintOnly = stackalloc bool[6];
                    int rawCount = 0;
                    for (int i = 0; i < donor.DirtyCount && rawCount < rawBoxes.Length; i++)
                    {
                        rawPrintOnly[rawCount] = (donor.DirtyPrintMask & (1 << i)) != 0;
                        rawBoxes[rawCount++] = donor.GetDirty(i);
                    }

                    if (!isPanDonor && rawCount == 0)
                    {
                        donor.DirtyCount = 0;
                        donor.DirtyPrintMask = 0;
                        donor.UseStamp = ++_cacheUseClock;
                        _view.ActiveAmbSlot = chosenDonor;
                        term = termPool[chosenDonor];
                        for (int s = 0; s < CacheSlots; s++)
                        {
                            if (_view.SunSlots[s].Valid && _view.SunSlots[s].Key == nextSunStaticKey)
                            {
                                _view.SunSlots[s].DirtyCount = 0;
                                _view.SunSlots[s].DirtyPrintMask = 0;
                                _view.SunSlots[s].UseStamp = _cacheUseClock;
                            }
                            if (_view.AoSlots[s].Valid && _view.AoSlots[s].Key == nextAoStaticKey)
                            {
                                _view.AoSlots[s].DirtyCount = 0;
                                _view.AoSlots[s].DirtyPrintMask = 0;
                                _view.AoSlots[s].UseStamp = _cacheUseClock;
                            }
                        }
                        skipAmbientCompute = true;
                    }
                    else
                    {
                        int remX0 = 0;
                        int remX1 = termW;
                        int remY0 = 0;
                        int remY1 = termH;
                        if (isPanDonor)
                        {
                            int borderHalo = (int)MathF.Ceiling(MathF.Max(16f, 36f * scene.ViewportScale / ambScale));
                            var scroll = scene.ViewportOrigin - donor.Key.ViewportOrigin;
                            lightPanDx = (int)scroll.X;
                            lightPanDy = (int)scroll.Y;
                            if (lightPanDy > 0)
                            {
                                int yh1 = Math.Min(termH, panDyTerm + borderHalo);
                                if (yh1 > 0)
                                {
                                    var r = new PluginPixelRect(0, 0, termW, yh1);
                                    termScissorsBuf[termScissorCount++] = r;
                                    sunFilterScissorsBuf[sunFilterScissorCount++] = r;
                                    aoFilterScissorsBuf[aoFilterScissorCount++] = r;
                                }
                                remY0 = yh1;
                            }
                            else if (lightPanDy < 0)
                            {
                                int yh0 = Math.Max(0, termH + panDyTerm - borderHalo);
                                if (termH > yh0)
                                {
                                    var r = new PluginPixelRect(0, yh0, termW, termH - yh0);
                                    termScissorsBuf[termScissorCount++] = r;
                                    sunFilterScissorsBuf[sunFilterScissorCount++] = r;
                                    aoFilterScissorsBuf[aoFilterScissorCount++] = r;
                                }
                                remY1 = yh0;
                            }
                            if (remY1 > remY0)
                            {
                                if (lightPanDx > 0)
                                {
                                    int xw = Math.Min(termW, panDxTerm + borderHalo);
                                    if (xw > 0)
                                    {
                                        var r = new PluginPixelRect(0, remY0, xw, remY1 - remY0);
                                        termScissorsBuf[termScissorCount++] = r;
                                        sunFilterScissorsBuf[sunFilterScissorCount++] = r;
                                        aoFilterScissorsBuf[aoFilterScissorCount++] = r;
                                    }
                                    remX0 = xw;
                                }
                                else if (lightPanDx < 0)
                                {
                                    int rx0 = Math.Max(0, termW + panDxTerm - borderHalo);
                                    if (termW > rx0)
                                    {
                                        var r = new PluginPixelRect(rx0, remY0, termW - rx0, remY1 - remY0);
                                        termScissorsBuf[termScissorCount++] = r;
                                        sunFilterScissorsBuf[sunFilterScissorCount++] = r;
                                        aoFilterScissorsBuf[aoFilterScissorCount++] = r;
                                    }
                                    remX1 = rx0;
                                }
                            }
                        }

                        float dropStoriesZ = Math.Max(0, scene.ViewLevel - 1) * 2.95f;
                        float invSunZ = shadowOut > 0.001f ? 1f / MathF.Max(0.22f, sunTiles.Z) : 0f;
                        float invAmb = 1f / ambScale;

                        if (rawCount > 0 && remX1 > remX0 && remY1 > remY0)
                        {
                            for (int i = 0; i < rawCount && termScissorCount < termScissorsBuf.Length; i++)
                            {
                                Vector4 b = rawBoxes[i];
                                bool printOnly = rawPrintOnly[i];
                                if (!printOnly && aoFilterScissorCount < aoFilterScissorsBuf.Length)
                                {
                                    const float aoScenePad = AoReach + 4f;
                                    int ax0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + (b.X - aoScenePad) * scene.ViewportScale) * invAmb) - 4, remX0, remX1);
                                    int ay0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + (b.Y - aoScenePad) * scene.ViewportScale) * invAmb) - 4, remY0, remY1);
                                    int ax1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + (b.Z + aoScenePad) * scene.ViewportScale) * invAmb) + 4, ax0, remX1);
                                    int ay1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + (b.W + aoScenePad) * scene.ViewportScale) * invAmb) + 4, ay0, remY1);
                                    if (ax1 > ax0 && ay1 > ay0)
                                        aoFilterScissorsBuf[aoFilterScissorCount++] = new PluginPixelRect(ax0, ay0, ax1 - ax0, ay1 - ay0);
                                }

                                float bw = MathF.Max(0f, b.Z - b.X);
                                float bh = MathF.Max(0f, b.W - b.Y);
                                float casterH = Math.Clamp((bh - 0.32f * bw) / 40f + 0.30f, 0.40f, 2.05f);
                                float tGround = (!printOnly && shadowOut > 0.001f) ? MathF.Min(reach, (dropStoriesZ + casterH) * invSunZ) : 0f;
                                Vector2 groundSweep = printOnly
                                    ? Vector2.Zero
                                    : new(
                                        -32f * (sunTiles.X - sunTiles.Y) * tGround,
                                        -16f * (sunTiles.X + sunTiles.Y) * tGround + 40f * dropStoriesZ);

                                float sbx0 = b.X - 18f, sby0 = b.Y - 18f, sbx1 = b.Z + 18f, sby1 = b.W + 18f;
                                float footY0 = MathF.Max(sby0, b.W - 32f);
                                bool splitSweep = !printOnly
                                    && MathF.Abs(groundSweep.X) * scene.ViewportScale * invAmb > 64f
                                    && MathF.Abs(groundSweep.Y) * scene.ViewportScale * invAmb > 48f;

                                if (splitSweep)
                                {
                                    Vector2 swMidA = groundSweep * 0.56f;
                                    Vector2 swMidB = groundSweep * 0.44f;
                                    float saX0 = MathF.Min(sbx0, sbx0 + swMidA.X);
                                    float saY0 = MathF.Min(sby0, footY0 + swMidA.Y);
                                    float saX1 = MathF.Max(sbx1, sbx1 + swMidA.X);
                                    float saY1 = MathF.Max(sby1, sby1 + swMidA.Y);
                                    float sbX0 = MathF.Min(sbx0 + swMidB.X, sbx0 + groundSweep.X);
                                    float sbY0 = MathF.Min(footY0 + swMidB.Y, footY0 + groundSweep.Y);
                                    float sbX1 = MathF.Max(sbx1 + swMidB.X, sbx1 + groundSweep.X);
                                    float sbY1 = MathF.Max(sby1 + swMidB.Y, sby1 + groundSweep.Y);

                                    int stAx0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + saX0 * scene.ViewportScale) * invAmb) - 6, remX0, remX1);
                                    int stAy0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + saY0 * scene.ViewportScale) * invAmb) - 6, remY0, remY1);
                                    int stAx1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + saX1 * scene.ViewportScale) * invAmb) + 6, stAx0, remX1);
                                    int stAy1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + saY1 * scene.ViewportScale) * invAmb) + 6, stAy0, remY1);
                                    if (stAx1 > stAx0 && stAy1 > stAy0 && sunFilterScissorCount < sunFilterScissorsBuf.Length)
                                        sunFilterScissorsBuf[sunFilterScissorCount++] = new PluginPixelRect(stAx0, stAy0, stAx1 - stAx0, stAy1 - stAy0);

                                    int stBx0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + sbX0 * scene.ViewportScale) * invAmb) - 6, remX0, remX1);
                                    int stBy0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + sbY0 * scene.ViewportScale) * invAmb) - 6, remY0, remY1);
                                    int stBx1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + sbX1 * scene.ViewportScale) * invAmb) + 6, stBx0, remX1);
                                    int stBy1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + sbY1 * scene.ViewportScale) * invAmb) + 6, stBy0, remY1);
                                    if (stBx1 > stBx0 && stBy1 > stBy0 && sunFilterScissorCount < sunFilterScissorsBuf.Length)
                                        sunFilterScissorsBuf[sunFilterScissorCount++] = new PluginPixelRect(stBx0, stBy0, stBx1 - stBx0, stBy1 - stBy0);

                                    float bx0 = b.X - 26f, by0 = b.Y - 26f, bx1 = b.Z + 26f, by1 = b.W + 26f;
                                    float sx0 = MathF.Min(bx0, saX0);
                                    float sy0 = MathF.Min(by0, saY0);
                                    float sx1 = MathF.Max(bx1, saX1);
                                    float sy1 = MathF.Max(by1, saY1);
                                    if (boundLamps > 0 && lampGain > 0.08f && bw < 360f)
                                    {
                                        float cx0 = b.X - 6f, cy0 = b.Y - 6f, cx1 = b.Z + 6f, cy1 = b.W + 6f;
                                        float lampVisRadius = 95f + 125f * glow;
                                        float maxLampSimDist = 72f + 108f * glow;
                                        float maxShadowThrow = 24f + 80f * glow;
                                        for (int li = 0; li < boundLamps; li++)
                                        {
                                            var l = scene.Lights[li];
                                            float effPower = MathF.Abs(l.SignedIntensity) * lampGain;
                                            if (effPower < 0.06f)
                                                continue;
                                            if (cx1 < l.X - maxLampSimDist || cx0 > l.X + maxLampSimDist || cy1 < l.Y - maxLampSimDist || cy0 > l.Y + maxLampSimDist)
                                                continue;
                                            if (l.X <= cx1) sx1 = MathF.Max(sx1, MathF.Min(l.X + lampVisRadius, MathF.Min(cx1 + maxShadowThrow, l.X + (cx1 - l.X) * 2.0f)));
                                            if (l.X >= cx0) sx0 = MathF.Min(sx0, MathF.Max(l.X - lampVisRadius, MathF.Max(cx0 - maxShadowThrow, l.X + (cx0 - l.X) * 2.0f)));
                                            if (l.Y <= cy1) sy1 = MathF.Max(sy1, MathF.Min(l.Y + lampVisRadius, MathF.Min(cy1 + maxShadowThrow, l.Y + (cy1 - l.Y) * 2.0f)));
                                            if (l.Y >= cy0) sy0 = MathF.Min(sy0, MathF.Max(l.Y - lampVisRadius, MathF.Max(cy0 - maxShadowThrow, l.Y + (cy0 - l.Y) * 2.0f)));
                                        }
                                    }

                                    int tAx0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + sx0 * scene.ViewportScale) * invAmb) - 8, remX0, remX1);
                                    int tAy0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + sy0 * scene.ViewportScale) * invAmb) - 8, remY0, remY1);
                                    int tAx1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + sx1 * scene.ViewportScale) * invAmb) + 8, tAx0, remX1);
                                    int tAy1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + sy1 * scene.ViewportScale) * invAmb) + 8, tAy0, remY1);
                                    if (tAx1 > tAx0 && tAy1 > tAy0 && termScissorCount < termScissorsBuf.Length)
                                        termScissorsBuf[termScissorCount++] = new PluginPixelRect(tAx0, tAy0, tAx1 - tAx0, tAy1 - tAy0);

                                    int tBx0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + sbX0 * scene.ViewportScale) * invAmb) - 8, remX0, remX1);
                                    int tBy0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + sbY0 * scene.ViewportScale) * invAmb) - 8, remY0, remY1);
                                    int tBx1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + sbX1 * scene.ViewportScale) * invAmb) + 8, tBx0, remX1);
                                    int tBy1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + sbY1 * scene.ViewportScale) * invAmb) + 8, tBy0, remY1);
                                    if (tBx1 > tBx0 && tBy1 > tBy0 && termScissorCount < termScissorsBuf.Length)
                                        termScissorsBuf[termScissorCount++] = new PluginPixelRect(tBx0, tBy0, tBx1 - tBx0, tBy1 - tBy0);
                                }
                                else
                                {
                                    float sunX0 = MathF.Min(sbx0, sbx0 + groundSweep.X);
                                    float sunY0 = MathF.Min(sby0, footY0 + groundSweep.Y);
                                    float sunX1 = MathF.Max(sbx1, sbx1 + groundSweep.X);
                                    float sunY1 = MathF.Max(sby1, sby1 + groundSweep.Y);
                                    int stx0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + sunX0 * scene.ViewportScale) * invAmb) - 6, remX0, remX1);
                                    int sty0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + sunY0 * scene.ViewportScale) * invAmb) - 6, remY0, remY1);
                                    int stx1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + sunX1 * scene.ViewportScale) * invAmb) + 6, stx0, remX1);
                                    int sty1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + sunY1 * scene.ViewportScale) * invAmb) + 6, sty0, remY1);
                                    if (stx1 > stx0 && sty1 > sty0 && sunFilterScissorCount < sunFilterScissorsBuf.Length)
                                        sunFilterScissorsBuf[sunFilterScissorCount++] = new PluginPixelRect(stx0, sty0, stx1 - stx0, sty1 - sty0);

                                    float bx0 = b.X - 26f, by0 = b.Y - 26f, bx1 = b.Z + 26f, by1 = b.W + 26f;
                                    float sx0 = MathF.Min(bx0, sunX0);
                                    float sy0 = MathF.Min(by0, sunY0);
                                    float sx1 = MathF.Max(bx1, sunX1);
                                    float sy1 = MathF.Max(by1, sunY1);

                                    if (!printOnly && boundLamps > 0 && lampGain > 0.08f && bw < 360f)
                                    {
                                        float cx0 = b.X - 6f, cy0 = b.Y - 6f, cx1 = b.Z + 6f, cy1 = b.W + 6f;
                                        float lampVisRadius = 95f + 125f * glow;
                                        float maxLampSimDist = 72f + 108f * glow;
                                        float maxShadowThrow = 24f + 80f * glow;
                                        for (int li = 0; li < boundLamps; li++)
                                        {
                                            var l = scene.Lights[li];
                                            float effPower = MathF.Abs(l.SignedIntensity) * lampGain;
                                            if (effPower < 0.06f)
                                                continue;
                                            if (cx1 < l.X - maxLampSimDist || cx0 > l.X + maxLampSimDist || cy1 < l.Y - maxLampSimDist || cy0 > l.Y + maxLampSimDist)
                                                continue;
                                            if (l.X <= cx1) sx1 = MathF.Max(sx1, MathF.Min(l.X + lampVisRadius, MathF.Min(cx1 + maxShadowThrow, l.X + (cx1 - l.X) * 2.0f)));
                                            if (l.X >= cx0) sx0 = MathF.Min(sx0, MathF.Max(l.X - lampVisRadius, MathF.Max(cx0 - maxShadowThrow, l.X + (cx0 - l.X) * 2.0f)));
                                            if (l.Y <= cy1) sy1 = MathF.Max(sy1, MathF.Min(l.Y + lampVisRadius, MathF.Min(cy1 + maxShadowThrow, l.Y + (cy1 - l.Y) * 2.0f)));
                                            if (l.Y >= cy0) sy0 = MathF.Min(sy0, MathF.Max(l.Y - lampVisRadius, MathF.Max(cy0 - maxShadowThrow, l.Y + (cy0 - l.Y) * 2.0f)));
                                        }
                                    }

                                    int tx0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + sx0 * scene.ViewportScale) * invAmb) - 8, remX0, remX1);
                                    int ty0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + sy0 * scene.ViewportScale) * invAmb) - 8, remY0, remY1);
                                    int tx1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + sx1 * scene.ViewportScale) * invAmb) + 8, tx0, remX1);
                                    int ty1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + sy1 * scene.ViewportScale) * invAmb) + 8, ty0, remY1);
                                    if (tx1 > tx0 && ty1 > ty0)
                                        termScissorsBuf[termScissorCount++] = new PluginPixelRect(tx0, ty0, tx1 - tx0, ty1 - ty0);
                                }
                            }
                        }

                        if (!isPanDonor && termScissorCount == 0)
                        {
                            donor.DirtyCount = 0;
                            donor.DirtyPrintMask = 0;
                            donor.UseStamp = ++_cacheUseClock;
                            _view.ActiveAmbSlot = chosenDonor;
                            term = termPool[chosenDonor];
                            for (int s = 0; s < CacheSlots; s++)
                            {
                                if (_view.SunSlots[s].Valid && _view.SunSlots[s].Key == nextSunStaticKey)
                                {
                                    _view.SunSlots[s].DirtyCount = 0;
                                    _view.SunSlots[s].DirtyPrintMask = 0;
                                    _view.SunSlots[s].UseStamp = _cacheUseClock;
                                }
                                if (_view.AoSlots[s].Valid && _view.AoSlots[s].Key == nextAoStaticKey)
                                {
                                    _view.AoSlots[s].DirtyCount = 0;
                                    _view.AoSlots[s].DirtyPrintMask = 0;
                                    _view.AoSlots[s].UseStamp = _cacheUseClock;
                                }
                            }
                            skipAmbientCompute = true;
                        }
                        else if (termScissorCount > 0)
                        {
                            long maxMergeWaste = (long)termW * termH / 64;
                            termScissorCount = MergeRects(termScissorsBuf[..termScissorCount], maxMergeWaste);
                            while (termScissorCount > 6)
                            {
                                termScissorsBuf[termScissorCount - 2] = UnionRect(termScissorsBuf[termScissorCount - 2], termScissorsBuf[termScissorCount - 1]);
                                termScissorCount--;
                                termScissorCount = MergeRects(termScissorsBuf[..termScissorCount], maxMergeWaste);
                            }
                            if (sunFilterScissorCount > 0)
                            {
                                sunFilterScissorCount = MergeRects(sunFilterScissorsBuf[..sunFilterScissorCount], maxMergeWaste);
                                while (sunFilterScissorCount > 6)
                                {
                                    sunFilterScissorsBuf[sunFilterScissorCount - 2] = UnionRect(sunFilterScissorsBuf[sunFilterScissorCount - 2], sunFilterScissorsBuf[sunFilterScissorCount - 1]);
                                    sunFilterScissorCount--;
                                    sunFilterScissorCount = MergeRects(sunFilterScissorsBuf[..sunFilterScissorCount], maxMergeWaste);
                                }
                            }
                            if (aoFilterScissorCount > 0)
                            {
                                aoFilterScissorCount = MergeRects(aoFilterScissorsBuf[..aoFilterScissorCount], maxMergeWaste);
                                while (aoFilterScissorCount > 6)
                                {
                                    aoFilterScissorsBuf[aoFilterScissorCount - 2] = UnionRect(aoFilterScissorsBuf[aoFilterScissorCount - 2], aoFilterScissorsBuf[aoFilterScissorCount - 1]);
                                    aoFilterScissorCount--;
                                    aoFilterScissorCount = MergeRects(aoFilterScissorsBuf[..aoFilterScissorCount], maxMergeWaste);
                                }
                            }

                            long aoArea = 0;
                            for (int i = 0; i < aoFilterScissorCount; i++)
                                aoArea += (long)aoFilterScissorsBuf[i].Width * aoFilterScissorsBuf[i].Height;
                            if (aoPoolReady && aoFilterScissorCount > 0 && aoArea < (long)termW * termH * 78 / 100)
                            {
                                if (isPanDonor)
                                {
                                    long bestAoStamp = -1;
                                    for (int s = 0; s < CacheSlots; s++)
                                    {
                                        if (!_view.AoSlots[s].Valid
                                            || _view.AoSlots[s].AnimSeq != scene.AnimationSequence
                                            || _view.AoSlots[s].DynSpriteSeq != scene.DynamicSpriteSequence)
                                        {
                                            continue;
                                        }
                                        if (_view.AoSlots[s].Key == (nextAoStaticKey with { ViewportOrigin = donor.Key.ViewportOrigin })
                                            && _view.AoSlots[s].UseStamp > bestAoStamp)
                                        {
                                            bestAoStamp = _view.AoSlots[s].UseStamp;
                                            panAoDonor = s;
                                            panAoDx = panDxTerm;
                                            panAoDy = panDyTerm;
                                            useAoScissor = true;
                                        }
                                    }
                                }
                                else
                                {
                                    for (int s = 0; s < CacheSlots; s++)
                                    {
                                        if (_view.AoSlots[s].Valid
                                            && _view.AoSlots[s].Key == nextAoStaticKey
                                            && _view.AoSlots[s].AnimSeq == scene.AnimationSequence
                                            && _view.AoSlots[s].DynSpriteSeq == scene.DynamicSpriteSequence)
                                        {
                                            inPlaceAoSlot = s;
                                            useAoScissor = true;
                                            break;
                                        }
                                    }
                                }
                            }

                            long sunArea = 0;
                            for (int i = 0; i < sunFilterScissorCount; i++)
                                sunArea += (long)sunFilterScissorsBuf[i].Width * sunFilterScissorsBuf[i].Height;
                            if (sunPoolReady && sunFilterScissorCount > 0 && sunArea < (long)termW * termH * 78 / 100)
                            {
                                if (isPanDonor)
                                {
                                    long bestSunStamp = -1;
                                    for (int s = 0; s < CacheSlots; s++)
                                    {
                                        if (!_view.SunSlots[s].Valid
                                            || _view.SunSlots[s].AnimSeq != scene.AnimationSequence
                                            || _view.SunSlots[s].DynSpriteSeq != scene.DynamicSpriteSequence
                                            || _view.SunSlots[s].PrintSeq != printDirtySeq)
                                        {
                                            continue;
                                        }
                                        if (_view.SunSlots[s].Key == (nextSunStaticKey with { ViewportOrigin = donor.Key.ViewportOrigin })
                                            && _view.SunSlots[s].UseStamp > bestSunStamp)
                                        {
                                            bestSunStamp = _view.SunSlots[s].UseStamp;
                                            panSunDonor = s;
                                            panSunDx = panDxTerm;
                                            panSunDy = panDyTerm;
                                            useSunScissor = true;
                                        }
                                    }
                                }
                                else
                                {
                                    for (int s = 0; s < CacheSlots; s++)
                                    {
                                        if (_view.SunSlots[s].Valid
                                            && _view.SunSlots[s].Key == nextSunStaticKey
                                            && _view.SunSlots[s].AnimSeq == scene.AnimationSequence
                                            && _view.SunSlots[s].DynSpriteSeq == scene.DynamicSpriteSequence
                                            && _view.SunSlots[s].PrintSeq == printDirtySeq)
                                        {
                                            inPlaceSunSlot = s;
                                            useSunScissor = true;
                                            break;
                                        }
                                    }
                                }
                            }

                            long area = 0;
                            for (int i = 0; i < termScissorCount; i++)
                                area += (long)termScissorsBuf[i].Width * termScissorsBuf[i].Height;
                            if (area < (long)termW * termH * 78 / 100)
                            {
                                useAmbientScissor = true;
                                lightDonor = chosenDonor;
                                lightDonorVersion = _view.TermVersion[chosenDonor];
                                lightDonorState = _view.AmbSlots[chosenDonor];
                                if (isPanDonor)
                                {
                                    int ambDst = 1 - chosenDonor;
                                    render.CopyTextureShifted(termPool[chosenDonor], termPool[ambDst], panDxTerm, panDyTerm);
                                    _view.ActiveAmbSlot = ambDst;
                                    term = termPool[ambDst];
                                }
                                else
                                {
                                    _view.ActiveAmbSlot = chosenDonor;
                                    term = termPool[chosenDonor];
                                }
                            }
                            else
                            {
                                term = termPool[_view.ActiveAmbSlot];
                            }
                        }
                        else
                        {
                            term = termPool[_view.ActiveAmbSlot];
                        }
                    }
                }
                else
                {
                    if (sunPoolReady && !scene.HasBuildOverlay)
                    {
                        for (int s = 0; s < CacheSlots; s++)
                        {
                            if (_view.SunSlots[s].Valid
                                && _view.SunSlots[s].HasPendingDirty
                                && _view.SunSlots[s].Key == nextSunStaticKey
                                && _view.SunSlots[s].AnimSeq == scene.AnimationSequence
                                && _view.SunSlots[s].DynSpriteSeq == scene.DynamicSpriteSequence
                                && _view.SunSlots[s].PrintSeq == printDirtySeq)
                            {
                                float dropStoriesZ = Math.Max(0, scene.ViewLevel - 1) * 2.95f;
                                float invSunZ = shadowOut > 0.001f ? 1f / MathF.Max(0.22f, sunTiles.Z) : 0f;
                                float invAmb = 1f / ambScale;
                                for (int bi = 0; bi < _view.SunSlots[s].DirtyCount && sunFilterScissorCount < sunFilterScissorsBuf.Length; bi++)
                                {
                                    Vector4 b = _view.SunSlots[s].GetDirty(bi);
                                    bool printOnly = (_view.SunSlots[s].DirtyPrintMask & (1 << bi)) != 0;
                                    float bw = MathF.Max(0f, b.Z - b.X);
                                    float bh = MathF.Max(0f, b.W - b.Y);
                                    float casterH = Math.Clamp((bh - 0.32f * bw) / 40f + 0.30f, 0.40f, 2.05f);
                                    float tGround = (!printOnly && shadowOut > 0.001f) ? MathF.Min(reach, (dropStoriesZ + casterH) * invSunZ) : 0f;
                                    Vector2 groundSweep = printOnly
                                        ? Vector2.Zero
                                        : new(
                                            -32f * (sunTiles.X - sunTiles.Y) * tGround,
                                            -16f * (sunTiles.X + sunTiles.Y) * tGround + 40f * dropStoriesZ);
                                    float sbx0 = b.X - 18f, sby0 = b.Y - 18f, sbx1 = b.Z + 18f, sby1 = b.W + 18f;
                                    float footY0 = MathF.Max(sby0, b.W - 32f);
                                    float sunX0 = MathF.Min(sbx0, sbx0 + groundSweep.X);
                                    float sunY0 = MathF.Min(sby0, footY0 + groundSweep.Y);
                                    float sunX1 = MathF.Max(sbx1, sbx1 + groundSweep.X);
                                    float sunY1 = MathF.Max(sby1, sby1 + groundSweep.Y);
                                    int stx0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + sunX0 * scene.ViewportScale) * invAmb) - 6, 0, termW);
                                    int sty0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + sunY0 * scene.ViewportScale) * invAmb) - 6, 0, termH);
                                    int stx1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + sunX1 * scene.ViewportScale) * invAmb) + 6, stx0, termW);
                                    int sty1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + sunY1 * scene.ViewportScale) * invAmb) + 6, sty0, termH);
                                    if (stx1 > stx0 && sty1 > sty0)
                                        sunFilterScissorsBuf[sunFilterScissorCount++] = new PluginPixelRect(stx0, sty0, stx1 - stx0, sty1 - sty0);
                                }
                                long sunArea = 0;
                                for (int bi = 0; bi < sunFilterScissorCount; bi++)
                                    sunArea += (long)sunFilterScissorsBuf[bi].Width * sunFilterScissorsBuf[bi].Height;
                                if (sunFilterScissorCount > 0 && sunArea < (long)termW * termH * 78 / 100)
                                {
                                    inPlaceSunSlot = s;
                                    useSunScissor = true;
                                }
                                break;
                            }
                        }
                    }
                    if (aoPoolReady && !scene.HasBuildOverlay)
                    {
                        int bestAoSlot = -1;
                        long bestAoStamp = -1;
                        bool bestAoIsPan = false;
                        int bestAoDx = 0;
                        int bestAoDy = 0;
                        for (int s = 0; s < CacheSlots; s++)
                        {
                            if (!_view.AoSlots[s].Valid
                                || _view.AoSlots[s].AnimSeq != scene.AnimationSequence
                                || _view.AoSlots[s].DynSpriteSeq != scene.DynamicSpriteSequence)
                            {
                                continue;
                            }
                            if (_view.AoSlots[s].Key == nextAoStaticKey)
                            {
                                if (_view.AoSlots[s].HasPendingDirty)
                                {
                                    bestAoSlot = s;
                                    bestAoIsPan = false;
                                }
                                break;
                            }
                            var origin = _view.AoSlots[s].Key.ViewportOrigin;
                            if (_view.AoSlots[s].Key == (nextAoStaticKey with { ViewportOrigin = origin })
                                && _view.AoSlots[s].UseStamp > bestAoStamp
                                && TryPan(origin, out int dx, out int dy))
                            {
                                bestAoStamp = _view.AoSlots[s].UseStamp;
                                bestAoSlot = s;
                                bestAoIsPan = true;
                                bestAoDx = dx;
                                bestAoDy = dy;
                            }
                        }
                        if (bestAoSlot >= 0)
                        {
                            int remX0 = 0, remX1 = termW, remY0 = 0, remY1 = termH;
                            if (bestAoIsPan)
                            {
                                int borderHalo = (int)MathF.Ceiling(MathF.Max(16f, 36f * scene.ViewportScale / ambScale));
                                var scroll = scene.ViewportOrigin - _view.AoSlots[bestAoSlot].Key.ViewportOrigin;
                                if (scroll.Y > 0)
                                {
                                    int yh1 = Math.Min(termH, bestAoDy + borderHalo);
                                    if (yh1 > 0)
                                        aoFilterScissorsBuf[aoFilterScissorCount++] = new PluginPixelRect(0, 0, termW, yh1);
                                    remY0 = yh1;
                                }
                                else if (scroll.Y < 0)
                                {
                                    int yh0 = Math.Max(0, termH + bestAoDy - borderHalo);
                                    if (termH > yh0)
                                        aoFilterScissorsBuf[aoFilterScissorCount++] = new PluginPixelRect(0, yh0, termW, termH - yh0);
                                    remY1 = yh0;
                                }
                                if (remY1 > remY0)
                                {
                                    if (scroll.X > 0)
                                    {
                                        int xw = Math.Min(termW, bestAoDx + borderHalo);
                                        if (xw > 0)
                                            aoFilterScissorsBuf[aoFilterScissorCount++] = new PluginPixelRect(0, remY0, xw, remY1 - remY0);
                                        remX0 = xw;
                                    }
                                    else if (scroll.X < 0)
                                    {
                                        int rx0 = Math.Max(0, termW + bestAoDx - borderHalo);
                                        if (termW > rx0)
                                            aoFilterScissorsBuf[aoFilterScissorCount++] = new PluginPixelRect(rx0, remY0, termW - rx0, remY1 - remY0);
                                        remX1 = rx0;
                                    }
                                }
                            }
                            float invAmb = 1f / ambScale;
                            const float aoScenePad = AoReach + 4f;
                            if (remX1 > remX0 && remY1 > remY0)
                            {
                                for (int bi = 0; bi < _view.AoSlots[bestAoSlot].DirtyCount && aoFilterScissorCount < aoFilterScissorsBuf.Length; bi++)
                                {
                                    if ((_view.AoSlots[bestAoSlot].DirtyPrintMask & (1 << bi)) != 0)
                                        continue;
                                    Vector4 b = _view.AoSlots[bestAoSlot].GetDirty(bi);
                                    int ax0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.X + (b.X - aoScenePad) * scene.ViewportScale) * invAmb) - 4, remX0, remX1);
                                    int ay0 = Math.Clamp((int)MathF.Floor((scene.ViewportOrigin.Y + (b.Y - aoScenePad) * scene.ViewportScale) * invAmb) - 4, remY0, remY1);
                                    int ax1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.X + (b.Z + aoScenePad) * scene.ViewportScale) * invAmb) + 4, ax0, remX1);
                                    int ay1 = Math.Clamp((int)MathF.Ceiling((scene.ViewportOrigin.Y + (b.W + aoScenePad) * scene.ViewportScale) * invAmb) + 4, ay0, remY1);
                                    if (ax1 > ax0 && ay1 > ay0)
                                        aoFilterScissorsBuf[aoFilterScissorCount++] = new PluginPixelRect(ax0, ay0, ax1 - ax0, ay1 - ay0);
                                }
                            }
                            if (aoFilterScissorCount > 0)
                            {
                                long maxMergeWaste = (long)termW * termH / 64;
                                aoFilterScissorCount = MergeRects(aoFilterScissorsBuf[..aoFilterScissorCount], maxMergeWaste);
                                while (aoFilterScissorCount > 6)
                                {
                                    aoFilterScissorsBuf[aoFilterScissorCount - 2] = UnionRect(aoFilterScissorsBuf[aoFilterScissorCount - 2], aoFilterScissorsBuf[aoFilterScissorCount - 1]);
                                    aoFilterScissorCount--;
                                    aoFilterScissorCount = MergeRects(aoFilterScissorsBuf[..aoFilterScissorCount], maxMergeWaste);
                                }
                            }
                            long aoArea = 0;
                            for (int bi = 0; bi < aoFilterScissorCount; bi++)
                                aoArea += (long)aoFilterScissorsBuf[bi].Width * aoFilterScissorsBuf[bi].Height;
                            if (aoFilterScissorCount > 0 && aoArea < (long)termW * termH * 78 / 100)
                            {
                                if (bestAoIsPan)
                                {
                                    panAoDonor = bestAoSlot;
                                    panAoDx = bestAoDx;
                                    panAoDy = bestAoDy;
                                }
                                else
                                {
                                    inPlaceAoSlot = bestAoSlot;
                                }
                                useAoScissor = true;
                            }
                        }
                    }
                    term = termPool[_view.ActiveAmbSlot];
                }
            }
        }

        // Everything kept is still right except where the furniture stood or stands now, and where its shadows can fall.
        bool ReuseAroundFurniture(
            PluginFurnitureChange change,
            ReadOnlySpan<Vector4> lampsHere,
            float lowestCaster,
            Span<PluginPixelRect> lightArea,
            Span<PluginPixelRect> sunArea,
            Span<PluginPixelRect> aoArea,
            Span<PluginPixelRect> lampArea)
        {
            if (!lightCacheable || !hasHeightFrame || wasZooming || scene.IsZoomInterpolating || sharedLift.Id != 0
                || !StillFits(_view.AmbSlots[_view.ActiveAmbSlot], nextAmbientStaticKey)
                || (sunPoolReady && !StillFits(_view.SunSlots[_view.ActiveSunSlot], nextSunStaticKey))
                || (aoPoolReady && !StillFits(_view.AoSlots[_view.ActiveAoSlot], nextAoStaticKey)))
            {
                return false;
            }
            var placement = _view.AmbSlots[_view.ActiveAmbSlot].Placement;
            if (!scene.HasBuildOverlay && placement is not null)
                return false;
            if (keepsLamps)
            {
                for (int i = 0; i < CacheSlots; i++)
                {
                    if (StillFits(_view.LampSlots[i], nextLampStaticKey))
                        movedLampSlot = i;
                }
                if (movedLampSlot < 0)
                    return false;
            }

            Vector2 frame = new(scene.LotHeightFrame!.Value.X, scene.LotHeightFrame.Value.Y);
            const float bounceX = 3f * 64f;
            const float bounceY = 3f * 32f;
            bool ringLater = scene.HasBuildOverlay && bounceActive > 0.5f;
            Span<PluginPixelRect> ring = stackalloc PluginPixelRect[12];
            int ringCount = 0;
            Span<PluginPixelRect> lit = stackalloc PluginPixelRect[24];
            Span<PluginPixelRect> sunlit = stackalloc PluginPixelRect[12];
            Span<PluginPixelRect> ao = stackalloc PluginPixelRect[12];
            Span<PluginPixelRect> lamps = stackalloc PluginPixelRect[8 + MaxLamps];
            int litCount = 0, sunCount = 0, aoCount = 0, lampCount = 0;
            foreach (Vector4 box in change.SceneBoxes)
            {
                AddScene(ao, ref aoCount, box, AoReach + 4f, 4);
                AddScene(sunlit, ref sunCount, box, 18f, 6);
                AddScene(lamps, ref lampCount, box, 18f, 6);
                AddScene(lit, ref litCount, box, AoReach + 4f, 8);
            }
            foreach (var caster in change.Casters)
            {
                Vector4 body = Shadow(caster, 0f);
                var shaded = new PluginCasterChange(
                    new Vector3(caster.Floor.X, caster.Floor.Y, caster.Min.Z - 0.5f),
                    new Vector3(caster.Floor.Z, caster.Floor.W, MathF.Min(caster.Max.Z, caster.Min.Z + 0.5f)),
                    default);
                AddScene(lit, ref litCount, Shadow(shaded, 0f), 8f, 8);
                AddScene(ao, ref aoCount, body, AoReach + 4f, 4);
                Vector4 reached = body;
                if (shadowOut > 0.001f)
                {
                    float lowest = MathF.Min(MathF.Min(caster.Min.Z, scene.IndoorBaseAltitude), lowestCaster) - 1f - change.GroundSpread;
                    float far = MathF.Min(reach, MathF.Max(0f, caster.Max.Z - lowest) / MathF.Max(0.05f, sunTiles.Z));
                    reached = Union(body, Shadow(caster, far));
                    AddScene(sunlit, ref sunCount, reached, 24f, 6);
                }
                var bounced = new Vector4(reached.X - bounceX, reached.Y - bounceY, reached.Z + bounceX, reached.W + bounceY);
                if (ringLater)
                {
                    AddScene(lit, ref litCount, reached, 24f, 8);
                    AddScene(ring, ref ringCount, bounced, 0f, 8);
                }
                else
                {
                    AddScene(lit, ref litCount, bounced, 0f, 8);
                }
                if (lampGain > 0.001f)
                {
                    foreach (Vector4 lamp in lampsHere)
                    {
                        float radius = baseLampReach * (lamp.W < 0f ? 1.50f : 1.35f);
                        if (LampShadow(new Vector2(lamp.X, lamp.Y), radius, Grow(body, 20f)) is { } dark)
                        {
                            AddScene(lamps, ref lampCount, dark, 6f, 6);
                            lampCount = Fit(lamps[..lampCount], 6);
                        }
                    }
                }
            }
            lampCount = Fit(lamps[..lampCount], 6);
            foreach (var rect in lamps[..lampCount])
                AddRedraw(lit, ref litCount, rect.X - 2, rect.Y - 2, rect.X + rect.Width + 2, rect.Y + rect.Height + 2);
            if ((scene.PlacementOverlay ?? placement) is { } shown && (placement ?? scene.PlacementOverlay) is { } before && scene.PlacementOverlay != placement)
            {
                litCount += PlacementRects(lit[litCount..], before, shown, scene, termW, termH, scaleFactor, !ringLater && bounceActive > 0.5f);
                if (ringLater)
                    ringCount += PlacementRects(ring[ringCount..], before, shown, scene, termW, termH, scaleFactor, true);
                aoCount += PlacementRects(ao[aoCount..], before, shown, scene, termW, termH, scaleFactor, false);
            }

            litCount = Fit(lit[..litCount], 6);
            sunCount = Fit(sunlit[..sunCount], 6);
            aoCount = Fit(ao[..aoCount], 6);
            long area = 0;
            foreach (var rect in lit[..litCount])
                area += (long)rect.Width * rect.Height;
            bool wholeView = area >= (long)termW * termH * 78 / 100;
            if (litCount == 0)
                lit[litCount++] = new PluginPixelRect(0, 0, 1, 1);
            if (sunCount == 0)
                sunlit[sunCount++] = new PluginPixelRect(0, 0, 1, 1);
            if (aoCount == 0)
                ao[aoCount++] = new PluginPixelRect(0, 0, 1, 1);
            lit[..litCount].CopyTo(lightArea);
            sunlit[..sunCount].CopyTo(sunArea);
            ao[..aoCount].CopyTo(aoArea);
            lamps[..lampCount].CopyTo(lampArea);
            termScissorCount = wholeView ? 0 : litCount;
            sunFilterScissorCount = sunCount;
            aoFilterScissorCount = aoCount;
            movedLampCount = lampCount;
            if (!scene.HasBuildOverlay)
                _view.LateCount = 0;
            else if (ringCount > 0)
                _view.AddLate(ring[..ringCount], _view.ActiveAmbSlot, (long)termW * termH / 64);
            return true;

            bool StillFits(in CacheSlotState slot, StaticLightCacheKey next) =>
                slot.Valid && !slot.HasPendingDirty
                && slot.Key == (next with { SceneRevision = change.PreviousSceneRevision })
                && slot.AnimSeq == scene.PreviousAnimationSequence
                && slot.DynSpriteSeq == scene.PreviousDynamicSpriteSequence;

            static Vector4 Grow(Vector4 box, float by) => new(box.X - by, box.Y - by, box.Z + by, box.W + by);
            static Vector4 Union(Vector4 a, Vector4 b) =>
                new(MathF.Min(a.X, b.X), MathF.Min(a.Y, b.Y), MathF.Max(a.Z, b.Z), MathF.Max(a.W, b.W));

            void AddScene(Span<PluginPixelRect> rects, ref int count, Vector4 box, float pad, int texels)
            {
                Vector2 lo = (scene.ViewportOrigin + new Vector2(box.X - pad, box.Y - pad) * scene.ViewportScale) / ambScale;
                Vector2 hi = (scene.ViewportOrigin + new Vector2(box.Z + pad, box.W + pad) * scene.ViewportScale) / ambScale;
                AddRedraw(rects, ref count, (int)MathF.Floor(lo.X) - texels, (int)MathF.Floor(lo.Y) - texels, (int)MathF.Ceiling(hi.X) + texels, (int)MathF.Ceiling(hi.Y) + texels);
            }

            Vector4 Shadow(PluginCasterChange caster, float along)
            {
                Vector3 lo = caster.Min - new Vector3(sunTiles.X, sunTiles.Y, sunTiles.Z) * along;
                Vector3 hi = caster.Max - new Vector3(sunTiles.X, sunTiles.Y, sunTiles.Z) * along;
                return new Vector4(
                    frame.X + 32f * (lo.X - hi.Y),
                    frame.Y + 16f * (lo.X + lo.Y) - 40f * hi.Z,
                    frame.X + 32f * (hi.X - lo.Y),
                    frame.Y + 16f * (hi.X + hi.Y) - 40f * lo.Z);
            }

            int Fit(Span<PluginPixelRect> rects, int most) => FitRects(rects, most, (long)termW * termH / 64);
        }

        static Vector4? LampShadow(Vector2 lamp, float radius, Vector4 body)
        {
            Vector2 nearest = Vector2.Clamp(lamp, new Vector2(body.X, body.Y), new Vector2(body.Z, body.W));
            if (Vector2.DistanceSquared(nearest, lamp) >= radius * radius)
                return null;
            if (nearest == lamp)
                return new Vector4(lamp.X - radius, lamp.Y - radius, lamp.X + radius, lamp.Y + radius);

            Vector2 middle = Vector2.Normalize(new Vector2(body.X + body.Z, body.Y + body.W) * 0.5f - lamp);
            float left = 0f, right = 0f;
            Span<Vector2> corners = [new(body.X, body.Y), new(body.Z, body.Y), new(body.X, body.W), new(body.Z, body.W)];
            foreach (Vector2 corner in corners)
            {
                Vector2 to = corner - lamp;
                float angle = MathF.Atan2(middle.X * to.Y - middle.Y * to.X, Vector2.Dot(middle, to));
                left = MathF.Min(left, angle);
                right = MathF.Max(right, angle);
            }
            float heading = MathF.Atan2(middle.Y, middle.X);
            Vector2 lo = new(body.X, body.Y), hi = new(body.Z, body.W);
            const int steps = 16;
            for (int i = 0; i <= steps; i++)
            {
                (float sin, float cos) = MathF.SinCos(heading + left + (right - left) * i / steps);
                Vector2 edge = lamp + new Vector2(cos, sin) * (radius * 1.02f);
                lo = Vector2.Min(lo, edge);
                hi = Vector2.Max(hi, edge);
            }
            lo = Vector2.Max(lo, lamp - new Vector2(radius));
            hi = Vector2.Min(hi, lamp + new Vector2(radius));
            return hi.X > lo.X && hi.Y > lo.Y ? new Vector4(lo, hi.X, hi.Y) : null;
        }

        static void SetCasterCoverage(Span<Vector4> grid, PluginTextureHandle depth, ReadOnlySpan<Vector4> casters, Vector2 sweep = default, float pad = 4)
        {
            Span<uint> rows = MemoryMarshal.Cast<Vector4, uint>(grid);
            if (casters.IsEmpty)
            {
                rows.Fill(uint.MaxValue);
                return;
            }
            rows.Clear();
            // Four pixels cover stepSimCone2 gathers. Ambient contact probes reach six pixels before rounding.
            float sx = (float)CasterColumns / depth.Width, sy = (float)CasterRows / depth.Height;
            var expand = new Vector4(MathF.Min(sweep.X, 0), MathF.Min(sweep.Y, 0), MathF.Max(sweep.X, 0), MathF.Max(sweep.Y, 0));
            foreach (Vector4 caster in casters)
            {
                Vector4 box = caster + expand;
                int left = Math.Clamp((int)((box.X - pad) * sx), 0, CasterColumns - 1);
                int right = Math.Clamp((int)((box.Z + pad) * sx), 0, CasterColumns - 1);
                int top = Math.Clamp((int)((box.Y - pad) * sy), 0, CasterRows - 1);
                int bottom = Math.Clamp((int)((box.W + pad) * sy), 0, CasterRows - 1);
                for (int word = left >> 5; word <= right >> 5; word++)
                {
                    uint bits = uint.MaxValue;
                    if (word == (left >> 5)) bits &= uint.MaxValue << (left & 31);
                    if (word == (right >> 5)) bits &= uint.MaxValue >> (31 - (right & 31));
                    for (int y = top; y <= bottom; y++)
                        rows[y * 4 + word] |= bits;
                }
            }
        }

        static void SetLampCoverage(Span<Vector4> mask, ReadOnlySpan<Vector4> lamps, Vector4 view, Vector2 extent, float reach)
        {
            Span<uint> axes = MemoryMarshal.Cast<Vector4, uint>(mask);
            axes.Clear();
            var step = new Vector2(LampGridSize) / Vector2.Max(extent, Vector2.One);
            for (int i = 0; i < lamps.Length; i++)
            {
                Vector4 light = lamps[i];
                float radius = reach * (light.W < 0 ? 1.50f : 1.35f) * view.Z + 1f;
                var center = new Vector2(light.X * view.Z + view.X, light.Y * view.Z + view.Y);
                Vector2 lo = (center - new Vector2(radius)) * step;
                Vector2 hi = (center + new Vector2(radius)) * step;
                if (lo.X >= LampGridSize || lo.Y >= LampGridSize || hi.X < 0 || hi.Y < 0) continue;
                uint bit = 1u << (i & 31);
                int word = i >> 5;
                for (int x = Math.Max(0, (int)lo.X); x <= Math.Min(LampGridSize - 1, (int)hi.X); x++)
                    axes[x * 4 + word] |= bit;
                for (int y = Math.Max(0, (int)lo.Y); y <= Math.Min(LampGridSize - 1, (int)hi.Y); y++)
                    axes[y * 4 + word + 2] |= bit;
            }
        }

        if (zoomSource >= 0 && _view.ActiveAmbSlot != zoomSource && !skipAmbientCompute)
        {
            var source = _view.LightStates[zoomSource].Key;
            var sourceLight = render.GetOrCreateTarget(LightKeys[zoomSource], sceneColor.Width, sceneColor.Height, PluginTextureFormat.Float16Rgba, out bool sourceLost);
            var sourceTerm = render.GetOrCreateTarget(TermSlotKeys[zoomSource], source.Width, source.Height, PluginTextureFormat.ColorSrgb8, out bool sourceTermLost);
            if (!sourceLost && !sourceTermLost)
            {
                uniforms[ext + 7] = new Vector4(source.ViewportOrigin, source.ViewportScale, 0f);
                ReadOnlySpan<PluginTextureHandle> zoomInputs = [sourceLight, sourceTerm];
                render.DrawFullscreenPass(
                    Assets + "zoomLight.frag",
                    term,
                    PluginBlendMode.Opaque,
                    loadTarget: false,
                    zoomInputs,
                    MemoryMarshal.AsBytes(uniforms),
                    linearSamplerMask: 1u << 1);
                uniforms[ext + 7] = Vector4.Zero;
                if (scene.IsZoomInterpolating)
                {
                    zoomStrips = true;
                    useAmbientScissor = true;
                    termScissorCount = ZoomRects(termScissorsBuf, source, _view.ZoomStrip);
                    _view.ZoomStrip = (_view.ZoomStrip + 1) % ZoomStrips;
                    if (aoPoolReady)
                    {
                        termScissorsBuf[..termScissorCount].CopyTo(aoFilterScissorsBuf);
                        aoFilterScissorCount = termScissorCount;
                        useAoScissor = true;
                        inPlaceAoSlot = _view.ActiveAoSlot;
                        panAoDonor = -1;
                        _view.AoDepthSlot = -1;
                    }
                }
                else
                {
                    lightHeld = true;
                    _view.HeldKey = nextLampStaticKey;
                    _view.LampBand = 0;
                    _view.LampBandFrames = 0;
                    _view.AmbSlots[_view.ActiveAmbSlot].Valid = false;
                    _view.TermVersion[_view.ActiveAmbSlot] = ++_termWriteClock;
                }
            }
        }
        if (!lightHeld)
            _view.HeldKey = null;

        // One strip of the screen, plus whatever the last view did not show.
        int ZoomRects(Span<PluginPixelRect> rects, StaticLightCacheKey source, int strip)
        {
            float ratio = scene.ViewportScale / source.ViewportScale;
            Vector2 low = (scene.ViewportOrigin - source.ViewportOrigin * ratio) / scaleFactor;
            Vector2 high = low + scene.CanvasSize * ratio / scaleFactor;
            int x0 = Math.Clamp((int)MathF.Ceiling(low.X) + 2, 0, termW);
            int y0 = Math.Clamp((int)MathF.Ceiling(low.Y) + 2, 0, termH);
            int x1 = Math.Clamp((int)MathF.Floor(high.X) - 2, x0, termW);
            int y1 = Math.Clamp((int)MathF.Floor(high.Y) - 2, y0, termH);
            if (low.X <= 0f) x0 = 0;
            if (low.Y <= 0f) y0 = 0;
            if (high.X >= termW) x1 = termW;
            if (high.Y >= termH) y1 = termH;
            int count = 0;
            AddSpreadStrips(rects, ref count, x0, y0, x1, y1, strip, ZoomStrips);
            AddRedraw(rects, ref count, 0, 0, termW, y0);
            AddRedraw(rects, ref count, 0, y1, termW, termH);
            AddRedraw(rects, ref count, 0, y0, x0, y1);
            AddRedraw(rects, ref count, x1, y0, termW, y1);
            return count;
        }

        // Lamps stand still, so what walls and furniture leave of their light is kept, and a moving Sim only redraws the part it covers or leaves.
        (PluginTextureHandle Slots, PluginTextureHandle Shades, PluginTextureHandle Others) KeptLamps(ReadOnlySpan<byte> lampUniforms, ReadOnlySpan<PluginPixelRect> changed, ReadOnlySpan<PluginPixelRect> movedLamps)
        {
            Span<PluginTextureHandle> slots = stackalloc PluginTextureHandle[CacheSlots];
            Span<PluginTextureHandle> shades = stackalloc PluginTextureHandle[CacheSlots];
            Span<PluginTextureHandle> keys = stackalloc PluginTextureHandle[CacheSlots];
            Span<PluginTextureHandle> rests = stackalloc PluginTextureHandle[CacheSlots];
            bool hasRest = boundLamps > 4;
            int target = -1;
            int donor = -1;
            int dx = 0;
            int dy = 0;
            for (int i = 0; i < CacheSlots; i++)
            {
                slots[i] = render.GetOrCreateTarget(LampSlotKeys[i], termW, termH, PluginTextureFormat.Float16Rgba, out bool slotCreated);
                shades[i] = render.GetOrCreateTarget(LampShadeKeys[i], termW, termH, PluginTextureFormat.ColorSrgb8, out bool shadeCreated);
                keys[i] = render.GetOrCreateTarget(LampKeyKeys[i], termW, termH, PluginTextureFormat.ColorSrgb8, out bool keyCreated);
                bool restCreated = false;
                rests[i] = hasRest
                    ? render.GetOrCreateTarget(LampRestKeys[i], termW, termH, PluginTextureFormat.Float16Rgba, out restCreated)
                    : render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16);
                ref CacheSlotState state = ref _view.LampSlots[i];
                if (slotCreated || shadeCreated || keyCreated || restCreated)
                    state.Valid = false;
                if (!state.Valid || state.AnimSeq != scene.AnimationSequence || state.DynSpriteSeq != scene.DynamicSpriteSequence || state.PrintSeq != printDirtySeq)
                    continue;
                if (state.Key == nextLampStaticKey)
                {
                    target = i;
                }
                else if (!scene.HasBuildOverlay
                    && state.Key == (nextLampStaticKey with { ViewportOrigin = state.Key.ViewportOrigin })
                    && TryPan(state.Key.ViewportOrigin, out int panX, out int panY))
                {
                    donor = i;
                    dx = panX;
                    dy = panY;
                }
            }

            Span<PluginPixelRect> redraw = stackalloc PluginPixelRect[8];
            int count = 0;
            bool moved = furnitureMoved && movedLampSlot >= 0 && target < 0;
            if (moved)
                target = movedLampSlot;
            bool full = target < 0 && donor < 0;
            bool skipUnchanged = target >= 0 && !moved;
            if (full)
            {
                target = _view.LampSlots[0].Valid && (!_view.LampSlots[1].Valid || _view.LampSlots[0].UseStamp > _view.LampSlots[1].UseStamp) ? 1 : 0;
            }
            else if (moved)
            {
                full = !_view.LampSlots[target].Valid;
                skipUnchanged = false;
                movedLamps.CopyTo(redraw);
                count = full ? 0 : movedLamps.Length;
            }
            else if (scene.HasBuildOverlay)
            {
                full = changed.IsEmpty || changed.Length > redraw.Length;
                if (!full)
                {
                    changed.CopyTo(redraw);
                    count = changed.Length;
                }
            }
            else
            {
                CacheSlotState source = _view.LampSlots[target >= 0 ? target : donor];
                if (target < 0)
                {
                    target = 1 - donor;
                    render.CopyTextureShifted(slots[donor], slots[target], dx, dy);
                    render.CopyTextureShifted(shades[donor], shades[target], dx, dy);
                    render.CopyTextureShifted(keys[donor], keys[target], dx, dy);
                    if (hasRest)
                        render.CopyTextureShifted(rests[donor], rests[target], dx, dy);
                    int halo = (int)MathF.Ceiling(MathF.Max(16f, 36f * scene.ViewportScale / ambScale));
                    if (dy >= 0) AddRedraw(redraw, ref count, 0, 0, termW, dy + halo);
                    if (dy <= 0) AddRedraw(redraw, ref count, 0, termH + dy - halo, termW, termH);
                    if (dx >= 0) AddRedraw(redraw, ref count, 0, 0, dx + halo, termH);
                    if (dx <= 0) AddRedraw(redraw, ref count, termW + dx - halo, 0, termW, termH);
                }
                for (int i = 0; i < source.DirtyCount; i++)
                    AddBodyRedraw(redraw, ref count, source.GetDirty(i));
            }

            if (full || count > 0)
            {
                DrawKeptLamps(target, hasRest, skipUnchanged, lampUniforms, redraw[..count]);
            }
            _view.LampSlots[target] = new CacheSlotState
            {
                Valid = lightCacheable,
                Key = nextLampStaticKey,
                AnimSeq = scene.AnimationSequence,
                DynSpriteSeq = scene.DynamicSpriteSequence,
                PrintSeq = printDirtySeq,
                UseStamp = ++_cacheUseClock,
            };
            return (slots[target], shades[target], rests[target]);
        }

        void DrawKeptLamps(int target, bool hasRest, bool skipUnchanged, ReadOnlySpan<byte> lampUniforms, ReadOnlySpan<PluginPixelRect> scissors)
        {
            var slots = render.GetOrCreateTarget(LampSlotKeys[target], termW, termH, PluginTextureFormat.Float16Rgba, out _);
            var shades = render.GetOrCreateTarget(LampShadeKeys[target], termW, termH, PluginTextureFormat.ColorSrgb8, out _);
            var key = render.GetOrCreateTarget(LampKeyKeys[target], termW, termH, PluginTextureFormat.ColorSrgb8, out _);
            var rest = hasRest
                ? render.GetOrCreateTarget(LampRestKeys[target], termW, termH, PluginTextureFormat.Float16Rgba, out _)
                : render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16);
            ReadOnlySpan<PluginTextureHandle> keptInputs =
            [
                sceneDepth,
                groundDepth,
                render.AcquireSceneBuffer(SceneBufferKind.LotHeightMap),
                render.AcquireSceneBuffer(SceneBufferKind.IndoorArchitectureCells),
                render.AcquireSceneBuffer(SceneBufferKind.VoxelShadowColumns),
                liftMap,
                render.AcquireSceneBuffer(SceneBufferKind.OverheadMap),
                render.AcquireSceneBuffer(SceneBufferKind.WorldShadowDepth),
                render.AcquireSceneBuffer(SceneBufferKind.VoxelMap),
                simMask,
                render.AcquireSceneBuffer(SceneBufferKind.BuiltSurface),
                skipUnchanged ? key : render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16),
            ];
            render.DrawFullscreenPass(
                Assets + "lampStatic.frag",
                slots,
                PluginBlendMode.Opaque,
                loadTarget: !scissors.IsEmpty,
                keptInputs,
                lampUniforms,
                secondaryTarget: shades,
                linearSamplerMask: 1u << 9,
                scissors: scissors);
            if (hasRest)
            {
                ReadOnlySpan<PluginTextureHandle> restInputs = [.. keptInputs, slots];
                render.DrawFullscreenPass(
                    Assets + "lampRest.frag",
                    rest,
                    PluginBlendMode.Opaque,
                    loadTarget: !scissors.IsEmpty,
                    restInputs,
                    lampUniforms,
                    linearSamplerMask: 1u << 9,
                    scissors: scissors);
            }
            DrawSurfaceKey(key, lampUniforms, scissors);
        }

        void BuildLampBand(ReadOnlySpan<Vector4> bandUniforms, StaticLightCacheKey key, bool hasRest)
        {
            _view.LampBandFrames++;
            if (_view.LampBand == 0)
            {
                bool secondOlder = _view.LampSlots[0].UseStamp > _view.LampSlots[1].UseStamp;
                _view.LampBandSlot = !_view.LampSlots[0].Valid ? 0 : !_view.LampSlots[1].Valid || secondOlder ? 1 : 0;
                if (_view.LampSlots[_view.LampBandSlot].Valid && _view.LampSlots[_view.LampBandSlot].Key == nextLampStaticKey)
                    _view.LampBandSlot = 1 - _view.LampBandSlot;
            }
            int target = _view.LampBandSlot;
            bool created = false;
            foreach (var keys in new[] { LampSlotKeys, LampShadeKeys, LampKeyKeys, LampRestKeys })
            {
                if (keys == LampRestKeys && !hasRest)
                    continue;
                _ = render.GetOrCreateTarget(keys[target], termW, termH, KeptFormat(keys), out bool keyCreated);
                created |= keyCreated;
            }

            var partialKey = key with { UniformHash = ~key.UniformHash };
            ref CacheSlotState slot = ref _view.LampSlots[target];
            if (created || _view.LampBand == 0 || !slot.Valid || slot.Key != partialKey
                || slot.AnimSeq != scene.AnimationSequence || slot.DynSpriteSeq != scene.DynamicSpriteSequence || slot.PrintSeq != printDirtySeq)
            {
                _view.LampBand = 0;
                slot = new CacheSlotState
                {
                    Valid = true,
                    Key = partialKey,
                    AnimSeq = scene.AnimationSequence,
                    DynSpriteSeq = scene.DynamicSpriteSequence,
                    PrintSeq = printDirtySeq,
                };
            }
            Span<PluginPixelRect> strips = stackalloc PluginPixelRect[2];
            int count = 0;
            AddSpreadStrips(strips, ref count, 0, 0, termW, termH, _view.LampBand, LampBands);
            DrawKeptLamps(target, hasRest, false, MemoryMarshal.AsBytes(bandUniforms), strips[..count]);
            slot.UseStamp = ++_cacheUseClock;
            if (++_view.LampBand == LampBands)
                slot.Key = key;
        }

        void ExpandLampUniforms(ReadOnlySpan<Vector4> from, Span<Vector4> to, int count)
        {
            from.CopyTo(to);
            SetCasterCoverage(to.Slice(UniformVec4Count, CasterRows), render.AcquireSceneBuffer(SceneBufferKind.WorldShadowDepth), render.WorldShadowCasterBounds, pad: 8);
            SetLampCoverage(to[^LampGridSize..], from.Slice(12, count), from[0], scene.CanvasSize, baseLampReach);
        }

        void DrawSurfaceKey(PluginTextureHandle key, ReadOnlySpan<byte> keyUniforms, ReadOnlySpan<PluginPixelRect> scissors)
        {
            ReadOnlySpan<PluginTextureHandle> keyInputs = [sceneDepth, simMask, liftMap];
            render.DrawFullscreenPass(
                Assets + "surfaceKey.frag",
                key,
                PluginBlendMode.Opaque,
                loadTarget: !scissors.IsEmpty,
                keyInputs,
                keyUniforms,
                scissors: scissors);
        }

        // Two thin strips far apart cost about the same each frame, with the house usually in the middle.
        void AddSpreadStrips(Span<PluginPixelRect> rects, ref int count, int x0, int y0, int x1, int y1, int frame, int frames)
        {
            for (int part = frame; part < 2 * frames; part += frames)
                AddRedraw(rects, ref count, x0, y0 + (y1 - y0) * part / (2 * frames), x1, y0 + (y1 - y0) * (part + 1) / (2 * frames));
        }

        void AddRedraw(Span<PluginPixelRect> rects, ref int count, int x0, int y0, int x1, int y1)
        {
            x0 = Math.Clamp(x0, 0, termW);
            y0 = Math.Clamp(y0, 0, termH);
            x1 = Math.Clamp(x1, x0, termW);
            y1 = Math.Clamp(y1, y0, termH);
            if (x1 > x0 && y1 > y0)
                rects[count++] = new PluginPixelRect(x0, y0, x1 - x0, y1 - y0);
        }

        void AddBodyRedraw(Span<PluginPixelRect> rects, ref int count, Vector4 box)
        {
            Vector2 lo = (scene.ViewportOrigin + new Vector2(box.X - 18f, box.Y - 18f) * scene.ViewportScale) / ambScale;
            Vector2 hi = (scene.ViewportOrigin + new Vector2(box.Z + 18f, box.W + 18f) * scene.ViewportScale) / ambScale;
            AddRedraw(rects, ref count, (int)MathF.Floor(lo.X) - 6, (int)MathF.Floor(lo.Y) - 6, (int)MathF.Ceiling(hi.X) + 6, (int)MathF.Ceiling(hi.Y) + 6);
        }

        // The static map holds the sun past everything but the Sims, so a moving Sim only redraws the part it covers or leaves.
        void DrawSun(
            PluginTextureHandle staticSun,
            PluginTextureHandle surface,
            PluginTextureHandle key,
            PluginTextureHandle raw,
            PluginTextureHandle target,
            ReadOnlySpan<byte> sunUniforms,
            bool redrawStatic,
            bool skipUnchanged,
            ReadOnlySpan<PluginPixelRect> staticScissors,
            ReadOnlySpan<PluginPixelRect> rawScissors,
            ReadOnlySpan<PluginPixelRect> targetScissors)
        {
            ReadOnlySpan<PluginTextureHandle> sunInputs =
            [
                sceneDepth,
                groundDepth,
                render.AcquireSceneBuffer(SceneBufferKind.IndoorArchitectureCells),
                liftMap,
                render.AcquireSceneBuffer(SceneBufferKind.OverheadMap),
                render.AcquireSceneBuffer(SceneBufferKind.WorldShadowDepth),
                render.AcquireSceneBuffer(SceneBufferKind.VoxelMap),
                simMask,
                render.AcquireSceneBuffer(SceneBufferKind.WorldSceneryShadowDepth),
                render.AcquireSceneBuffer(SceneBufferKind.BuiltSurface),
                render.AcquireSceneBuffer(SceneBufferKind.WorldSceneryShadowCoverage),
                render.AcquireSceneBuffer(SceneBufferKind.VoxelShadowColumns),
                skipUnchanged ? key : render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16),
            ];
            Span<Vector4> rawUniforms = stackalloc Vector4[UniformVec4Count + CasterRows];
            MemoryMarshal.Cast<byte, Vector4>(sunUniforms).CopyTo(rawUniforms);
            var casters = render.WorldShadowCasterBounds;
            // The raw sun pass uses the lamp slots for its unswept mask (ambientUniforms.glsl).
            SetCasterCoverage(rawUniforms.Slice(12, CasterRows), sunInputs[5], casters);
            Vector4 sun = rawUniforms[7];
            var projected = new Vector2(32 * (sun.X - sun.Y), 16 * (sun.X + sun.Y) - 40 * sun.Z);
            var sweep = -projected * (rawUniforms[12 + MaxLamps + 1].Z * (sun.W + 0.2f));
            SetCasterCoverage(rawUniforms[UniformVec4Count..], sunInputs[5], casters, sweep);
            if (redrawStatic)
            {
                render.DrawFullscreenPass(
                    Assets + "sunShadow.frag",
                    staticSun,
                    PluginBlendMode.Opaque,
                    loadTarget: !staticScissors.IsEmpty,
                    sunInputs,
                    MemoryMarshal.AsBytes(rawUniforms),
                    secondaryTarget: surface,
                    linearSamplerMask: 1u << 7,
                    scissors: staticScissors);
                DrawSurfaceKey(key, sunUniforms, staticScissors);
            }

            ReadOnlySpan<PluginTextureHandle> simInputs = [staticSun, surface, sunInputs[5], render.AcquireSceneBuffer(SceneBufferKind.WorldShadowBackDepth), sunInputs[2]];
            render.DrawFullscreenPass(
                Assets + "sunSims.frag",
                raw,
                PluginBlendMode.Opaque,
                loadTarget: false,
                simInputs,
                MemoryMarshal.AsBytes(rawUniforms),
                scissors: rawScissors);

            ReadOnlySpan<PluginTextureHandle> sunFilterInputs = [raw, sceneDepth, groundDepth, liftMap, simMask];
            render.DrawFullscreenPass(
                Assets + "sunFilter.frag",
                target,
                PluginBlendMode.Opaque,
                loadTarget: !targetScissors.IsEmpty,
                sunFilterInputs,
                sunUniforms,
                linearSamplerMask: 1u << 0,
                scissors: targetScissors);
        }

        PluginTextureHandle sunShadowMap = render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16);
        if (!skipAmbientCompute)
        {
            if (scene.HasBuildOverlay && !placementChanged && !furnitureMoved)
                _view.InvalidateLighting();

            var heightMap = render.AcquireSceneBuffer(SceneBufferKind.LotHeightMap);
            var worldDepth = render.AcquireSceneBuffer(SceneBufferKind.WorldShadowDepth);
            var worldBackDepth = render.AcquireSceneBuffer(SceneBufferKind.WorldShadowBackDepth);
            var indoorMask = render.AcquireSceneBuffer(SceneBufferKind.IndoorArchitectureCells);
            var overheadMap = render.AcquireSceneBuffer(SceneBufferKind.OverheadMap);
            var voxelMap = render.AcquireSceneBuffer(SceneBufferKind.VoxelMap);
            var contactMap = render.AcquireSceneBuffer(voxelMap.Width > 1
                ? SceneBufferKind.VoxelShadowColumns : SceneBufferKind.LotFootHeightMap);
            var sceneryDepth = render.AcquireSceneBuffer(SceneBufferKind.WorldSceneryShadowDepth);
            var emptyColor = render.AcquireSceneBuffer(SceneBufferKind.EmptyTransparent);
            var builtSurface = render.AcquireSceneBuffer(SceneBufferKind.BuiltSurface);
            ReadOnlySpan<byte> uniformBytes = MemoryMarshal.AsBytes(uniforms);

            PluginTextureHandle bounceMap;
            if (bounceActive > 0.5f && scene.LotWidth > 0 && scene.LotHeight > 0)
            {
                int camTilesX = (scene.CameraOrientation & 1) == 0 ? scene.LotWidth : scene.LotHeight;
                int camTilesY = (scene.CameraOrientation & 1) == 0 ? scene.LotHeight : scene.LotWidth;
                int margin = scene.LotHeightFrame.HasValue ? (int)MathF.Round(scene.LotHeightFrame.Value.W) : 0;
                int bandH = camTilesY > 0 ? camTilesY + 2 * margin : indoorMask.Width;
                int stories = indoorMask.Width > 1 ? Math.Clamp(indoorMask.Height / Math.Max(1, 2 * bandH), 1, 16) : 1;
                int cols = Math.Min(stories, 4);
                int rows = Math.Max(1, (stories + 3) / 4);
                int sliceW = Math.Clamp(camTilesX * 4, 16, 512);
                int sliceH = Math.Clamp(camTilesY * 4, 16, 512);
                bounceMap = render.GetOrCreateTarget(BounceKeys[viewIndex], sliceW * cols, sliceH * rows, PluginTextureFormat.Float16Rgba, out bool bounceCreated);
                if (scene.HasBuildOverlay || bounceCreated || !_view.HasBounceCache || _view.BounceCacheKey != nextBounceKey)
                {
                    ReadOnlySpan<PluginTextureHandle> radianceInputs =
                    [
                        sceneDepth,
                        groundDepth,
                        heightMap,
                        indoorMask,
                        overheadMap,
                        voxelMap,
                        sceneColor,
                    ];
                    render.DrawFullscreenPass(
                        Assets + "radiance.frag",
                        bounceMap,
                        PluginBlendMode.Opaque,
                        loadTarget: false,
                        radianceInputs,
                        uniformBytes);
                    _view.BounceCacheKey = nextBounceKey;
                    _view.HasBounceCache = !scene.HasBuildOverlay;
                }
            }
            else
            {
                bounceMap = render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16);
            }

            bool needSunPass = shadowOut > 0.001f
                && hasHeightFrame
                && (scene.DebugViewMode == 0 || scene.DebugViewMode is 2 or 10 or 11 or 14);
            if (needSunPass)
            {
                int sunW = scene.DebugViewMode > 0 ? sceneColor.Width : termW;
                int sunH = scene.DebugViewMode > 0 ? sceneColor.Height : termH;
                var sunRawMap = render.GetOrCreateTarget("sunRaw0", sunW, sunH, PluginTextureFormat.Float16Rgba, out bool sunRawCreated);
                int exactSunSlot = -1;
                if (scene.DebugViewMode == 0 && (!scene.HasBuildOverlay || placementChanged) && sunPoolReady)
                {
                    for (int s = 0; s < CacheSlots; s++)
                    {
                        if (_view.SunSlots[s].Valid
                            && !_view.SunSlots[s].HasPendingDirty
                            && _view.SunSlots[s].Key == nextSunStaticKey
                            && _view.SunSlots[s].AnimSeq == scene.AnimationSequence
                            && _view.SunSlots[s].DynSpriteSeq == scene.DynamicSpriteSequence
                            && _view.SunSlots[s].PrintSeq == printDirtySeq)
                        {
                            exactSunSlot = s;
                            break;
                        }
                    }
                }

                if (exactSunSlot >= 0)
                {
                    _view.ActiveSunSlot = exactSunSlot;
                    _view.SunSlots[exactSunSlot].UseStamp = ++_cacheUseClock;
                    sunShadowMap = sunPool[exactSunSlot];
                }
                else
                {
                    bool sunScissored = useSunScissor && !sunRawCreated && scene.DebugViewMode == 0 && sunPoolReady;
                    bool pooledSun = scene.DebugViewMode == 0 && sunPoolReady;
                    bool panSun = sunScissored && panSunDonor >= 0;
                    if (sunScissored)
                    {
                        if (panSunDonor >= 0)
                        {
                            int sunDst = 1 - panSunDonor;
                            render.CopyTextureShifted(sunPool[panSunDonor], sunPool[sunDst], panSunDx, panSunDy);
                            foreach (var keys in new[] { SunStaticKeys, SunSurfaceKeys, SunKeyKeys })
                            {
                                render.CopyTextureShifted(
                                    render.GetOrCreateTarget(keys[panSunDonor], termW, termH, KeptFormat(keys), out _),
                                    render.GetOrCreateTarget(keys[sunDst], termW, termH, KeptFormat(keys), out _),
                                    panSunDx,
                                    panSunDy);
                            }
                            _view.ActiveSunSlot = sunDst;
                        }
                        else
                        {
                            _view.ActiveSunSlot = inPlaceSunSlot;
                        }
                        sunShadowMap = sunPool[_view.ActiveSunSlot];
                    }
                    else if (scene.DebugViewMode == 0 && sunPoolReady)
                    {
                        sunShadowMap = sunPool[_view.ActiveSunSlot];
                    }
                    else
                    {
                        sunShadowMap = render.GetOrCreateTarget("sunDebug", sunW, sunH, PluginTextureFormat.Float16Rgba, out _);
                    }

                    ReadOnlySpan<PluginPixelRect> sunScissors = sunScissored ? sunFilterScissorsBuf[..sunFilterScissorCount] : default;
                    Span<PluginPixelRect> sunRawScissorsBuf = stackalloc PluginPixelRect[8];
                    int sunRawCount = 0;
                    if (sunScissored)
                    {
                        const int pad = SunFilterPad;
                        for (int i = 0; i < sunFilterScissorCount && sunRawCount < sunRawScissorsBuf.Length; i++)
                        {
                            var r = sunFilterScissorsBuf[i];
                            int rx0 = Math.Max(0, r.X - pad);
                            int ry0 = Math.Max(0, r.Y - pad);
                            int rx1 = Math.Min(sunW, r.X + r.Width + pad);
                            int ry1 = Math.Min(sunH, r.Y + r.Height + pad);
                            if (sunRawCount > 0 && sunRawScissorsBuf[0].X == 0 && sunRawScissorsBuf[0].Width == sunW)
                            {
                                if (sunRawScissorsBuf[0].Y == 0)
                                    ry0 = Math.Max(ry0, sunRawScissorsBuf[0].Height);
                                else if (sunRawScissorsBuf[0].Y + sunRawScissorsBuf[0].Height == sunH)
                                    ry1 = Math.Min(ry1, sunRawScissorsBuf[0].Y);
                            }
                            if (rx1 > rx0 && ry1 > ry0)
                                sunRawScissorsBuf[sunRawCount++] = new PluginPixelRect(rx0, ry0, rx1 - rx0, ry1 - ry0);
                        }
                    }
                    Span<PluginPixelRect> sunStaticScissorsBuf = stackalloc PluginPixelRect[8];
                    int sunStaticCount = 0;
                    if (panSun || (sunScissored && furnitureMoved))
                    {
                        sunRawScissorsBuf[..sunRawCount].CopyTo(sunStaticScissorsBuf);
                        sunStaticCount = sunRawCount;
                    }
                    else if (sunScissored)
                    {
                        ref var slot = ref _view.SunSlots[inPlaceSunSlot];
                        for (int i = 0; i < slot.DirtyCount; i++)
                        {
                            AddBodyRedraw(sunStaticScissorsBuf, ref sunStaticCount, slot.GetDirty(i));
                        }
                    }
                    DrawSun(
                        render.GetOrCreateTarget(pooledSun ? SunStaticKeys[_view.ActiveSunSlot] : "sunStaticDebug", sunW, sunH, PluginTextureFormat.ColorSrgb8, out _),
                        render.GetOrCreateTarget(pooledSun ? SunSurfaceKeys[_view.ActiveSunSlot] : "sunSurfaceDebug", sunW, sunH, PluginTextureFormat.Float16Rgba, out _),
                        render.GetOrCreateTarget(pooledSun ? SunKeyKeys[_view.ActiveSunSlot] : "sunKeyDebug", sunW, sunH, PluginTextureFormat.ColorSrgb8, out _),
                        sunRawMap,
                        sunShadowMap,
                        uniformBytes,
                        !sunScissored || sunStaticCount > 0,
                        sunScissored && !panSun && !scene.HasBuildOverlay && !furnitureMoved,
                        sunStaticScissorsBuf[..sunStaticCount],
                        sunScissored ? sunRawScissorsBuf[..sunRawCount] : default,
                        sunScissors);
                    if (scene.DebugViewMode == 0 && lightCacheable && sunPoolReady)
                    {
                        _view.SunSlots[_view.ActiveSunSlot] = new CacheSlotState
                        {
                            Valid = true,
                            Key = nextSunStaticKey,
                            AnimSeq = scene.AnimationSequence,
                            DynSpriteSeq = scene.DynamicSpriteSequence,
                            PrintSeq = printDirtySeq,
                            UseStamp = ++_cacheUseClock,
                        };
                    }
                }
            }
            else
            {
                sunShadowMap = render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16);
            }

            bool needObjectAo = aoOn
                && !lightHeld
                && hasHeightFrame
                && (scene.DebugViewMode == 0 || scene.DebugViewMode == 1);
            PluginTextureHandle objectAoMap;
            if (needObjectAo)
            {
                int aoW = scene.DebugViewMode > 0 ? sceneColor.Width : termW;
                int aoH = scene.DebugViewMode > 0 ? sceneColor.Height : termH;
                var aoRawMap = render.GetOrCreateTarget("objAoRaw0", aoW, aoH, PluginTextureFormat.MaskR8, out bool aoRawCreated);
                int exactAoSlot = -1;
                if (scene.DebugViewMode == 0 && (!scene.HasBuildOverlay || lateLightOnly) && aoPoolReady)
                {
                    for (int s = 0; s < CacheSlots; s++)
                    {
                        if (_view.AoSlots[s].Valid
                            && !_view.AoSlots[s].HasPendingDirty
                            && _view.AoSlots[s].Key == nextAoStaticKey
                            && _view.AoSlots[s].AnimSeq == scene.AnimationSequence
                            && _view.AoSlots[s].DynSpriteSeq == scene.DynamicSpriteSequence)
                        {
                            exactAoSlot = s;
                            break;
                        }
                    }
                }

                if (exactAoSlot >= 0)
                {
                    _view.ActiveAoSlot = exactAoSlot;
                    _view.AoSlots[exactAoSlot].UseStamp = ++_cacheUseClock;
                    objectAoMap = aoPool[exactAoSlot];
                }
                else
                {
                    bool aoScissored = useAoScissor && !aoRawCreated && scene.DebugViewMode == 0 && aoPoolReady;
                    if (aoScissored)
                    {
                        if (panAoDonor >= 0)
                        {
                            int aoDst = 1 - panAoDonor;
                            render.CopyTextureShifted(aoPool[panAoDonor], aoPool[aoDst], panAoDx, panAoDy);
                            _view.ActiveAoSlot = aoDst;
                        }
                        else
                        {
                            _view.ActiveAoSlot = inPlaceAoSlot;
                        }
                        objectAoMap = aoPool[_view.ActiveAoSlot];
                    }
                    else if (scene.DebugViewMode == 0 && aoPoolReady)
                    {
                        objectAoMap = aoPool[_view.ActiveAoSlot];
                    }
                    else
                    {
                        objectAoMap = render.GetOrCreateTarget("objAo0", aoW, aoH, PluginTextureFormat.MaskR8, out _);
                    }

                    ReadOnlySpan<PluginPixelRect> aoScissors = aoScissored ? aoFilterScissorsBuf[..aoFilterScissorCount] : default;
                    Span<PluginPixelRect> aoRawScissorsBuf = stackalloc PluginPixelRect[8];
                    int aoRawCount = 0;
                    if (aoScissored)
                    {
                        int rawPad = Math.Max(8, (int)MathF.Ceiling(3.4f * MathF.Max(1f, scene.ViewportScale / ambScale)) + 2);
                        for (int i = 0; i < aoFilterScissorCount && aoRawCount < aoRawScissorsBuf.Length; i++)
                        {
                            var r = aoFilterScissorsBuf[i];
                            int rx0 = Math.Max(0, r.X - rawPad);
                            int ry0 = Math.Max(0, r.Y - rawPad);
                            int rx1 = Math.Min(aoW, r.X + r.Width + rawPad);
                            int ry1 = Math.Min(aoH, r.Y + r.Height + rawPad);
                            if (aoRawCount > 0 && aoRawScissorsBuf[0].X == 0 && aoRawScissorsBuf[0].Width == aoW)
                            {
                                if (aoRawScissorsBuf[0].Y == 0)
                                    ry0 = Math.Max(ry0, aoRawScissorsBuf[0].Height);
                                else if (aoRawScissorsBuf[0].Y + aoRawScissorsBuf[0].Height == aoH)
                                    ry1 = Math.Min(ry1, aoRawScissorsBuf[0].Y);
                            }
                            if (rx1 > rx0 && ry1 > ry0)
                                aoRawScissorsBuf[aoRawCount++] = new PluginPixelRect(rx0, ry0, rx1 - rx0, ry1 - ry0);
                        }
                    }

                    var aoDepthMap = render.GetOrCreateTarget("objAoDepth0", sceneColor.Width, sceneColor.Height, PluginTextureFormat.Float16Rgba, out bool aoDepthCreated);
                    bool aoInPlace = aoScissored && panAoDonor < 0;
                    bool aoDepthKept = aoInPlace && !aoDepthCreated && _view.AoDepthSlot == inPlaceAoSlot;
                    Span<PluginPixelRect> aoDepthScissorsBuf = stackalloc PluginPixelRect[8];
                    int aoDepthCount = 0;
                    if (aoDepthKept && !placementChanged)
                    {
                        int inset = (int)MathF.Floor(AoReach * scene.ViewportScale);
                        for (int i = 0; i < aoScissors.Length; i++)
                        {
                            var r = aoScissors[i];
                            int x0 = r.X == 0 ? 0 : r.X * scaleFactor + inset;
                            int y0 = r.Y == 0 ? 0 : r.Y * scaleFactor + inset;
                            int x1 = r.X + r.Width >= aoW ? sceneColor.Width : (r.X + r.Width) * scaleFactor - inset;
                            int y1 = r.Y + r.Height >= aoH ? sceneColor.Height : (r.Y + r.Height) * scaleFactor - inset;
                            if (x1 > x0 && y1 > y0)
                                aoDepthScissorsBuf[aoDepthCount++] = new PluginPixelRect(x0, y0, x1 - x0, y1 - y0);
                        }
                    }
                    else if (!aoInPlace || zoomStrips)
                    {
                        int aoDepthPad = (int)MathF.Ceiling(AoReach * scene.ViewportScale) + 2 * scaleFactor + 2;
                        for (int i = 0; i < aoRawCount; i++)
                        {
                            var r = aoRawScissorsBuf[i];
                            int x0 = Math.Clamp(r.X * scaleFactor - aoDepthPad, 0, sceneColor.Width);
                            int y0 = Math.Clamp(r.Y * scaleFactor - aoDepthPad, 0, sceneColor.Height);
                            int x1 = Math.Clamp((r.X + r.Width) * scaleFactor + aoDepthPad, x0, sceneColor.Width);
                            int y1 = Math.Clamp((r.Y + r.Height) * scaleFactor + aoDepthPad, y0, sceneColor.Height);
                            aoDepthScissorsBuf[i] = new PluginPixelRect(x0, y0, x1 - x0, y1 - y0);
                        }
                        aoDepthCount = MergeRects(aoDepthScissorsBuf[..aoRawCount], (long)sceneColor.Width * sceneColor.Height / 64);
                    }
                    if (!aoDepthKept || aoDepthCount > 0)
                    {
                        ReadOnlySpan<PluginTextureHandle> aoDepthInputs = [sceneDepth, groundDepth];
                        render.DrawFullscreenPass(
                            Assets + "objectAoDepth.frag",
                            aoDepthMap,
                            PluginBlendMode.Opaque,
                            loadTarget: aoDepthKept,
                            aoDepthInputs,
                            uniformBytes,
                            scissors: aoDepthScissorsBuf[..aoDepthCount]);
                    }
                    _view.AoDepthSlot = -1;

                    ReadOnlySpan<PluginTextureHandle> aoRawInputs = [aoDepthMap, liftMap, simMask];
                    render.DrawFullscreenPass(
                        Assets + "objectAo.frag",
                        aoRawMap,
                        PluginBlendMode.Opaque,
                        loadTarget: false,
                        aoRawInputs,
                        uniformBytes,
                        linearSamplerMask: 1u << 2,
                        scissors: aoScissored ? aoRawScissorsBuf[..aoRawCount] : default);

                    ReadOnlySpan<PluginTextureHandle> aoFilterInputs = [aoRawMap, aoDepthMap, sceneColor];
                    render.DrawFullscreenPass(
                        Assets + "objectAoFilter.frag",
                        objectAoMap,
                        PluginBlendMode.Opaque,
                        loadTarget: aoScissored,
                        aoFilterInputs,
                        uniformBytes,
                        linearSamplerMask: 1u << 0,
                        scissors: aoScissors);

                    if (scene.DebugViewMode == 0 && lightCacheable && aoPoolReady)
                    {
                        _view.AoDepthSlot = !zoomStrips && (aoInPlace || !aoScissored) ? _view.ActiveAoSlot : -1;
                        _view.AoSlots[_view.ActiveAoSlot] = new CacheSlotState
                        {
                            Valid = !zoomStrips,
                            Key = nextAoStaticKey,
                            AnimSeq = scene.AnimationSequence,
                            DynSpriteSeq = scene.DynamicSpriteSequence,
                            PrintSeq = 0,
                            UseStamp = ++_cacheUseClock,
                        };
                    }
                }
            }
            else
            {
                objectAoMap = render.AcquireSceneBuffer(SceneBufferKind.EmptyIndoorMask);
            }

            if (!lightHeld)
            {
                ReadOnlySpan<PluginPixelRect> ambScissors = useAmbientScissor && scene.DebugViewMode == 0
                    ? termScissorsBuf[..termScissorCount]
                    : default;
                if (ambScissors.IsEmpty)
                    _view.LateCount = 0;
                PluginTextureHandle albedoInput = scene.DebugViewMode == 0 ? sceneColor : emptyColor;
                bool debugLighting = scene.DebugViewMode != 0 || !hasHeightFrame;
                PluginTextureHandle surfaceInput = pavingMargin > 0 ? render.AcquireSceneBuffer(SceneBufferKind.SurroundingsSurfaceMask) : liftMap;
                string ambientShader = Assets + (debugLighting ? "ambientDebug.frag" : "ambient.frag");
                Span<Vector4> ambientUniforms = stackalloc Vector4[UniformVec4Count + CasterRows + LampGridSize];
                ExpandLampUniforms(uniforms, ambientUniforms, boundLamps);
                PluginTextureHandle lampLight = objectAoMap;
                PluginTextureHandle layerMap = albedoInput;
                if (!debugLighting)
                {
                    var kept = keepsLamps ? KeptLamps(MemoryMarshal.AsBytes(ambientUniforms), ambScissors, movedLampRects[..movedLampCount]) : default;
                    lampLight = render.GetOrCreateTarget("sunRaw0", termW, termH, PluginTextureFormat.Float16Rgba, out _);
                    layerMap = render.GetOrCreateTarget("lampLayers", termW, termH, PluginTextureFormat.Float16Rgba, out _);
                    ReadOnlySpan<PluginTextureHandle> lampInputs = keepsLamps
                        ?
                        [
                            sceneDepth, groundDepth, heightMap, indoorMask, kept.Others, surfaceInput, overheadMap, worldDepth,
                            worldBackDepth, voxelMap, simMask, kept.Slots, kept.Shades, albedoInput, objectAoMap, builtSurface,
                        ]
                        :
                        [
                            sceneDepth, groundDepth, heightMap, indoorMask, contactMap, surfaceInput, overheadMap, worldDepth,
                            worldBackDepth, voxelMap, simMask, albedoInput, objectAoMap, builtSurface,
                        ];
                    render.DrawFullscreenPass(
                        Assets + (keepsLamps ? "lampLight.frag" : "lampLightLive.frag"),
                        lampLight,
                        PluginBlendMode.Opaque,
                        loadTarget: false,
                        lampInputs,
                        MemoryMarshal.AsBytes(ambientUniforms),
                        secondaryTarget: layerMap,
                        linearSamplerMask: 1u << 10,
                        scissors: ambScissors);
                }
                ReadOnlySpan<PluginTextureHandle> ambientInputs =
                [
                    sceneDepth,
                    groundDepth,
                    heightMap,
                    indoorMask,
                    contactMap,
                    surfaceInput,
                    overheadMap,
                    worldDepth,
                    worldBackDepth,
                    voxelMap,
                    simMask,
                    layerMap,
                    bounceMap,
                    sunShadowMap,
                    lampLight,
                    builtSurface,
                ];
                render.DrawFullscreenPass(
                    ambientShader,
                    term,
                    PluginBlendMode.Opaque,
                    loadTarget: (scene.DebugViewMode > 1) || !ambScissors.IsEmpty,
                    ambientInputs,
                    MemoryMarshal.AsBytes(ambientUniforms),
                    linearSamplerMask: (1u << 10) | (1u << 12) | (1u << 13),
                    scissors: ambScissors);
                _view.TermVersion[_view.ActiveAmbSlot] = ++_termWriteClock;

                if (scene.DebugViewMode == 0 && lightCacheable)
                {
                    _view.AmbSlots[_view.ActiveAmbSlot] = new CacheSlotState
                    {
                        Valid = !zoomStrips,
                        Key = nextAmbientStaticKey,
                        Placement = scene.PlacementOverlay,
                        AnimSeq = scene.AnimationSequence,
                        DynSpriteSeq = scene.DynamicSpriteSequence,
                        PrintSeq = printDirtySeq,
                        UseStamp = ++_cacheUseClock,
                    };
                }
                else if (scene.DebugViewMode == 0)
                {
                    _view.AmbSlots[_view.ActiveAmbSlot].Valid = false;
                }
            }
        }

        if ((lightHeld || _view.NextLamps is not null) && _view.LampBandsPending)
        {
            Span<Vector4> bandUniforms = stackalloc Vector4[UniformVec4Count + CasterRows + LampGridSize];
            uniforms.CopyTo(scratchUniforms);
            var bandLamps = _view.NextLamps ?? scene.Lights;
            FillLamps(scratchUniforms.Slice(12, MaxLamps), bandLamps);
            scratchUniforms[4].X = bandLamps.Count;
            int bandCount = Math.Min(bandLamps.Count, MaxLamps);
            ExpandLampUniforms(scratchUniforms, bandUniforms, bandCount);
            if (lightHeld || keepsLamps || boundLamps == 0)
                BuildLampBand(bandUniforms, LampKey(scratchUniforms), bandCount > 4);
        }

        if (_view.NextMinutes >= 0 && _view.NextSunBand < SunBands && !activelyPanning && !boltShadows)
        {
            Vector3 nextInLot = SkyBody(_view.NextMinutes / 60f, out float nextShadow, out _);
            if (nextShadow <= 0.001f)
            {
                _view.NextSunBand = SunBands;
            }
            else
            {
                var (nextSun, nextTiles, nextReach) = SunVectors(nextInLot);
                sunUniformSlice[1].X = 1f;
                sunUniformSlice[2] = new Vector4(nextSun, nextReach);
                sunUniformSlice[5] = new Vector4(nextTiles, nextReach);
                ulong nextHash = HashVectors(sunUniformSlice);
                var partialKey = nextSunStaticKey with { UniformHash = ~nextHash };

                int spare = 1 - _view.ActiveSunSlot;
                var nextMap = render.GetOrCreateTarget(SunSlotKeys[spare], termW, termH, PluginTextureFormat.Float16Rgba, out bool nextCreated);
                var nextRaw = render.GetOrCreateTarget("sunRaw0", termW, termH, PluginTextureFormat.Float16Rgba, out _);
                var nextStatic = render.GetOrCreateTarget(SunStaticKeys[spare], termW, termH, PluginTextureFormat.ColorSrgb8, out bool nextStaticCreated);
                var nextSurface = render.GetOrCreateTarget(SunSurfaceKeys[spare], termW, termH, PluginTextureFormat.Float16Rgba, out bool nextSurfaceCreated);
                var nextKey = render.GetOrCreateTarget(SunKeyKeys[spare], termW, termH, PluginTextureFormat.ColorSrgb8, out bool nextKeyCreated);
                ref CacheSlotState slot = ref _view.SunSlots[spare];
                if (nextCreated || nextStaticCreated || nextSurfaceCreated || nextKeyCreated
                    || _view.NextSunBand == 0
                    || !slot.Valid
                    || slot.Key != partialKey
                    || slot.AnimSeq != scene.AnimationSequence
                    || slot.DynSpriteSeq != scene.DynamicSpriteSequence
                    || slot.PrintSeq != printDirtySeq)
                {
                    _view.NextSunBand = 0;
                    slot = new CacheSlotState
                    {
                        Valid = true,
                        Key = partialKey,
                        AnimSeq = scene.AnimationSequence,
                        DynSpriteSeq = scene.DynamicSpriteSequence,
                        PrintSeq = printDirtySeq,
                    };
                }

                int y0 = termH * _view.NextSunBand / SunBands;
                int y1 = termH * (_view.NextSunBand + 1) / SunBands;
                int rawY0 = Math.Max(0, y0 - SunFilterPad);
                int rawY1 = Math.Min(termH, y1 + SunFilterPad);
                uniforms.CopyTo(scratchUniforms);
                scratchUniforms[1].Z = nextShadow;
                scratchUniforms[2] = sunUniformSlice[2];
                scratchUniforms[7] = sunUniformSlice[5];
                DrawSun(
                    nextStatic,
                    nextSurface,
                    nextKey,
                    nextRaw,
                    nextMap,
                    MemoryMarshal.AsBytes(scratchUniforms),
                    true,
                    false,
                    [new PluginPixelRect(0, rawY0, termW, rawY1 - rawY0)],
                    [new PluginPixelRect(0, rawY0, termW, rawY1 - rawY0)],
                    [new PluginPixelRect(0, y0, termW, y1 - y0)]);
                slot.UseStamp = ++_cacheUseClock;
                if (++_view.NextSunBand == SunBands)
                    slot.Key = nextSunStaticKey with { UniformHash = nextHash };
            }
        }

        if (scene.DebugViewMode != 0)
        {
            if (scene.DebugViewMode == 1)
            {
                ReadOnlySpan<PluginTextureHandle> aaInputs = [term];
                render.DrawFullscreenPass(
                    Assets + "aoDebugAa.frag",
                    sceneColor,
                    PluginBlendMode.Opaque,
                    loadTarget: false,
                    aaInputs,
                    MemoryMarshal.AsBytes(uniforms));
            }
            return;
        }

        render.ShareTexture("lighting.term", term);

        int lightW = sceneColor.Width;
        int lightH = sceneColor.Height;
        var lightMap = render.GetOrCreateTarget(LightKeys[_view.ActiveAmbSlot], lightW, lightH, PluginTextureFormat.Float16Rgba, out bool lightCreated);
        int sourceSlot = lightDonor >= 0 ? lightDonor : _view.ActiveAmbSlot;
        var sourceMap = lightMap;
        bool sourceCreated = lightCreated;
        if (sourceSlot != _view.ActiveAmbSlot)
            sourceMap = render.GetOrCreateTarget(LightKeys[sourceSlot], lightW, lightH, PluginTextureFormat.Float16Rgba, out sourceCreated);

        ref var sourceState = ref _view.LightStates[sourceSlot];
        bool lightCurrent = false;
        Span<PluginPixelRect> lightRects = stackalloc PluginPixelRect[12];
        int lightRectCount = 0;
        if (lightHeld && zoomSource < 0 && !sourceCreated)
        {
            lightCurrent = true;
        }
        else if (lightCacheable && sourceState.Valid && !sourceCreated)
        {
            if (skipAmbientCompute)
            {
                lightCurrent = _view.LightVersions[sourceSlot] == _view.TermVersion[_view.ActiveAmbSlot]
                    && sourceState.Key == nextAmbientStaticKey
                    && sourceState.AnimSeq == scene.AnimationSequence
                    && sourceState.DynSpriteSeq == scene.DynamicSpriteSequence
                    && sourceState.PrintSeq == printDirtySeq;
            }
            else if (lightDonor >= 0
                && _view.LightVersions[sourceSlot] == lightDonorVersion
                && sourceState.Key == lightDonorState.Key
                && sourceState.AnimSeq == lightDonorState.AnimSeq
                && sourceState.DynSpriteSeq == lightDonorState.DynSpriteSeq
                && sourceState.PrintSeq == lightDonorState.PrintSeq)
            {
                int margin = 5 * scaleFactor + 2 * (int)MathF.Ceiling(1.15f * MathF.Max(scene.ViewportScale, 1f)) + 8;
                if (lightPanDx != 0 || lightPanDy != 0)
                {
                    render.CopyTextureShifted(sourceMap, lightMap, lightPanDx, lightPanDy);
                    int band = Math.Min(margin, Math.Min(lightW, lightH) / 2);
                    lightRects[lightRectCount++] = new PluginPixelRect(0, 0, lightW, band);
                    lightRects[lightRectCount++] = new PluginPixelRect(0, lightH - band, lightW, band);
                    lightRects[lightRectCount++] = new PluginPixelRect(0, band, band, lightH - 2 * band);
                    lightRects[lightRectCount++] = new PluginPixelRect(lightW - band, band, band, lightH - 2 * band);
                }
                for (int i = 0; i < termScissorCount && lightRectCount < lightRects.Length; i++)
                {
                    var r = termScissorsBuf[i];
                    int x0 = Math.Clamp(r.X * scaleFactor - margin, 0, lightW);
                    int y0 = Math.Clamp(r.Y * scaleFactor - margin, 0, lightH);
                    int x1 = Math.Clamp((r.X + r.Width) * scaleFactor + margin, x0, lightW);
                    int y1 = Math.Clamp((r.Y + r.Height) * scaleFactor + margin, y0, lightH);
                    if (x1 > x0 && y1 > y0)
                        lightRects[lightRectCount++] = new PluginPixelRect(x0, y0, x1 - x0, y1 - y0);
                }
                long maxMergeWaste = (long)lightW * lightH / 64;
                lightRectCount = MergeRects(lightRects[..lightRectCount], maxMergeWaste);
                while (lightRectCount > 8)
                {
                    lightRects[lightRectCount - 2] = UnionRect(lightRects[lightRectCount - 2], lightRects[lightRectCount - 1]);
                    lightRectCount--;
                    lightRectCount = MergeRects(lightRects[..lightRectCount], maxMergeWaste);
                }
                long lightArea = 0;
                for (int i = 0; i < lightRectCount; i++)
                    lightArea += (long)lightRects[i].Width * lightRects[i].Height;
                if (lightRectCount == 0)
                    lightCurrent = true;
                else if (lightArea >= (long)lightW * lightH * 78 / 100)
                    lightRectCount = 0;
            }
        }

        if (!lightCurrent)
        {
            var previousLight = render.AcquireSceneBuffer(SceneBufferKind.EmptyFloat16);
            if (zoomSource >= 0 && zoomSource != _view.ActiveAmbSlot && lightDonor < 0 && !lightHeld)
            {
                previousLight = render.GetOrCreateTarget(LightKeys[zoomSource], lightW, lightH, PluginTextureFormat.Float16Rgba, out bool created);
                if (!created)
                {
                    var previousView = _view.LightStates[zoomSource].Key;
                    uniforms[ext + 7] = new Vector4(previousView.ViewportOrigin, previousView.ViewportScale, 0f);
                }
            }
            ReadOnlySpan<PluginTextureHandle> resolveInputs = [term, sceneDepth, groundDepth, liftMap, simMask, previousLight,
                render.AcquireSceneBuffer(SceneBufferKind.BuiltSurface)];
            render.DrawFullscreenPass(
                Assets + "ambientBlur.frag",
                lightMap,
                PluginBlendMode.Opaque,
                loadTarget: lightRectCount > 0,
                resolveInputs,
                MemoryMarshal.AsBytes(uniforms),
                linearSamplerMask: 1u << 5,
                scissors: lightRects[..lightRectCount]);
        }
        render.ShareTexture("lighting.resolved", lightMap);
        _view.LightVersions[_view.ActiveAmbSlot] = _view.TermVersion[_view.ActiveAmbSlot];
        _view.LightStates[_view.ActiveAmbSlot] = new CacheSlotState
        {
            Valid = lightCacheable,
            Key = nextAmbientStaticKey,
            AnimSeq = scene.AnimationSequence,
            DynSpriteSeq = scene.DynamicSpriteSequence,
            PrintSeq = printDirtySeq,
        };

        var sceneColorCopy = render.GetOrCreateTarget("sceneColorCopy", sceneColor.Width, sceneColor.Height, PluginTextureFormat.ColorSrgb8, out bool copyCreated);
        float headlights = cycleOn && scene.Vehicles.Count > 0
            ? 1f - Smooth(hour - rise + 0.25f) * Smooth(set - hour + 0.25f)
            : 0f;
        SceneCopyKey? copyKey = lightCacheable && headlights <= 0f && !hasFireLight && !scene.IsZoomInterpolating
            && scene.Speed == 0 && scene.DeltaSeconds == 0 && scene.SceneColorSignature is int signature
            ? new SceneCopyKey(_view.TermVersion[_view.ActiveAmbSlot], signature, scene.AnimationSequence, scene.DynamicSpriteSequence, seconds)
            : null;
        var previousCopy = _view.SceneCopy;
        _view.SceneCopy = null;
        bool unchanged = lightCurrent && !copyCreated && copyKey.HasValue && previousCopy == copyKey;
        if (unchanged && _view.CopyIsLit)
        {
            render.CopyTexture(sceneColorCopy, sceneColor);
            _view.SceneCopy = copyKey;
            return;
        }

        // Keep the unlit input while moving. On the first repeat, replace it with the finished frame.
        if (!unchanged)
        {
            Span<PluginPixelRect> regions = stackalloc PluginPixelRect[2];
            int count = 0;
            if (placementChanged && !copyCreated && !_view.CopyIsLit && copyKey is { } key
                && previousCopy == (key with { TermVersion = lightDonorVersion })
                && lightDonorState.Placement is { } oldOverlay && scene.PlacementOverlay is { } newOverlay)
                count = PlacementRects(regions, oldOverlay, newOverlay, scene, lightW, lightH, 1, false);
            render.CopyTexture(sceneColor, sceneColorCopy, regions[..count]);
        }
        if (atmosphere && skipAmbientCompute && sunPoolReady && _view.SunSlots[_view.ActiveSunSlot].Valid && _view.SunSlots[_view.ActiveSunSlot].Key == nextSunStaticKey)
            sunShadowMap = sunPool[_view.ActiveSunSlot];
        uniforms[10].Z = seconds;
        ReadOnlySpan<PluginTextureHandle> applyInputs = [lightMap, sceneDepth, sceneColorCopy, sunShadowMap,
            render.AcquireSceneBuffer(SceneBufferKind.BuiltSurface)];
        render.DrawFullscreenPass(
            Assets + "ambientApply.frag",
            sceneColor,
            PluginBlendMode.DoubleModulate,
            loadTarget: true,
            applyInputs,
            MemoryMarshal.AsBytes(uniforms));
        if (headlights > 0f)
            VehicleLights.Draw(render, sceneColor, sceneColorCopy, sceneDepth, groundDepth, lightMap, simMask, headlights, uniforms[0].W, shadowsOn);
        if (unchanged)
            render.CopyTexture(sceneColor, sceneColorCopy);
        _view.CopyIsLit = unchanged;
        _view.SceneCopy = copyKey;
    }

    private static int PlacementRects(Span<PluginPixelRect> rects, PluginPlacementOverlay previous, PluginPlacementOverlay current,
        PluginLotRenderState scene, int width, int height, int scaleFactor, bool bounce)
    {
        // Cover three tile widths for radiance and room bounce. Elevation changes projected Y but never X.
        const float bounceReach = 3f * 64f;
        float scale = scene.ViewportScale / scaleFactor;
        int pad = 4 + (int)MathF.Ceiling(MathF.Max(1f, scale) * 4f + (bounce ? bounceReach * scale : 0f));
        Vector2 origin = scene.ViewportOrigin / scaleFactor;
        int count = 0;
        for (int i = 0; i < 2; i++)
        {
            Vector4 box = i == 0 ? previous.SceneBounds : current.SceneBounds;
            int x0 = Math.Max(0, (int)MathF.Floor(origin.X + box.X * scale) - pad);
            int y0 = bounce ? 0 : Math.Max(0, (int)MathF.Floor(origin.Y + box.Y * scale) - pad);
            int x1 = Math.Min(width, (int)MathF.Ceiling(origin.X + box.Z * scale) + pad);
            int y1 = bounce ? height : Math.Min(height, (int)MathF.Ceiling(origin.Y + box.W * scale) + pad);
            if (x1 > x0 && y1 > y0)
                rects[count++] = new PluginPixelRect(x0, y0, x1 - x0, y1 - y0);
        }
        return MergeRects(rects[..count], (long)width * height / 64);
    }

    private static PluginPixelRect UnionRect(PluginPixelRect a, PluginPixelRect b)
    {
        int x0 = Math.Min(a.X, b.X);
        int y0 = Math.Min(a.Y, b.Y);
        int x1 = Math.Max(a.X + a.Width, b.X + b.Width);
        int y1 = Math.Max(a.Y + a.Height, b.Y + b.Height);
        return new PluginPixelRect(x0, y0, x1 - x0, y1 - y0);
    }

    private static int FitRects(Span<PluginPixelRect> rects, int most, long waste)
    {
        int count = MergeRects(rects, waste);
        while (count > most)
        {
            rects[count - 2] = UnionRect(rects[count - 2], rects[count - 1]);
            count = MergeRects(rects[..(count - 1)], waste);
        }
        return count;
    }

    private static int MergeRects(Span<PluginPixelRect> rects, long maxWasteArea)
    {
        int count = rects.Length;
        bool merged;
        do
        {
            merged = false;
            for (int i = 0; i < count && !merged; i++)
            {
                for (int j = i + 1; j < count; j++)
                {
                    var a = rects[i];
                    var b = rects[j];
                    if (a.X + a.Width > b.X && b.X + b.Width > a.X && a.Y + a.Height > b.Y && b.Y + b.Height > a.Y)
                    {
                        var u = UnionRect(a, b);
                        long areaU = (long)u.Width * u.Height;
                        long areaSum = (long)a.Width * a.Height + (long)b.Width * b.Height;
                        if (areaU <= areaSum + maxWasteArea)
                        {
                            rects[i] = u;
                            rects[j] = rects[count - 1];
                            count--;
                            merged = true;
                            break;
                        }
                    }
                }
            }
        }
        while (merged);
        return count;
    }
}
