using SimsSDL;
using static SimsSDL.Interop.Sdl3Native;

namespace SimsEngine.Tests;

public sealed class RedrawAreasTests
{
    [Fact]
    public void NearbyAreasJoinAndDistantOnesStayApart()
    {
        List<SDL_Rect> areas = [Area(0, 0, 100, 100), Area(50, 50, 100, 100), Area(1500, 900, 100, 100)];

        RedrawAreas.Fit(areas, most: 8);

        Assert.Equal(2, areas.Count);
        Assert.Contains(areas, a => (a.x, a.y, a.w, a.h) == (0, 0, 150, 150));
        Assert.Contains(areas, a => (a.x, a.y, a.w, a.h) == (1500, 900, 100, 100));
        Assert.Equal(150 * 150 + 100 * 100, RedrawAreas.Total(areas));
    }

    [Fact]
    public void TooManyAreasAreJoinedWithoutLosingAnyOfThem()
    {
        List<SDL_Rect> moved = [.. Enumerable.Range(0, 12).Select(i => Area(i * 400, i % 3 * 500, 60, 90))];
        List<SDL_Rect> areas = [.. moved];

        RedrawAreas.Fit(areas, most: 4);

        Assert.InRange(areas.Count, 1, 4);
        Assert.All(moved, m => Assert.Contains(areas, a =>
            a.x <= m.x && a.y <= m.y && a.x + a.w >= m.x + m.w && a.y + a.h >= m.y + m.h));
    }

    private static SDL_Rect Area(int x, int y, int w, int h) => new() { x = x, y = y, w = w, h = h };
}
