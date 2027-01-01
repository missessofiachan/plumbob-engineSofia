using System.Diagnostics;
using System.Globalization;
using SimsSDL.Interop;

namespace SimsSDL;

internal static unsafe class GpuPassTimer
{
    // Metal blocks when a queue holds 64 unfinished command buffers, counting the frames already in flight.
    private const int MaxSegments = 40;
    private const int MaxReported = 14;
    private const double GiveUpMs = 2000.0;

    private sealed class Sample
    {
        public required nint Device;
        public required nint PreviousFence;
        public required bool Playing;
        public required List<string> Labels;
        public required nint[] Fences;
        public required long[] Submitted;
        public long[] Ended = [];
        public volatile bool Finished;
        public bool TimedOut;
    }

    private sealed class Totals
    {
        public int Frames;
        public double Ms;
        public double WorstMs;
        public readonly Dictionary<string, (double Ms, double WorstMs)> Steps = new(StringComparer.Ordinal);
    }

    private static readonly Dictionary<(bool Vertex, uint Slot), byte[]> Uniforms = [];
    private static readonly List<string> Labels = [];
    private static readonly List<nint> Commands = [];
    private static readonly Totals Playing = new();
    private static readonly Totals Paused = new();
    private static nint _device;
    private static nint _frame;
    private static bool _playing;
    private static long _nextSample;
    private static int _sampleCount;
    private static Sample? _pending;

    public static void BeginFrame(nint device, nint command, bool playing)
    {
        Collect();
        long now = Stopwatch.GetTimestamp();
        if (_pending is not null || now < _nextSample || Sdl3Native.IsDirect3D11(device))
            return;
        // An uneven interval keeps samples from locking onto the animation rate.
        _nextSample = now + (long)(Stopwatch.Frequency * (0.8 + 0.1 * (_sampleCount++ * 3 % 5)));
        _device = device;
        _playing = playing;
        _frame = command;
    }

    public static nint Route(nint command, string label)
    {
        if (_frame == 0 || command != _frame)
            return command;
        if (Commands.Count > 0 && (Labels[^1] == label || Commands.Count == MaxSegments))
            return Commands[^1];

        nint next = Sdl3Native.SDL_AcquireGPUCommandBuffer(_device);
        if (next == 0)
            return Commands.Count > 0 ? Commands[^1] : command;
        Commands.Add(next);
        Labels.Add(Commands.Count == MaxSegments ? "remaining" : label);
        foreach (var ((vertex, slot), bytes) in Uniforms)
        {
            fixed (byte* data = bytes)
            {
                if (vertex) Sdl3Native.SDL_PushGPUVertexUniformData(next, slot, (nint)data, (uint)bytes.Length);
                else Sdl3Native.SDL_PushGPUFragmentUniformData(next, slot, (nint)data, (uint)bytes.Length);
            }
        }
        return next;
    }

    public static nint RouteUniform(nint command, bool vertex, uint slot, nint data, uint length)
    {
        if (_frame == 0 || command != _frame)
            return command;
        Uniforms[(vertex, slot)] = new ReadOnlySpan<byte>((void*)data, (int)length).ToArray();
        return Commands.Count > 0 ? Commands[^1] : command;
    }

    public static void Submit(List<nint> framesInFlight)
    {
        if (_frame == 0)
            return;
        nint previous = 0;
        if (Commands.Count > 0 && framesInFlight.Count > 0)
        {
            previous = framesInFlight[^1];
            framesInFlight.RemoveAt(framesInFlight.Count - 1);
        }
        var fences = new nint[Commands.Count];
        var submitted = new long[Commands.Count];
        bool complete = Commands.Count > 0;
        for (int i = 0; i < Commands.Count; i++)
        {
            submitted[i] = Stopwatch.GetTimestamp();
            fences[i] = Sdl3Native.SDL_SubmitGPUCommandBufferAndAcquireFence(Commands[i]);
            complete &= fences[i] != 0;
        }
        var sample = new Sample
        {
            Device = _device,
            PreviousFence = previous,
            Playing = _playing,
            Labels = [.. Labels],
            Fences = fences,
            Submitted = submitted,
            TimedOut = !complete,
            Finished = !complete,
        };
        Clear();
        _pending = sample;
        if (complete)
            ThreadPool.UnsafeQueueUserWorkItem(static s => Watch(s), sample, preferLocal: false);
    }

