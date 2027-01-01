using System.Diagnostics;
using SimsSDL.Client;

namespace SimsSDL;

internal sealed partial class LiveController
{
    private DiscordPresence? _discord;
    private bool _discordFailed;
    private long _nextDiscordUpdate;
    private (int Neighborhood, string Name)? _discordTown;
    private (int House, string? Family)? _discordLot;

    // Automated runs never report to Discord.
    private bool DiscordAllowed => DiscordPresence.Available && !_discordFailed
        && Options is { Script: null, Png: null, RecordManifest: null, AnswerDialogs: false }
        && Ui.OptionsPanel.PlayOptions.DiscordPresence;

    private void UpdateDiscordPresence()
    {
        long now = Stopwatch.GetTimestamp();
        if (now < _nextDiscordUpdate) return;
        _nextDiscordUpdate = now + Stopwatch.Frequency;
        if (!DiscordAllowed)
        {
            StopDiscordPresence();
            return;
        }

        try
        {
            var current = Ui.OptionsPanel.PlayOptions.DiscordGameplayDetails ? CurrentDiscordActivity() : DiscordActivity.GameOnly;
            if (current is not { } activity) return;
            _discord ??= new DiscordPresence(DiscordPresence.ApplicationId!);
            _discord.Show(activity);
        }
        catch (Exception error)
        {
            _discordFailed = true;
            AppLog.Warn($"Discord is off for this session: {error}");
            StopDiscordPresence();
        }
    }

    private void StopDiscordPresence()
    {
        var discord = _discord;
        _discord = null;
        try { discord?.Dispose(); }
        catch (Exception error) { AppLog.Warn($"Discord: {error.Message}"); }
    }

    /// <summary>What to show now, or null to leave the last activity up while something loads.</summary>
    private DiscordActivity? CurrentDiscordActivity()
    {
        if (Ui.Loading || _switchingLot) return null;
        string town = DiscordActivity.Town(_currentNeighborhood, DiscordTownName());
        if (Ui.HouseholdCreation is not null) return DiscordActivity.CreatingFamily(town);
        if (Ui.Neighborhood is { } map) return DiscordActivity.Map(DiscordActivity.Place(map.Mode, town));
        if (_currentHouse is not > 0 || _discordLot is not { } lot || lot.House != _currentHouse) return null;
        int mode = AwayLotLocks.ReturnNeighborhoodMode(lot.House, homeHouse: null, simlessBuildMode: true, lastNeighborhoodMode: null);
        return DiscordActivity.Lot(lot.Family, DiscordActivity.Place(mode, town), SimlessBuildMode);
    }

    // The map knows the town's name, but it is gone once a lot is open and a lot can also open without it.
    private string DiscordTownName()
    {
        if (Ui.Neighborhood is { } map && map.Neighborhood == _currentNeighborhood)
            _discordTown = (_currentNeighborhood, map.TownName(_currentNeighborhood));
        else if (_discordTown?.Neighborhood != _currentNeighborhood)
            _discordTown = (_currentNeighborhood, SaveManager.NeighborhoodName(
                Options.Game ?? Content.Root, Options.DataRoot ?? Workspace, Options.Profile, _currentNeighborhood));
        return _discordTown!.Value.Name;
    }
}
