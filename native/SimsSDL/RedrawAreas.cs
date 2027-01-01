namespace SimsSDL;

internal static class RedrawAreas
{
    private const int DrawCost = 128 * 128;

    public static void Fit(List<SDL_Rect> areas, int most)
    {
        while (areas.Count > 1)
        {
            int first = -1, second = -1;
            long best = long.MaxValue;
            for (int i = 0; i < areas.Count; i++)
            {
                for (int j = i + 1; j < areas.Count; j++)
                {
                    long added = Size(Union(areas[i], areas[j])) - Size(areas[i]) - Size(areas[j]);
                    if (added < best)
                        (best, first, second) = (added, i, j);
                }
            }
            if (best > DrawCost && areas.Count <= most)
                return;
            areas[first] = Union(areas[first], areas[second]);
            areas.RemoveAt(second);
        }
    }

    public static long Total(List<SDL_Rect> areas)
    {
        long total = 0;
        foreach (SDL_Rect area in areas)
            total += Size(area);
        return total;
    }

    private static long Size(SDL_Rect area) => (long)area.w * area.h;

    private static SDL_Rect Union(SDL_Rect a, SDL_Rect b)
    {
        int x = Math.Min(a.x, b.x);
        int y = Math.Min(a.y, b.y);
        return new SDL_Rect
        {
            x = x,
            y = y,
            w = Math.Max(a.x + a.w, b.x + b.w) - x,
            h = Math.Max(a.y + a.h, b.y + b.h) - y,
        };
    }
}
