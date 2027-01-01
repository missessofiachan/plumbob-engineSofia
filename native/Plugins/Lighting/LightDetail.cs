namespace Local.Lighting;

// Lowers the lighting resolution while the game runs slowly.
internal sealed class LightDetail
{
    private const int Usual = 4;
    private const float Slow = 0.040f;
    private const float Fast = 0.022f;
    private const int SlowFrames = 30;
    private const int FastFrames = 90;

    private float _frame = 0.016f;
    private int _slow;
    private int _fast;

    public bool Reduced { get; private set; }

    public void Frame(float seconds, bool cameraCut, bool sunMoved)
    {
        if (seconds is > 0.002f and < 1f)
        {
            _frame += (MathF.Min(seconds, 0.25f) - _frame) * 0.12f;
            _slow = _frame > Slow ? _slow + 1 : 0;
            _fast = _frame < Fast ? _fast + 1 : 0;
        }

        // A change of detail redraws all light, so it waits for a moment when the light changes anyway.
        if (_slow >= SlowFrames && (cameraCut || sunMoved))
            Reduced = true;
        else if (_fast >= FastFrames && cameraCut)
            Reduced = false;
    }

    // Screen pixels per light sample.
    public static int Scale(bool reduced, float zoom) =>
        reduced && zoom * 3f >= Usual + 1 ? Usual + 1 : Usual;
}
