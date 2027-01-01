using System.Diagnostics.CodeAnalysis;

namespace SimsSDL;

public sealed partial class LotRenderer
{
    internal readonly record struct PausedLotKey(
        LotScene Scene, long Revision, long Animation, long Surroundings, SceneViewport View, Vector2 Canvas,
        LotZoom Zoom, bool Live, bool Grid, bool Shadows, bool AntiAlias, bool Smooth, int Terrain, int Characters,
        string? TerrainShader, Vector3 Sun, float NightGlow, bool EnhancedShadows, LotWind Breeze,
        bool Grass, float Wetness, Vector2 Turf);

    internal enum LotPassAction { Draw, Save, Restore }

    internal struct PausedLotHistory
    {
        private PausedLotKey? _previous;
        private bool _saved;

        public LotPassAction Next(PausedLotKey? key)
        {
            if (key is not { } current || _previous is not { } previous ||
                !ReferenceEquals(current.Scene, previous.Scene) || current != previous)
            {
                _previous = key;
                _saved = false;
                return LotPassAction.Draw;
            }
            return _saved ? LotPassAction.Restore : LotPassAction.Save;
        }

        public void MarkSaved() => _saved = true;
    }

    private PausedLotHistory _pausedLot;
    private GPUTexture? _pausedColor;
    private GPUTexture? _pausedDepth;

    private bool CanKeepLot([NotNullWhen(true)] out LotScene? kept, out Func<string, float, float> value)
    {
        kept = null;
        value = static (_, fallback) => fallback;
        if (IsZoomInterpolating || AmbientDebug != 0 || Scene is not { ViewingBasement: false } scene ||
            !SuppressVanillaLightingActive || ClientPlugins is not { } plugins ||
            _placementBuffer is not null || _upperPlacementBuffer is not null || _floorBrushBuffer is not null ||
            _foundationSideBrush is not null || _finishPreview is not null || WallPaintPreview is not null ||
            (ShowsGhost && _placementGhost is not null) || (ShowsBuildCursor && BuildCursor is not null))
            return false;

        value = (name, fallback) => plugins.Blackboard.GetValueOrDefault(name, fallback);
        if (value("lighting.active", 0f) <= 0.5f)
            return false;
        kept = scene;
        return true;
    }

    private Vector3 LotSun(Func<string, float, float> value) =>
        SunOverride ?? new Vector3(value("lighting.sunUp", 1f), value("lighting.sunToward", 0f), value("lighting.sunRight", 0f));

    private PausedLotKey? PausedView(SceneViewport view, Vector2 canvas)
    {
        if (Speed != 0 || !CanKeepLot(out LotScene? scene, out var value))
            return null;
        float Value(string name) => value(name, 0f);
        if (Value("sky.precipitation") > 0f || Value("sky.thunder") > 0f)
            return null;

        bool grass = DrawsGrass(Value("sky.snowPack"));
        return new PausedLotKey(scene, _sceneRevision, _animationSequence, _surroundingsGeneration, view, canvas,
            EffectiveVisualZoom, LiveMode, ShowsPlacement && BuildGridEnabled, ShadowsEnabled,
            AntiAliasedSprites, SmoothSpriteEdges, TerrainDetail, CharacterDetail, ClientPlugins?.ActiveTerrainShaderPath,
            LotSun(value),
            Value("lighting.nightGlow"), ShadowsEnabled && Value("lighting.shadows") > 0.01f,
            _wind, grass,
            grass ? Value("sky.wetness") : 0f, grass ? new Vector2(Value("sky.autumnTurf"), Value("sky.springBloom")) : default);
    }

    private void ReleasePausedLot()
    {
        _pausedLot = default;
        _keptLotReady = false;
        Retire(_pausedColor);
        Retire(_pausedDepth);
        _pausedColor = _pausedDepth = null;
        Retire(_blankSurface);
        _blankSurface = null;
    }

    private void CopyPausedLot(nint command, GPUTexture color, GPUTexture depth, bool restore)
    {
        if (restore)
        {
            // EncodeLot normally seeds the plant prefix before the plugin stages append dynamic sprites.
            _currPluginDynSprites.Clear();
            _currPluginDynSprites.AddRange(CollectionsMarshal.AsSpan(_lastPluginDynSprites)[.._lastPlantCount]);
            _grassColorKey = 0;
        }
        else
        {
            _pausedColor ??= GPU.MakeTexture(color.Width, color.Height, color.Format, SDL_GPU_TEXTUREUSAGE_COLOR_TARGET);
            _pausedDepth ??= GPU.MakeTexture(depth.Width, depth.Height, depth.Format, SDL_GPU_TEXTUREUSAGE_DEPTH_STENCIL_TARGET);
            _keptLotReady = false;
        }

        CopyLotPicture(command, color, depth, restore);
        if (!restore) _pausedLot.MarkSaved();
    }

    private void CopyLotPicture(nint command, GPUTexture color, GPUTexture depth, bool restore)
    {

        EventProfiler.RecordPass(restore ? "host:restoreLot" : "host:saveLot", (long)color.Width * color.Height);
        nint copy = SDL_BeginGPUCopyPass(command);
        if (copy == 0) throw new SDLError("SDL_BeginGPUCopyPass");
        try
        {
            Copy(color, _pausedColor!);
            Copy(depth, _pausedDepth!);
        }
        finally
        {
            SDL_EndGPUCopyPass(copy);
        }

        void Copy(GPUTexture target, GPUTexture cached)
        {
            var from = new SDL_GPUTextureLocation { texture = restore ? cached.Handle : target.Handle };
            var to = new SDL_GPUTextureLocation { texture = restore ? target.Handle : cached.Handle };
            SDL_CopyGPUTextureToTexture(copy, in from, in to, (uint)target.Width, (uint)target.Height, 1, false);
        }
    }
}
