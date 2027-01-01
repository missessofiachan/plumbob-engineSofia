using SimsSDL.UI;

namespace SimsSDL;

public sealed partial class LotRenderer
{
    private const int MaxLotAreas = 8;

    private readonly record struct KeptLotKey(
        long Revision, List<LotScene.Sprite> Sprites, List<LotScene.Mesh> Meshes, long Surroundings, int Neighbors, int NeighborCount,
        SceneViewport View, Vector2 Canvas, LotZoom Zoom, int Level, bool? Roofs, bool Live, bool Grid, bool Shadows,
        bool AntiAlias, bool Smooth, int Terrain, int Characters, string? TerrainShader, Vector3 Sun, float NightGlow,
        bool EnhancedShadows, bool Grass, SimsSDL.Core.SceneLighting.RGB? Backdrop);

    private readonly record struct LotItem(
        int Object, nint Texture, nint DepthTexture, ulong Shape, Vector4 Bounds, float Depth, int Level, int Layer, int Room,
        Vector4 Tint, int Flags, LotScene.Sprite? Sprite);

    private KeptLotKey? _keptLotKey;
    private bool _keptLotReady;
    private List<LotItem> _keptLotItems = [];
    private List<LotItem> _nextLotItems = [];
    private readonly List<SDL_Rect> _lotAreas = [];
    private bool _lotAreasKnown;
    private long _lotDraws;
    private long _surfaceInfoDraw;
    private GPUTexture? _blankSurface;

    private KeptLotKey? KeptView(SceneViewport view, Vector2 canvas)
    {
        if (Speed == 0 || !CanKeepLot(out LotScene? scene, out var value))
            return null;
        return new KeptLotKey(_sceneRevision, _staticSprites, _staticMeshes, _surroundingsGeneration, _neighborLotsGeneration,
            DrawsNeighborLots(scene) ? _neighborLots.Count : 0, view, canvas, EffectiveVisualZoom, scene.SelectedLevel, scene.RoofsVisible,
            LiveMode, ShowsPlacement && BuildGridEnabled, ShadowsEnabled, AntiAliasedSprites, SmoothSpriteEdges, TerrainDetail,
            CharacterDetail, ClientPlugins?.ActiveTerrainShaderPath, LotSun(value), value("lighting.nightGlow", 0f),
            ShadowsEnabled && value("lighting.shadows", 0f) > 0.01f, DrawsGrass(value("sky.snowPack", 0f)), scene.Lighting?.Backdrop);
    }

    // Redraws only what moved since the last frame into a kept picture of the lot, then copies it to the frame.
    private bool DrawKeptLot(nint command, GPUTexture color, GPUTexture depth, SceneViewport view, Vector2 canvas, bool neighbors)
    {
        _lotDraws++;
        _lotAreasKnown = false;
        var key = KeptView(view, canvas);
        bool steady = key is not null && key == _keptLotKey;
        _keptLotKey = key;
        if (!steady || Scene is not { } scene)
        {
            _keptLotReady = false;
            return false;
        }

        _nextLotItems.Clear();
        ListMovingItems(scene, view.Scale, _nextLotItems);
        bool partial = _keptLotReady && FindLotAreas(view, canvas);
        (_keptLotItems, _nextLotItems) = (_nextLotItems, _keptLotItems);

        _pausedColor ??= GPU.MakeTexture(color.Width, color.Height, color.Format, SDL_GPU_TEXTUREUSAGE_COLOR_TARGET);
        _pausedDepth ??= GPU.MakeTexture(depth.Width, depth.Height, depth.Format, SDL_GPU_TEXTUREUSAGE_DEPTH_STENCIL_TARGET);
        if (!partial || _lotAreas.Count > 0)
        {
            nint pass = BeginPass(command, _pausedColor, _pausedDepth, clearColor: !partial, clearDepth: !partial, label: "DrawLot");
            try
            {
                if (partial)
                {
                    uint roof = _roofColorKey;
                    foreach (SDL_Rect area in _lotAreas)
                    {
                        ClearLotArea(pass, command, canvas, area);
                        EncodeLot(pass, command, canvas, clipScissor: area, deferTranslucentAvatars: true);
                        if (neighbors)
                            EncodeNeighborLots(pass, command, view, canvas, SDL_GPU_SAMPLECOUNT_1, area);
                    }
                    _roofColorKey = roof;
                }
                else
                {
                    EncodeLot(pass, command, canvas, deferTranslucentAvatars: true);
                    if (neighbors)
                        EncodeNeighborLots(pass, command, view, canvas, SDL_GPU_SAMPLECOUNT_1);
                }
            }
            finally
            {
                SDL_EndGPURenderPass(pass);
            }
        }
        _keptLotReady = true;
        _lotAreasKnown = partial;
        CopyLotPicture(command, color, depth, restore: true);
        _litGrass = LitLawn(new Quad(new Vector4(view.Origin, view.Scale, view.Scale), canvas) { Tint = EffectiveOutsideTint(ActiveLighting(scene)) }, canvas);
        return true;
    }