    public static void Abort()
    {
        foreach (nint command in Commands)
            _ = Sdl3Native.SDL_SubmitGPUCommandBuffer(command);
        Clear();
    }

    public static void Stop()
    {
        Abort();
        if (_pending is not { } sample)
            return;
        SpinWait.SpinUntil(() => sample.Finished, TimeSpan.FromMilliseconds(GiveUpMs * 2));
        Collect();
    }

    private static void Clear()
    {
        _frame = 0;
        Commands.Clear();
        Labels.Clear();
        Uniforms.Clear();
    }

    private static void Watch(Sample sample)
    {
        var ended = new long[sample.Fences.Length + 1];
        long started = Stopwatch.GetTimestamp();
        for (int i = 0; i < ended.Length && !sample.TimedOut; i++)
        {
            nint fence = i == 0 ? sample.PreviousFence : sample.Fences[i - 1];
            long waiting = Stopwatch.GetTimestamp();
            while (fence != 0 && !Sdl3Native.SDL_QueryGPUFence(sample.Device, fence))
            {
                if (Stopwatch.GetElapsedTime(started).TotalMilliseconds > GiveUpMs)
                {
                    sample.TimedOut = true;
                    break;
                }
                if (Stopwatch.GetElapsedTime(waiting).TotalMilliseconds > 10.0) Thread.Sleep(1);
                else Thread.SpinWait(40);
            }
            ended[i] = fence == 0 ? 0 : Stopwatch.GetTimestamp();
        }
        sample.Ended = ended;
        sample.Finished = true;
    }

    private static void Collect()
    {
        if (_pending is not { Finished: true } sample)
            return;
        _pending = null;
        if (sample.PreviousFence != 0)
            Sdl3Native.SDL_ReleaseGPUFence(sample.Device, sample.PreviousFence);
        foreach (nint fence in sample.Fences)
        {
            if (fence != 0)
                Sdl3Native.SDL_ReleaseGPUFence(sample.Device, fence);
        }
        if (!sample.TimedOut)
            Add(sample.Playing, StepTimes(sample.Labels, sample.Submitted, sample.Ended, Stopwatch.Frequency));
    }

    internal static Dictionary<string, double> StepTimes(
        IReadOnlyList<string> labels, IReadOnlyList<long> submitted, IReadOnlyList<long> ended, long frequency)
    {
        var steps = new Dictionary<string, double>(StringComparer.Ordinal);
        for (int i = 0; i < labels.Count; i++)
        {
            long ticks = Math.Max(0, ended[i + 1] - Math.Max(ended[i], submitted[i]));
            steps[labels[i]] = steps.GetValueOrDefault(labels[i]) + ticks * 1000.0 / frequency;
        }
        return steps;
    }

    internal static void Add(bool playing, Dictionary<string, double> steps)
    {
        var totals = playing ? Playing : Paused;
        double frameMs = 0;
        foreach (var (label, ms) in steps)
        {
            frameMs += ms;
            var entry = totals.Steps.GetValueOrDefault(label);
            totals.Steps[label] = (entry.Ms + ms, Math.Max(entry.WorstMs, ms));
        }
        totals.Frames++;
        totals.Ms += frameMs;
        totals.WorstMs = Math.Max(totals.WorstMs, frameMs);
    }

    public static void Flush(Action<string> write)
    {
        Report(Playing, "playing");
        Report(Paused, "paused");

        void Report(Totals totals, string state)
        {
            if (totals.Frames == 0)
                return;
            var ordered = totals.Steps.OrderByDescending(static step => step.Value.Ms).ToArray();
            var parts = ordered.Take(MaxReported)
                .Select(step => string.Create(CultureInfo.InvariantCulture,
                    $"{step.Key} {step.Value.Ms / totals.Frames:F2} (worst {step.Value.WorstMs:F1})"))
                .ToList();
            if (ordered.Length > MaxReported)
                parts.Add(string.Create(CultureInfo.InvariantCulture,
                    $"other {ordered.Skip(MaxReported).Sum(static step => step.Value.Ms) / totals.Frames:F2}"));
            write(string.Create(CultureInfo.InvariantCulture,
                $"GPU time while {state}: {totals.Ms / totals.Frames:F1} ms/frame (worst {totals.WorstMs:F0}) over {totals.Frames} sampled frames: {string.Join(", ", parts)}"));
            totals.Frames = 0;
            totals.Ms = 0;
            totals.WorstMs = 0;
            totals.Steps.Clear();
        }
    }
}
