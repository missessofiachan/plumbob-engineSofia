using System.Globalization;
using System.Text;

namespace Sofia.Discord;

internal sealed record DiscordActivity(
    string Details, string State, string LargeImage, string LargeText,
    string SmallImage, string SmallText, long? Start);

internal static class DiscordPresenceFormatter
{
    // Empty sends uploaded asset keys. tools/discord-assets/build_assets.py --github-raw-base rewrites it.
    private const string AssetBaseUrl = "";

    internal static string Asset(string key, string baseUrl) =>
        baseUrl.Length == 0 ? key : $"{baseUrl}/{key}.png";

    private static readonly int[] Boundaries = [-55, -15, 25, 75];
    private static readonly string[] MoodKeys =
        ["plumbob_red", "plumbob_orange", "plumbob_yellow", "plumbob_green", "plumbob_bright_green"];
    private static readonly string[] MoodLabels =
        ["Red • Critical", "Orange • Stressed", "Yellow • Doing Okay", "Green • Happy", "Bright Green • Ecstatic"];

    internal static int MoodTier(int mood, int? previous)
    {
        int tier = 0;
        while (tier < Boundaries.Length && mood >= Boundaries[tier]) tier++;
        if (previous is null or < 0 or > 4) return tier;
        int old = previous.Value;
        if (tier > old && mood < Boundaries[old] + 3) return old;
        if (tier < old && mood >= Boundaries[old - 1] - 3) return old;
        return tier;
    }

    internal static string Clamp(string? value, string fallback)
    {
        var runes = new List<Rune>();
        int bytes = 0;
        bool truncated = false;
        foreach (Rune rune in (value ?? "").EnumerateRunes())
        {
            if (Rune.IsControl(rune)) continue;
            if (bytes + rune.Utf8SequenceLength > 128)
            {
                truncated = true;
                break;
            }
            bytes += rune.Utf8SequenceLength;
            runes.Add(rune);
        }
        if (truncated)
        {
            while (bytes > 125)
            {
                bytes -= runes[^1].Utf8SequenceLength;
                runes.RemoveAt(runes.Count - 1);
            }
            runes.Add(new Rune('…'));
        }
        string result = string.Concat(runes).Trim();
        return Encoding.UTF8.GetByteCount(result) >= 2 ? result : fallback;
    }

    internal static string PresentDiscordAction(string? action)
    {
        string text = (action ?? "").Trim();
        if (text.Length == 0) return "Currently living life";

        while (text.Length > 1 && (text[0] == '-' || text[0] == '•' || text[0] == '—'))
            text = text.TrimStart('-', '•', '—', ' ');
        if (text.StartsWith("Currently ", StringComparison.OrdinalIgnoreCase))
            text = text[..1].ToUpperInvariant() + text[1..];
        else
        {
            int split = text.IndexOfAny([' ', '\t', '\n']);
            string verb = split < 0 ? text : text[..split];
            string remainder = split < 0 ? "" : text[split..].TrimStart();
            string gerund = ToGerund(verb);
            text = remainder.Length == 0 ? gerund : $"{gerund} {remainder}";
        }

        text = text.Length == 1
            ? text.ToLowerInvariant()
            : char.ToLowerInvariant(text[0]) + text[1..];
        return text.StartsWith("currently ", StringComparison.OrdinalIgnoreCase)
            ? text[..1].ToUpperInvariant() + text[1..]
            : $"Currently {text}";
    }

    private static string ToGerund(string verb)
    {
        if (verb.Length == 0) return verb;

        string lower = verb.ToLowerInvariant();
        string gerund = lower switch
        {
            "be" => "being",
            "have" => "having",
            "go" => "going",
            "do" => "doing",
            "die" => "dying",
            "lie" => "lying",
            "tie" => "tying",
            "see" => "seeing",
            "begin" => "beginning",
            "run" => "running",
            "swim" => "swimming",
            "sit" => "sitting",
            "stop" => "stopping",
            "chat" => "chatting",
            "program" => "programming",
            _ => null!,
        };
        if (gerund is not null) return gerund;

        if (lower.EndsWith("ing", StringComparison.Ordinal))
            return lower;
        if (lower.EndsWith("ie", StringComparison.Ordinal))
            return lower[..^2] + "ying";
        if (lower.EndsWith("ee", StringComparison.Ordinal) ||
            lower.EndsWith("ye", StringComparison.Ordinal) ||
            lower.EndsWith("oe", StringComparison.Ordinal))
            return lower + "ing";
        if (lower.EndsWith('e'))
            return lower[..^1] + "ing";
        if (ShouldDoubleFinalConsonant(lower))
            return lower + lower[^1] + "ing";
        return lower + "ing";
    }

    private static bool ShouldDoubleFinalConsonant(string verb)
    {
        if (verb.Length < 3) return false;
        char final = verb[^1];
        if (!char.IsLetter(final) || "aeiou".Contains(final)) return false;
        char previous = verb[^2];
        char beforePrevious = verb[^3];
        return "aeiou".Contains(previous) && !"aeiou".Contains(beforePrevious);
    }