    private unsafe void ClearLotArea(nint pass, nint command, Vector2 canvas, SDL_Rect area)
    {
        if (DepthResetQuad() is not var (buffer, texture))
            return;
        SDL_SetGPUScissor(pass, in area);
        var binding = new SDL_GPUTextureSamplerBinding { texture = texture.Handle, sampler = GPU.PixelSampler };
        nint vertices = buffer.Handle;
        SDL_FColor clear = LotClearColor();
        var quad = new Quad(new Vector4(0f, 0f, canvas.X, canvas.Y), canvas) { Tint = new Vector4(clear.r, clear.g, clear.b, clear.a) };
        foreach (var mode in (ReadOnlySpan<GPUContext.DepthMode>)[GPUContext.DepthMode.Flat, GPUContext.DepthMode.DepthReset])
        {
            SDL_BindGPUGraphicsPipeline(pass, GPU.Pipeline(GPUContext.Program.Surface, mode));
            SDL_BindGPUFragmentSamplers(pass, 0, &binding, 1);
            SDL_BindGPUVertexStorageBuffers(pass, 0, &vertices, 1);
            SDL_PushGPUVertexUniformData(command, 0, (nint)(&quad), (uint)sizeof(Quad));
            SDL_DrawGPUPrimitives(pass, (uint)buffer.Count, 1, 0, 0);
        }
    }

    private unsafe void ClearSurfaceAreas(nint command, GPUTexture target)
    {
        if (_blankSurface is null || _blankSurface.Width != target.Width || _blankSurface.Height != target.Height)
        {
            Retire(_blankSurface);
            _blankSurface = GPU.MakeTexture(target.Width, target.Height, target.Format, SDL_GPU_TEXTUREUSAGE_COLOR_TARGET);
            var blank = new SDL_GPUColorTargetInfo { texture = _blankSurface.Handle, load_op = SDL_GPU_LOADOP_CLEAR, store_op = SDL_GPU_STOREOP_STORE };
            nint pass = SDL_BeginGPURenderPass(command, &blank, 1, null);
            if (pass == 0) throw new SDLError("SDL_BeginGPURenderPass");
            SDL_EndGPURenderPass(pass);
        }
        nint copy = SDL_BeginGPUCopyPass(command);
        if (copy == 0) throw new SDLError("SDL_BeginGPUCopyPass");
        foreach (SDL_Rect area in _lotAreas)
        {
            var from = new SDL_GPUTextureLocation { texture = _blankSurface.Handle, x = (uint)area.x, y = (uint)area.y };
            var to = new SDL_GPUTextureLocation { texture = target.Handle, x = (uint)area.x, y = (uint)area.y };
            SDL_CopyGPUTextureToTexture(copy, in from, in to, (uint)area.w, (uint)area.h, 1, false);
        }
        SDL_EndGPUCopyPass(copy);
    }

    private bool FindLotAreas(SceneViewport view, Vector2 canvas)
    {
        _lotAreas.Clear();
        List<LotItem> before = _keptLotItems;
        List<LotItem> now = _nextLotItems;
        if (before.Count == now.Count)
        {
            for (int i = 0; i < now.Count; i++)
            {
                if (before[i] == now[i])
                    continue;
                Add(before[i].Bounds);
                Add(now[i].Bounds);
            }
        }
        else
        {
            var left = new Dictionary<LotItem, int>(before.Count);
            foreach (LotItem item in before)
                left[item] = left.GetValueOrDefault(item) + 1;
            foreach (LotItem item in now)
            {
                if (left.GetValueOrDefault(item) is > 0 and int count)
                    left[item] = count - 1;
                else
                    Add(item.Bounds);
            }
            foreach (var (item, count) in left)
            {
                if (count > 0)
                    Add(item.Bounds);
            }
        }
        RedrawAreas.Fit(_lotAreas, MaxLotAreas);
        return RedrawAreas.Total(_lotAreas) < (long)(canvas.X * canvas.Y * 0.7f);

        void Add(Vector4 box)
        {
            int x0 = Math.Max(0, (int)MathF.Floor(view.Origin.X + box.X * view.Scale) - 4);
            int y0 = Math.Max(0, (int)MathF.Floor(view.Origin.Y + box.Y * view.Scale) - 4);
            int x1 = Math.Min((int)canvas.X, (int)MathF.Ceiling(view.Origin.X + box.Z * view.Scale) + 4);
            int y1 = Math.Min((int)canvas.Y, (int)MathF.Ceiling(view.Origin.Y + box.W * view.Scale) + 4);
            if (x1 > x0 && y1 > y0)
                _lotAreas.Add(new SDL_Rect { x = x0, y = y0, w = x1 - x0, h = y1 - y0 });
        }
    }

