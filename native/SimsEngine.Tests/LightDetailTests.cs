using Local.Lighting;

namespace SimsEngine.Tests;

public sealed class LightDetailTests
{
    [Fact]
    public void DetailDropsOnlyWhenTheLightIsRedrawnAnyway()
    {
        var detail = new LightDetail();
        Play(detail, 0.1f, 200);
        Assert.False(detail.Reduced);

        detail.Frame(0.1f, cameraCut: false, sunMoved: true);
        Assert.True(detail.Reduced);
    }

    [Fact]
    public void DetailReturnsOnlyWhenTheCameraChanges()
    {
        var detail = new LightDetail();
        Play(detail, 0.1f, 60);
        detail.Frame(0.1f, cameraCut: true, sunMoved: false);
        Play(detail, 0.016f, 400);

        detail.Frame(0.016f, cameraCut: false, sunMoved: true);
        Assert.True(detail.Reduced);

        detail.Frame(0.016f, cameraCut: true, sunMoved: false);
        Assert.False(detail.Reduced);
    }

    [Theory]
    [InlineData(0.016f)]
    [InlineData(0.033f)]
    public void ASmoothGameKeepsFullDetail(float frame)
    {
        var detail = new LightDetail();
        for (int i = 0; i < 1000; i++)
            detail.Frame(i % 100 == 0 ? 0.2f : frame, cameraCut: i % 7 == 0, sunMoved: i % 5 == 0);
        Assert.False(detail.Reduced);
    }

    [Theory]
    [InlineData(false, 2f, 4)]
    [InlineData(false, 0.5f, 4)]
    [InlineData(true, 2f, 5)]
    [InlineData(true, 1f, 4)]
    [InlineData(true, 0.5f, 4)]
    public void LightIsSoftenedOnlyAsFarAsTheZoomAllows(bool reduced, float zoom, int expected) =>
        Assert.Equal(expected, LightDetail.Scale(reduced, zoom));

    private static void Play(LightDetail detail, float frame, int frames)
    {
        for (int i = 0; i < frames; i++)
            detail.Frame(frame, cameraCut: false, sunMoved: false);
    }
}