    internal static DiscordActivity Format(DiscordPresenceSnapshot snapshot, DiscordRpcConfig config, int? moodTier, long started)
    {
        bool privateDetails = config.ShowSimDetails;
        string district = Clamp(snapshot.District, "Neighborhood");
        string family = privateDetails && !string.IsNullOrWhiteSpace(snapshot.FamilyName)
            ? $"The {snapshot.FamilyName} Family" : "The Sims";
        string funds = privateDetails && snapshot.Funds is int amount
            ? $"§{amount.ToString("N0", CultureInfo.InvariantCulture)}" : "";
        string image = snapshot.DistrictAsset;
        string details;
        string state;
        string largeText;
        switch (snapshot.Mode)
        {
            case PresenceMode.Neighborhood:
                details = $"Browsing {district}";
                state = snapshot.FamilyCount is int count ? $"{count} Families" : "Choosing a household";
                if (!string.IsNullOrWhiteSpace(snapshot.Season)) state += $" • {snapshot.Season}";
                largeText = $"Choosing a household in {district}";
                break;
            case PresenceMode.CreateFamily:
                details = "Create-a-Family";
                state = privateDetails && !string.IsNullOrWhiteSpace(snapshot.FamilyName)
                    ? $"Designing the {snapshot.FamilyName} Family" : "Creating a new household";
                image = "mode_cas";
                largeText = "CAS Editor • Plumbob Engine";
                break;
            case PresenceMode.Live:
                details = snapshot.Visiting
                    ? privateDetails && family != "The Sims" ? $"Visiting {family}" : "Visiting a Neighbor"
                    : snapshot.DistrictAsset != "hood_neighborhood"
                        ? privateDetails && family != "The Sims" ? $"{district} • {family}" : district
                        : string.IsNullOrEmpty(funds) ? family : $"{family} • {funds}";
                state = snapshot.Emergency switch
                {
                    PresenceEmergency.Fire => "House Fire!",
                    PresenceEmergency.Burglar => "Burglar on Lot!",
                    PresenceEmergency.Grim => "Grim Reaper on Lot",
                    _ when privateDetails && !string.IsNullOrWhiteSpace(snapshot.SimName) =>
                        $"{snapshot.SimName} — {PresentDiscordAction(snapshot.Action)}",
                    _ => "Live Mode",
                };
                if (snapshot.Paused) state += " (Paused)";
                if (config.PreferSeasonArt && snapshot.Season is { } season)
                    image = season.ToLowerInvariant() switch
                    {
                        "spring" => "season_spring", "summer" => "season_summer",
                        "autumn" or "fall" => "season_autumn", "winter" => "season_winter",
                        _ => image,
                    };
                largeText = string.Join(" • ", new[]
                {
                    privateDetails ? snapshot.LotAddress : null,
                    snapshot.Day is int day ? $"Day {day}" : null, snapshot.Time,
                    snapshot.Season, snapshot.Weather,
                    snapshot.HouseholdSize is int size ? $"{size} Sims" : null,
                }.Where(static item => !string.IsNullOrWhiteSpace(item)));
                break;
            case PresenceMode.Build:
            case PresenceMode.Buy:
                string mode = snapshot.Mode == PresenceMode.Build ? "Build Mode" : "Buy Mode";
                details = privateDetails && family != "The Sims" ? $"{mode} • {family}" : mode;
                state = string.Join(" • ", new[]
                {
                    snapshot.Floor is int floor ? $"Floor {floor}" : null,
                    string.IsNullOrEmpty(funds) ? null : funds,
                }.Where(static item => item is not null));
                image = snapshot.Mode == PresenceMode.Build ? "mode_build" : "mode_buy";
                largeText = privateDetails
                    ? string.Join(" • ", new[] { snapshot.LotAddress, snapshot.LotValue is int value ? $"Lot Value: §{value:N0}" : null }
                        .Where(static item => !string.IsNullOrWhiteSpace(item)))
                    : mode;
                break;
            default:
                details = "The Sims";
                state = snapshot.Mode == PresenceMode.Loading ? "Loading • Plumbob Engine" : "Main Menu • Plumbob Engine";
                image = "sims1_logo";
                largeText = "The Sims • Plumbob Engine";
                break;
        }
        string smallImage = "plumbob_idle";
        string smallText = snapshot.Mode == PresenceMode.CreateFamily ? "Picking outfits & personality" : "The Sims • Plumbob Engine";
        if (config.ShowPlumbobMood)
        {
            if (snapshot.Emergency != PresenceEmergency.None)
            {
                (smallImage, smallText) = snapshot.Emergency switch
                {
                    PresenceEmergency.Fire => ("plumbob_fire", "House Fire on Lot!"),
                    PresenceEmergency.Burglar => ("plumbob_burglar", "Burglar Spotted!"),
                    _ => ("plumbob_grim", "The Grim Reaper is here"),
                };
            }
            else if (moodTier is >= 0 and <= 4 && snapshot.Mood.HasValue)
            {
                smallImage = MoodKeys[moodTier.Value];
                smallText = $"Plumbob: {MoodLabels[moodTier.Value]}";
                if (moodTier <= 1 && !string.IsNullOrWhiteSpace(snapshot.LowestMotives))
                    smallText += $" • Needs {snapshot.LowestMotives}";
                else if (privateDetails && moodTier >= 3 && !string.IsNullOrWhiteSpace(snapshot.Career))
                    smallText += snapshot.CareerLevel is int level
                        ? $" • {snapshot.Career} (Lv. {level})" : $" • {snapshot.Career}";
            }
            if (snapshot.Mode is PresenceMode.Menu or PresenceMode.Loading) smallText = "Sul Sul!";
        }
        return new(
            Clamp(details, "The Sims"), Clamp(state, "Plumbob Engine"),
            Asset(Clamp(image, "sims1_logo"), AssetBaseUrl), Clamp(largeText, "The Sims • Plumbob Engine"),
            Asset(Clamp(smallImage, "plumbob_idle"), AssetBaseUrl), Clamp(smallText, "The Sims • Plumbob Engine"),
            config.ShowElapsedTime && !snapshot.Paused ? started : null);
    }
}