    private void ListMovingItems(LotScene scene, float scale, List<LotItem> items)
    {
        LotZoom assetZoom = AssetZoomForScale(scale, EffectiveVisualZoom);
        for (int i = _staticSpriteCount; i < scene.Sprites.Count; i++)
        {
            LotScene.Sprite sprite = scene.Sprites[i];
            if (IsPostAmbientOverlaySprite(sprite))
                continue;
            int texture = sprite.Texture;
            int? depthTexture = sprite.DepthTexture;
            var rect = new Vector4(sprite.X, sprite.Y, sprite.Width, sprite.Height);
            if (sprite.Image(assetZoom) is { } image)
            {
                (texture, depthTexture) = (image.Texture, image.DepthTexture);
                rect = new Vector4(sprite.X + image.X, sprite.Y + image.Y, image.Width, image.Height);
            }
            SpritePlacement(sprite, rect, Vector2.Zero, scale, true, out Vector4 bounds, out float slope);
            if (sprite.FloorShadowImage(EffectiveVisualZoom) is { } shadow)
                bounds = Join(bounds, sprite.X + shadow.X, sprite.Y + shadow.Y, shadow.Width, shadow.Height);
            items.Add(new LotItem(sprite.ObjectID ?? 0, Handle(texture), depthTexture is int d ? Handle(d) : 0, 0, bounds,
                sprite.Depth ?? 0f, sprite.Level ?? 1, sprite.Layer ?? 0, sprite.Room ?? -1, new Vector4(slope), 0, sprite));
        }

        if (scene.Meshes is { } meshes)
        {
            for (int i = _staticMeshCount; i < meshes.Count && i < _meshBounds.Length; i++)
            {
                LotScene.Mesh mesh = meshes[i];
                if (mesh.Indicator == true || IsTranslucentAvatarMesh(mesh))
                    continue;
                Vector4 bounds = _meshBounds[i];
                nint shadowTexture = 0;
                if (mesh.FloorShadowImage(EffectiveVisualZoom) is { } shadow)
                {
                    bounds = Join(bounds, shadow.X, shadow.Y, shadow.Width, shadow.Height);
                    shadowTexture = Handle(shadow.Texture);
                }
                int dynamic = i - _staticMeshCount;
                items.Add(new LotItem(mesh.ObjectID, Handle(mesh.TextureFor(assetZoom)), shadowTexture,
                    (uint)dynamic < (uint)_dynamicMeshHashes.Count ? _dynamicMeshHashes[dynamic] : (ulong)_animationSequence, bounds,
                    mesh.Depth, mesh.Level ?? 1, mesh.Layer ?? 1, mesh.Room ?? -1,
                    mesh.Tint is { Count: 4 } tint ? new Vector4(tint[0], tint[1], tint[2], tint[3]) : Vector4.One,
                    (mesh.Unlit == true ? 1 : 0) | (mesh.Raised == true ? 2 : 0), null));
            }
        }

        if (_wind.Strength <= 0f)
            return;
        foreach (LotScene.Sprite sprite in _surroundingsDecorations)
            AddPlant(sprite);
        for (int i = 0; i < _staticSpriteCount; i++)
            AddPlant(scene.Sprites[i]);

        void AddPlant(LotScene.Sprite sprite)
        {
            if (sprite.Foliage is null)
                return;
            var rect = sprite.Image(assetZoom) is { } image
                ? new Vector4(sprite.X + image.X, sprite.Y + image.Y, image.Width, image.Height)
                : new Vector4(sprite.X, sprite.Y, sprite.Width, sprite.Height);
            SpritePlacement(sprite, rect, Vector2.Zero, scale, true, out Vector4 bounds, out float slope);
            items.Add(new LotItem(sprite.ObjectID ?? 0, 0, 0, 1, bounds, sprite.Depth ?? 0f, sprite.Level ?? 1, sprite.Layer ?? 0, -1, new Vector4(slope), 4, null));
        }

        nint Handle(int texture) => (uint)texture < (uint)_sceneTextures.Count ? _sceneTextures[texture].Handle : 0;

        static Vector4 Join(Vector4 box, float x, float y, float width, float height) => new(
            MathF.Min(box.X, x), MathF.Min(box.Y, y), MathF.Max(box.Z, x + width), MathF.Max(box.W, y + height));
    }
}
