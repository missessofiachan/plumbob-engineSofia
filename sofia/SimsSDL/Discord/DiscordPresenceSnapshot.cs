namespace Sofia.Discord;

internal enum PresenceMode { Menu, Loading, Neighborhood, CreateFamily, Live, Build, Buy }
internal enum PresenceEmergency { None, Fire, Burglar, Grim }

internal sealed record DiscordPresenceSnapshot(
    PresenceMode Mode,
    string District,
    string DistrictAsset,
    string? FamilyName = null,
    int? Funds = null,
    int? SimId = null,
    string? SimName = null,
    string? Action = null,
    int? Mood = null,
    string? LowestMotives = null,
    string? Career = null,
    int? CareerLevel = null,
    int? Floor = null,
    int? HouseholdSize = null,
    int? FamilyCount = null,
    string? LotAddress = null,
    int? LotValue = null,
    int? Day = null,
    string? Time = null,
    string? Season = null,
    string? Weather = null,
    bool Paused = false,
    bool Visiting = false,
    PresenceEmergency Emergency = PresenceEmergency.None);
