using System.Diagnostics;
using System.Text.Json;
using SimsSDL.Client;
using SimsSDL.UI;
using Sofia.Discord;

namespace SimsSDL;

internal sealed partial class LiveController
{
    internal DiscordRichPresenceService? DiscordPresence { get; set; }
    private long _nextDiscordSample;
    private int _discordNeighborhood = -1;
    private readonly Dictionary<int, (string? Family, string? Address, bool Residential, bool Occupied)> _discordLots = [];
    private IReadOnlyList<OriginalNeighborhoodOverlay.Manifest.Entry>? _discordMapEntries;
    private int _discordSeasonHouse;
    private string? _discordSeason;
    private string? _discordWeather;

    private void UpdateDiscordPresence(bool force = false)
    {
        if (DiscordPresence is not { } service) return;
        long now = Stopwatch.GetTimestamp();
        if (!force && now < _nextDiscordSample) return;
        _nextDiscordSample = now + Stopwatch.Frequency;
        try
        {
            var config = new DiscordRpcConfig { Enabled = Ui.OptionsPanel.PlayOptions.DiscordPresence };
            if (Options.DiscordRpcDebug) config = config with { DebugLogging = true };
            service.Update(SampleDiscordPresence(), config);
        }
        catch (Exception error) when (error is not OutOfMemoryException)
        {
            AppLog.WriteExceptionOnce("Discord presence sampling", error);
        }
    }

    private DiscordPresenceSnapshot SampleDiscordPresence()
    {
        if (_discordNeighborhood != _currentNeighborhood)
        {
            _discordNeighborhood = _currentNeighborhood;
            _discordLots.Clear();
            _discordMapEntries = null;
        }
        if (Ui.Neighborhood is { } map && !ReferenceEquals(_discordMapEntries, map.HouseEntries))
        {
            _discordMapEntries = map.HouseEntries;
            foreach (var entry in map.HouseEntries)
                _discordLots[entry.House] = (entry.FamilyName, map.HouseAddress(entry), entry.Residential, entry.Occupied);
        }
        var mode = Ui.Loading || _loadingNeighborhood || _openingNeighborhoodLot || _switchingLot
            ? PresenceMode.Loading
            : Ui.HouseholdCreation is not null ? PresenceMode.CreateFamily
            : Ui.Neighborhood is not null || !Ui.ShowsLot ? PresenceMode.Neighborhood
            : Ui.BuildMode ? PresenceMode.Build
            : Ui.BuyMode ? PresenceMode.Buy : PresenceMode.Live;
        int districtMode = Ui.Neighborhood?.Mode ?? (_currentHouse switch
        {
            >= 21 and <= 30 => 2,
            >= 40 and <= 49 => 3,
            >= 81 and <= 89 => 5,
            >= 90 and <= 99 => 7,
            _ => _lastNeighborhoodMode is 1 or 4 ? _lastNeighborhoodMode.Value : 1,
        });
        var (district, asset) = districtMode switch
        {
            2 => ("Downtown", "hood_downtown"),
            3 => ("Vacation Island", "hood_vacation"),
            4 => ("Old Town", "hood_oldtown"),
            5 => ("Studio Town", "hood_studiotown"),
            7 => ("Magic Town", "hood_magictown"),
            _ => ($"Neighborhood {_currentNeighborhood}", "hood_neighborhood"),
        };
        var state = Ui.Gameplay.State;
        var selected = mode is PresenceMode.Live or PresenceMode.Buy or PresenceMode.Build ? state?.Selected : null;
        string? motives = selected is null ? null : LowestDiscordMotives(selected.Motives);
        _discordLots.TryGetValue(_currentHouse ?? 0, out var lot);
        _discordLots.TryGetValue(HomeLotHouse ?? 0, out var homeLot);
        bool visiting = HomeLotHouse is > 0 && _currentHouse is > 0 && HomeLotHouse != _currentHouse
            && lot.Residential && lot.Occupied;
        string? season = _discordSeasonHouse == _currentHouse ? _discordSeason : null;
        string? weather = _discordSeasonHouse == _currentHouse ? _discordWeather : null;
        if (_fanWeather.IconSeason is int fanSeason)
        {
            season = new[] { "Summer", "Autumn", "Winter", "Spring" }[fanSeason];
            weather = _fanWeather.PresenceWeather;
        }
        return new DiscordPresenceSnapshot(
            mode, district, asset,
            FamilyName: Ui.HouseholdCreation?.FamilyName ?? (visiting ? lot.Family : homeLot.Family ?? lot.Family), Funds: state?.Budget, SimId: selected?.Id,
            SimName: selected?.Name, Action: selected?.Actions.FirstOrDefault(action => action.Active && action.Visible)?.Name,
            Mood: selected?.Mood, LowestMotives: motives,
            Career: selected?.Career?.Title, CareerLevel: selected?.Career?.Level,
            Floor: Renderer.ViewLevel, HouseholdSize: state?.Sims.Count(sim => sim.Household),
            FamilyCount: Ui.Neighborhood?.Families.Count, LotAddress: lot.Address,
            LotValue: state?.Budget is int budget && Ui.BudgetReportValues is { } report ? report.NetWorth - budget : null,
            Day: state?.Day, Time: state is null ? null : $"{state.Hours:00}:{state.Minutes:00}",
            Season: season, Weather: weather, Paused: Renderer.Speed == 0, Visiting: visiting,
            Emergency: mode == PresenceMode.Live && state?.HasFire == true ? PresenceEmergency.Fire : PresenceEmergency.None);
    }

    internal static string LowestDiscordMotives(IReadOnlyDictionary<string, int> motives) => string.Join(" & ", motives
        .Where(item => item.Value < 0 && SimsSDL.Core.OriginalGameplayLayout.Motives.Contains(item.Key, StringComparer.OrdinalIgnoreCase))
        .OrderBy(item => item.Value).ThenBy(item => item.Key, StringComparer.Ordinal)
        .Take(2).Select(item => item.Key));

    private void CaptureDiscordPluginState(JsonElement payload)
    {
        if (DiscordPresence is null || !payload.TryGetProperty("states", out var states)
            || states.ValueKind != JsonValueKind.Array) return;
        foreach (var item in states.EnumerateArray())
        {
            if (!item.TryGetProperty("packId", out var id) || id.GetString() != "local.seasons"
                || !item.TryGetProperty("data", out var data) || data.GetString() is not { } encoded)
                continue;
            try
            {
                using var document = JsonDocument.Parse(Convert.FromBase64String(encoded));
                var root = document.RootElement;
                bool active = root.TryGetProperty("Active", out var activeValue) && activeValue.ValueKind == JsonValueKind.True;
                _discordSeasonHouse = active && root.TryGetProperty("House", out var house) && house.TryGetInt32(out int number) ? number : 0;
                _discordSeason = active && root.TryGetProperty("Season", out var season) && season.TryGetInt32(out int index) && index is >= 0 and < 4
                    ? new[] { "Spring", "Summer", "Autumn", "Winter" }[index] : null;
                _discordWeather = active && root.TryGetProperty("WeatherTooltip", out var weather) && weather.ValueKind == JsonValueKind.String
                    ? weather.GetString() : null;
            }
            catch (Exception error) when (error is FormatException or JsonException or InvalidOperationException)
            {
                AppLog.Warn($"Discord Seasons state: {error.Message}");
                _discordSeasonHouse = 0;
                _discordSeason = _discordWeather = null;
            }
        }
    }
}
