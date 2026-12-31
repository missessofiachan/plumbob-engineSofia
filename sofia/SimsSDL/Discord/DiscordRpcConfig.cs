namespace Sofia.Discord;

public sealed record DiscordRpcConfig
{
    public bool Enabled { get; init; } = true;
    public string ApplicationId { get; init; } = "1588223431621480519";
    public bool ShowSimDetails { get; init; } = true;
    public bool ShowPlumbobMood { get; init; } = true;
    public bool ShowElapsedTime { get; init; } = true;
    public bool PreferSeasonArt { get; init; }
    public bool DebugLogging { get; init; }
}
