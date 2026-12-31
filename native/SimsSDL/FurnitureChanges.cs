using System.Numerics;
using SimsNative.Plugins;
using SimsSDL.Core;

namespace SimsSDL;

internal static class FurnitureChanges
{
    private const int MaxCasters = 4;

    public static bool SameBuilding(
        LotScene previous,
        List<LotScene.Sprite> previousSprites,
        List<LotScene.Mesh> previousMeshes,
        LotScene next,
        List<LotScene.Sprite> sprites,
        List<LotScene.Mesh> meshes)
    {
        if (ReferenceEquals(previousSprites, sprites) && ReferenceEquals(previousMeshes, meshes)
            && previous.ViewLevel == next.ViewLevel && previous.CameraOrientation == next.CameraOrientation && previous.House == next.House)
        {
            return LotRenderer.SameEnvironmentMap(previous.OverheadMap, next.OverheadMap);
        }
        if (previous.House != next.House
            || previous.CameraOrientation != next.CameraOrientation
            || previous.ViewLevel != next.ViewLevel
            || previous.WallMode != next.WallMode
            || previous.RoofsVisible != next.RoofsVisible
            || previous.Width != next.Width
            || previous.Height != next.Height
            || previous.OriginX != next.OriginX
            || previous.OriginY != next.OriginY
            || previous.LotWidth != next.LotWidth
            || previous.LotHeight != next.LotHeight
            || previousSprites.Count != sprites.Count
            || previousMeshes.Count != meshes.Count
            || !LotRenderer.SameEnvironmentMap(previous.OverheadMap, next.OverheadMap)
            || !SameList(previous.TerrainHeights, next.TerrainHeights)
            || !SameList(previous.FloorLifts, next.FloorLifts))
        {
            return false;
        }

        for (int i = 0; i < sprites.Count; i++)
        {
            LotScene.Sprite a = previousSprites[i];
            LotScene.Sprite b = sprites[i];
            if (ReferenceEquals(a, b) && a.Texture < previous.Textures.Count && SameTexture(a.Texture, b.Texture))
                continue;
            if (!SameTexture(a.Texture, b.Texture)
                || !SameTexture(a.DepthTexture, b.DepthTexture)
                || !SameImage(a.Near, b.Near)
                || !SameImage(a.Far, b.Far)
                || (a with { Texture = 0, DepthTexture = null, Near = null, Far = null, FloorShadow = null, FloorShadowNear = null, FloorShadowFar = null, Shadow = null })
                    != (b with { Texture = 0, DepthTexture = null, Near = null, Far = null, FloorShadow = null, FloorShadowNear = null, FloorShadowFar = null, Shadow = null }))
            {
                return false;
            }
        }

        for (int i = 0; i < meshes.Count; i++)
        {
            LotScene.Mesh a = previousMeshes[i];
            LotScene.Mesh b = meshes[i];
            if (ReferenceEquals(a, b))
                continue;
            if (a.Depth != b.Depth || a.Level != b.Level || a.Layer != b.Layer || a.Unlit != b.Unlit || a.Raised != b.Raised
                || a.Floor != b.Floor || a.Roof != b.Roof
                || !SameTexture(a.Texture, b.Texture)
                || !SameList(a.Vertices, b.Vertices))
            {
                return false;
            }
        }
        return true;

        bool SameTexture(int? a, int? b)
        {
            if (a is not int x || b is not int y)
                return a == b;
            if ((uint)x >= (uint)previous.Textures.Count || (uint)y >= (uint)next.Textures.Count)
                return x == y;
            return previous.Textures[x].File == next.Textures[y].File;
        }

        bool SameImage(LotScene.ZoomImage? a, LotScene.ZoomImage? b)
        {
            if (a is null || b is null)
                return a is null && b is null;
            return SameTexture(a.Texture, b.Texture) && SameTexture(a.DepthTexture, b.DepthTexture)
                && (a with { Texture = 0, DepthTexture = null }) == (b with { Texture = 0, DepthTexture = null });
        }
    }

    public static float GroundSpread(LotScene scene)
    {
        // SceneExporter.ElevationAt: 0.75 scene pixels per height unit, 40 scene pixels per tile.
        return scene.TerrainHeights is { Count: > 0 } heights ? (heights.Max() - heights.Min()) * 0.75f / 40f : 0f;
    }

