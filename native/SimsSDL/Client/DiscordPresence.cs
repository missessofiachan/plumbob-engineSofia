using DiscordRPC;
using DiscordRPC.IO;
using SimsSDL.Core;

namespace SimsSDL.Client;

/// <summary>What the player is doing, as Discord should describe it.</summary>
internal readonly record struct DiscordActivity(string? Details, string? State = null, bool DetailsInStatus = false)
{
    public static DiscordActivity GameOnly => new(null);

    private const int MaxLength = 128;

    // Discord rejects a whole activity when either line is a single character or too long.
    private static string? Line(string? text)
    {
        text = text?.Trim();
        if (text is not { Length: >= 2 }) return null;
        if (text.Length <= MaxLength) return text;
        int end = char.IsHighSurrogate(text[MaxLength - 1]) ? MaxLength - 1 : MaxLength;
        return text[..end];
    }

    // Only the engine's own words are translated; names go in afterwards, as the player wrote them.
    private static string? Line(string words, string name) => Line(string.Format(UiText.T(words), name));

    public static DiscordActivity Map(string place) => new(Line("Viewing {0}", place));

    public static DiscordActivity CreatingFamily(string town) => new(UiText.T("Creating a family"), Line(town));

    public static DiscordActivity Lot(string? family, string place, bool building)
    {
        if (building) return new(Line("Building in {0}", place));
        // Discord writes "Playing" before the details in the member list.
        return string.IsNullOrWhiteSpace(family)
            ? new(Line("Playing in {0}", place))
            : new(Line("The {0} family", family.Trim()), Line(place), DetailsInStatus: true);
    }

    /// <summary>The name of the map with this mode; the player's own neighborhood goes by its town name.</summary>
    public static string Place(int mapMode, string town) => mapMode switch
    {
        2 => UiText.T("Downtown"),
        3 => UiText.T("Vacation Island"),
        4 => UiText.T("Old Town"),
        5 => UiText.T("Studio Town"),
        7 => UiText.T("Magic Town"),
        _ => town,
    };

    /// <summary>The town's name as the player wrote it, or the translated default when it was never named.</summary>
    public static string Town(int neighborhood, string name) =>
        name == SaveManager.DefaultNeighborhoodName(neighborhood) ? UiText.T(name) : name;
}

/// <summary>
/// The Discord client reconnects on a background thread.
/// </summary>
internal sealed class DiscordPresence : IDisposable
{
    /// <summary>
    /// The application ID from https://discord.com/developers/applications. It is public, not a secret. The application's
    /// name is the game name Discord shows. While this is empty, the feature and its options page stay hidden.
    /// </summary>
    private const string ReleaseApplicationId = "1588368104600248433";

    /// <summary>The key of the picture uploaded under Rich Presence, Art Assets for that application.</summary>
    private const string LargeImage = "plumbob";

    private readonly DiscordRpcClient _client;
    private readonly Timestamps _started = Timestamps.Now;
    private DiscordActivity? _shown;

    /// <summary>The application ID in use, or null when there is none. SIMS_DISCORD_APP_ID overrides it for testing.</summary>
    public static string? ApplicationId { get; } =
        ParseApplicationId(Environment.GetEnvironmentVariable("SIMS_DISCORD_APP_ID") ?? ReleaseApplicationId);

    public static bool Available => ApplicationId is not null;

    internal static string? ParseApplicationId(string? text) =>
        text?.Trim() is { Length: >= 17 and <= 20 } id && id.All(char.IsAsciiDigit) ? id : null;

    public DiscordPresence(string applicationId, INamedPipeClient? pipe = null)
    {
        _client = new DiscordRpcClient(applicationId, client: pipe);
        _client.OnReady += static (_, _) => AppLog.Info("Discord connected.");
        _client.OnError += static (_, error) => AppLog.Warn($"Discord: {error.Message}");
        _client.Initialize();
    }

    public void Show(DiscordActivity activity)
    {
        if (_shown == activity) return;
        _shown = activity;
        _client.SetPresence(new RichPresence
        {
            Details = activity.Details,
            State = activity.State,
            StatusDisplay = activity.DetailsInStatus && activity.Details is not null
                ? StatusDisplayType.Details : StatusDisplayType.Name,
            Timestamps = activity == DiscordActivity.GameOnly ? null : _started,
            Assets = new Assets { LargeImageKey = LargeImage, LargeImageText = "Plumbob Engine" },
        });
    }

    public void Dispose() => _client.Dispose();
}
