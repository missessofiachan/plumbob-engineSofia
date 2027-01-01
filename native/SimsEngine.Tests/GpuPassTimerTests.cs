using SimsSDL;

namespace SimsEngine.Tests;

public sealed class GpuPassTimerTests
{
    [Fact]
    public void StepsStartWhenTheGpuIsFreeAndTheWorkHasArrived()
    {
        var steps = GpuPassTimer.StepTimes(
            ["DrawLot", "ambient", "DrawLot"],
            submitted: [100, 110, 500],
            ended: [200, 260, 400, 530],
            frequency: 1000);

        Assert.Equal(90, steps["DrawLot"]);
        Assert.Equal(140, steps["ambient"]);
    }

    [Fact]
    public void TheReportAveragesOverSampledFramesAndSeparatesPausedPlay()
    {
        GpuPassTimer.Flush(static _ => { });
        GpuPassTimer.Add(playing: true, new() { ["sunSims"] = 30, ["DrawLot"] = 10 });
        GpuPassTimer.Add(playing: true, new() { ["DrawLot"] = 10 });
        GpuPassTimer.Add(playing: false, new() { ["DrawLot"] = 5 });

        var lines = new List<string>();
        GpuPassTimer.Flush(lines.Add);

        Assert.Equal(
        [
            "GPU time while playing: 25.0 ms/frame (worst 40) over 2 sampled frames: sunSims 15.00 (worst 30.0), DrawLot 10.00 (worst 10.0)",
            "GPU time while paused: 5.0 ms/frame (worst 5) over 1 sampled frames: DrawLot 5.00 (worst 5.0)",
        ], lines);
        lines.Clear();
        GpuPassTimer.Flush(lines.Add);
        Assert.Empty(lines);
    }
}