    // Returns null when the maps cannot be compared.
    public static List<PluginCasterChange>? Casters(LotScene.OverheadMapData? previous, LotScene.OverheadMapData? next)
    {
        if (previous is null || next is null)
            return previous is null && next is null ? [] : null;
        if (ReferenceEquals(previous, next))
            return [];
        if (previous.Width != next.Width || previous.Height != next.Height || next.Width < 32 || next.Width % 32 != 0
            || previous.Pixels.Length != next.Pixels.Length)
        {
            return null;
        }

        // Layout from SceneExporter.VoxelHull: two hull slices, then plan rows whose first four alpha planes hold each column's bounds.
        int size = next.Width / 4;
        int rows = Math.Max(1, (next.Height - next.Width - 256) / (512 + size));
        int stride = next.Width * 4;
        int start = (next.Width + 256 + 512 * rows) * stride;
        if (start + rows * size * stride > next.Pixels.Length)
            return null;

        int tiles = size / 8;
        var low = new Vector3[tiles * tiles];
        var high = new Vector3[tiles * tiles];
        var floor = new Vector4[tiles * tiles];
        var changed = new bool[tiles * tiles];
        bool any = false;
        int plane = size * 4;
        for (int row = 0; row < rows * size; row++)
        {
            var a = previous.Pixels.AsSpan(start + row * stride, stride);
            var b = next.Pixels.AsSpan(start + row * stride, stride);
            if (a.SequenceEqual(b))
                continue;
            int gy = row % size;
            for (int slice = 0; slice < 4; slice++)
            {
                for (int gx = 0; gx < size; gx++)
                {
                    int at = slice * plane + gx * 4;
                    bool painted = a[at] != b[at] || a[at + 1] != b[at + 1] || a[at + 2] != b[at + 2];
                    // Where nothing stands, the second alpha plane holds the distance to the nearest column instead of a height.
                    bool solid = row < size && a[at + 3] != b[at + 3]
                        && (slice != 1 || a[gx * 4 + 3] != 0 || b[gx * 4 + 3] != 0);
                    if (!painted && !solid)
                        continue;
                    int cell = (gy >> 3) * tiles + (gx >> 3);
                    if (!changed[cell])
                    {
                        low[cell] = new Vector3(float.PositiveInfinity);
                        high[cell] = new Vector3(float.NegativeInfinity);
                        floor[cell] = new Vector4(gx / 8f, gy / 8f, (gx + 1) / 8f, (gy + 1) / 8f);
                    }
                    floor[cell] = Around(floor[cell], new Vector4(gx / 8f, gy / 8f, (gx + 1) / 8f, (gy + 1) / 8f));
                    if (solid)
                    {
                        float top = -4f, bottom = 28f;
                        Column(a, gx, ref bottom, ref top);
                        Column(b, gx, ref bottom, ref top);
                        low[cell] = Vector3.Min(low[cell], new Vector3(gx / 8f, gy / 8f, bottom));
                        high[cell] = Vector3.Max(high[cell], new Vector3((gx + 1) / 8f, (gy + 1) / 8f, top));
                    }
                    changed[cell] = true;
                    any = true;
                }
            }
        }

        if (!any)
            return previous.Pixels.AsSpan().SequenceEqual(next.Pixels) ? [] : null;

        void Column(ReadOnlySpan<byte> line, int gx, ref float bottom, ref float top)
        {
            byte hi = line[gx * 4 + 3];
            if (hi == 0)
                return;
            byte lo = line[plane + gx * 4 + 3];
            top = MathF.Max(top, (hi - 1) / 8f - 4f);
            bottom = MathF.Min(bottom, lo == 0 ? -4f : (lo - 1) / 8f - 4f);
        }

        var casters = new List<PluginCasterChange>();
        var pending = new Stack<int>();
        for (int i = 0; i < changed.Length; i++)
        {
            if (!changed[i])
                continue;
            Vector3 min = low[i], max = high[i];
            Vector4 around = floor[i];
            changed[i] = false;
            pending.Push(i);
            while (pending.TryPop(out int cell))
            {
                min = Vector3.Min(min, low[cell]);
                max = Vector3.Max(max, high[cell]);
                around = Around(around, floor[cell]);
                int cx = cell % tiles, cy = cell / tiles;
                for (int y = Math.Max(0, cy - 1); y <= Math.Min(tiles - 1, cy + 1); y++)
                {
                    for (int x = Math.Max(0, cx - 1); x <= Math.Min(tiles - 1, cx + 1); x++)
                    {
                        int near = y * tiles + x;
                        if (!changed[near])
                            continue;
                        changed[near] = false;
                        pending.Push(near);
                    }
                }
            }
            if (min.X > max.X)
            {
                min = new Vector3(around.X, around.Y, -4f);
                max = new Vector3(around.Z, around.W, 28f);
            }
            if (casters.Count == MaxCasters)
                return null;
            casters.Add(new PluginCasterChange(min, max, around));
        }
        return casters;
    }

    private static Vector4 Around(Vector4 a, Vector4 b) =>
        new(MathF.Min(a.X, b.X), MathF.Min(a.Y, b.Y), MathF.Max(a.Z, b.Z), MathF.Max(a.W, b.W));

    private static bool SameList<T>(IReadOnlyList<T>? a, IReadOnlyList<T>? b)
    {
        if (ReferenceEquals(a, b))
            return true;
        if (a is null || b is null || a.Count != b.Count)
            return false;
        if (a is T[] x && b is T[] y)
            return x.AsSpan().SequenceEqual(y);
        var same = EqualityComparer<T>.Default;
        for (int i = 0; i < a.Count; i++)
        {
            if (!same.Equals(a[i], b[i]))
                return false;
        }
        return true;
    }
}
