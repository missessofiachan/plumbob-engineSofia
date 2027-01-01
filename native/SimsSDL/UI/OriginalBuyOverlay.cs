using System.Globalization;
using System.Numerics;
using SimsSDL;

namespace SimsSDL.UI;

public sealed partial class OriginalBuyOverlay
{
    public abstract record Action
    {
        private protected Action() { }

        public sealed record Category(int Value) : Action;
        public sealed record FunctionCategory(int Index) : Action;
        public sealed record FunctionSubsort(int Index) : Action;
        public sealed record FunctionBack : Action
        {
            public static readonly FunctionBack Instance = new();
        }
        public sealed record Room(int Index) : Action;
        public sealed record SubSort(int Index) : Action;
        public sealed record Back : Action
        {
            public static readonly Back Instance = new();
        }
        public sealed record Page(int Offset) : Action;
        public sealed record Select(uint Guid) : Action;
        public sealed record PluginTab(string PackId, string TabId) : Action;
        public sealed record PluginCollection(string PackId, string TabId, string CollectionId) : Action;
        public sealed record ExitPluginView : Action
        {
            public static readonly ExitPluginView Instance = new();
        }
    }

    private readonly SimsBitmapFont _clockFont;
    private readonly SimsBitmapFont _tooltipFont;
    private readonly OriginalGameplayOverlay.Image[] _buttons;
    private sealed record GroupArt(IReadOnlyList<BuyGroup> Groups, OriginalGameplayOverlay.Image[] Buttons, OriginalGameplayOverlay.Image[] Backs, OriginalGameplayOverlay.Image[] SubSorts);
    private readonly IReadOnlyDictionary<BuyCatalogLot, GroupArt> _groupArt;
    private readonly OriginalGameplayOverlay.Image[][] _functionSubSortButtons;
    private readonly OriginalGameplayOverlay.Image[] _functionBackButtons;
    private readonly OriginalUIStrings _strings;
    private readonly OriginalGameplayOverlay.Image _frame;
    private readonly OriginalGameplayOverlay.Image _vectorFrame;
    internal OriginalGameplayOverlay.Image ActiveFrame => SimsBitmapFont.SharpTextEnabled ? _vectorFrame : _frame;
    private readonly OriginalGameplayOverlay.Image _unknown;
    private readonly OriginalGameplayOverlay.Image _previous;
    private readonly OriginalGameplayOverlay.Image _next;
    private readonly OriginalGameplayOverlay.Image? _pluginCategoryIcon;

    private List<OriginalGameplayOverlay.Image?> _icons = [];
    private List<OriginalGameplayOverlay.Image?> _previews = [];
    private readonly Dictionary<string, OriginalGameplayOverlay.Image> _priceTips = new(StringComparer.Ordinal);
    private readonly Dictionary<string, OriginalGameplayOverlay.Image> _pluginTextCache = new(StringComparer.Ordinal);
    private List<OriginalGameplayOverlay.Part> _footer = [];
    private string _statusKey = string.Empty;
    private (string Clock, string Money)? _pendingStatus;

    private IReadOnlyList<BuyCatalogPluginView> _pluginViews = [];
    private int _pluginScrollOffset;
    private const int MaxDisplayedPluginViews = 6;
    private int DisplayedPluginViewCount => Math.Min(_pluginViews.Count, MaxDisplayedPluginViews);

    public IReadOnlyList<BuyCatalogPluginView> PluginViews => _pluginViews;
    public BuyCatalogPluginView? ActivePluginView { get; private set; }
    public string? ActivePluginCollectionId { get; private set; }
    public bool PluginViewMode => ActivePluginView is not null;

    public UIDevice Device { get; }
    public SimsBitmapFont Font { get; }
    public CGPoint? HoveredPoint { get; private set; }
    public BuyCatalogPage? Page { get; private set; }
    public int Category { get; private set; }

    public BuyCatalogLot Lot { get; private set; }
    public bool RoomMode { get; private set; }
    public int Room { get; private set; }

    public bool SubSorting { get; private set; }
    public int SubSort { get; private set; }
    public bool FunctionSubSorting { get; private set; }
    public int FunctionCategory { get; private set; }
    public int FunctionSubsort { get; private set; } = 7;

    public BuySelection Selection { get; } = new();
    internal CatalogFinishes? Finishes { get; set; }

    internal OriginalGameplayOverlay.Part? FinishIcon(uint guid) =>
        Selection.Target is { IsCatalog: true, Finish: > 0 } target && target.CatalogGuid == guid &&
        Finishes?.Guid == guid ? Finishes.Preview(target.Finish) : null;

    internal CGRect? TileFor(CGSize canvas, uint guid)
    {
        if (Page is not { } page) return null;
        int count = Math.Min(page.Items.Count, OriginalBuyLayout.Capacity(canvas, DisplayedPluginViewCount));
        for (int i = 0; i < count; i++)
            if (page.Items[i].Guid == guid) return OriginalBuyLayout.Thumbnail(i, canvas, DisplayedPluginViewCount);
        return null;
    }

    public uint? Selected =>
        Selection.Target is { IsCatalog: true } target ? target.CatalogGuid : null;

    public int Direction => Selection.Direction;

    public BuyCatalogPage.Item? SelectedItem =>
        Selected is { } guid ? Page?.Items.FirstOrDefault(item => item.Guid == guid) : null;

    private readonly ClassicControlPanel _panel;

    private PanelIcon FunctionIcon(int index) => PanelIcon.Strip(OriginalBuyLayout.Positions[index], _buttons[index].Size, 33);

    internal SimsNative.Plugins.PluginWindow Definition() => _panel.Definition(layout =>
    {
        for (int i = 0; i < _buttons.Length; i++)
        {
            string category = OriginalBuyLayout.Categories[i];
            FunctionIcon(i).Place(layout, "category." + category.ToLowerInvariant(), category, "UIGraphics/cpanel/Catalog/BuyF" + category + ".bmp");
        }
        _panel.PlaceCatalog(layout, OriginalBuyLayout.Grid(layout.Size), _previous, _next);
    });

    public OriginalBuyOverlay(GameContent content, SimsBitmapFont font, UIDevice device, OriginalUIStrings strings)
    {
        _panel = new(content, device, SimsVectorUiKit.ModePatchKind.Buy);
        ArgumentNullException.ThrowIfNull(content);
        ArgumentNullException.ThrowIfNull(strings);

        Device = device;
        Font = font;
        _clockFont = TryLoadFont(content, "UIGraphics/Fonts/variablesans_08.ffn") ?? font;
        _tooltipFont = TryLoadFont(content, "UIGraphics/Fonts/variablesans_07.ffn") ?? font;
        _strings = strings;

        OriginalGameplayOverlay.Image LoadBitmap(string path)
        {
            var pixels = new SimsBitmap(content.Read("UIGraphics/cpanel/" + path));
            return OriginalGameplayOverlay.CreateImage(device, pixels.Width, pixels.Height, pixels.Rgba, magenta: true);
        }


        LoadFolderArt(content);

        _buttons = new OriginalGameplayOverlay.Image[OriginalBuyLayout.Categories.Count];
        for (int i = 0; i < OriginalBuyLayout.Categories.Count; i++)
            _buttons[i] = _panel.LoadIcon(device, "Catalog/BuyF" + OriginalBuyLayout.Categories[i] + ".bmp", "BuyF" + OriginalBuyLayout.Categories[i]);

        OriginalGameplayOverlay.Image LoadBackButton(string path, string glyphStem)
        {
            var pixels = new SimsBitmap(content.Read("UIGraphics/cpanel/" + path));
            if (SimsBitmapFont.SharpTextEnabled)
                return SimsVectorUiKit.ToOverlayImage(SvgIconRenderer.RenderBackButtonStrip(glyphStem, Math.Max(1, pixels.Width / 4), pixels.Height, scale: 4));
            return OriginalGameplayOverlay.CreateImage(device, pixels.Width, pixels.Height, pixels.Rgba, magenta: true);
        }

        OriginalGameplayOverlay.Image[] LoadSubSorts(string folder, string glyphStem) =>
        [
            .. OriginalBuyLayout.RoomSubSortNames.Select(name => _panel.LoadIcon(
                device,
                $"Catalog/SubSortIcons/{folder}Subsort/BuySubSort{folder}{name}.bmp",
                name == "Misc" ? "BuySub_Room_Misc" : glyphStem + name))
        ];

        var roomSubSorts = LoadSubSorts("Room", "BuySub_Room_");
        var lotSubSorts = LoadSubSorts("Community", "BuySub_Lot_");
        _groupArt = Enum.GetValues<BuyCatalogLot>().ToDictionary(lot => lot, lot =>
        {
            var groups = OriginalBuyLayout.Groups(lot);
            return new GroupArt(
                groups,
                [.. groups.Select(group => _panel.LoadIcon(device, "Catalog/" + group.Icon + ".bmp", group.Glyph))],
                [.. groups.Select(group => LoadBackButton("Catalog/BackButtons/" + group.Back + ".bmp", "CPanel.Buy." + group.Glyph))],
                lot == BuyCatalogLot.Residential ? roomSubSorts : lotSubSorts);
        });

        var otherButton = _panel.LoadIcon(device, "Catalog/SubSortIcons/BuySubSortOther.bmp", "BuySub_Other");
        var allButton = _panel.LoadIcon(device, "Catalog/SubSortIcons/BuySubSortAll.bmp", "BuySub_All");

        _functionBackButtons = new OriginalGameplayOverlay.Image[OriginalBuyLayout.Categories.Count];
        for (int i = 0; i < OriginalBuyLayout.Categories.Count; i++)
            _functionBackButtons[i] = LoadBackButton("Catalog/BackButtons/BackF" + OriginalBuyLayout.Categories[i] + ".bmp", "CPanel.Buy.buyf_" + OriginalBuyLayout.Categories[i].ToLowerInvariant());

        var functionSubSortGroups = new OriginalGameplayOverlay.Image[OriginalBuyLayout.Categories.Count][];
        string[] baseSortNames = ["One", "Two", "Three", "Four"];
        for (int index = 0; index < OriginalBuyLayout.Categories.Count; index++)
        {
            string name = OriginalBuyLayout.Categories[index];
            string folder = index == 7 ? "Miscellaneous" : name;
            var images = new OriginalGameplayOverlay.Image[8];
            for (int sortIdx = 0; sortIdx < baseSortNames.Length; sortIdx++)
                images[sortIdx] = _panel.LoadIcon(device, $"Catalog/SubSortIcons/{folder}/BuySubSort{baseSortNames[sortIdx]}.bmp", $"BuySub_{folder}_{baseSortNames[sortIdx]}");

            if (index == 7)
            {
                images[4] = _panel.LoadIcon(device, "Catalog/SubSortIcons/Miscellaneous/BuySubSortPets.bmp", "BuySubSortPets");
                images[5] = _panel.LoadIcon(device, "Catalog/SubSortIcons/Miscellaneous/BuySubSortMagic.bmp", "BuySub_Miscellaneous_Magic");
            }
            else
            {
                images[4] = images[0];
                images[5] = images[1];
            }

            images[6] = otherButton;
            images[7] = allButton;
            functionSubSortGroups[index] = images;
        }
        _functionSubSortButtons = functionSubSortGroups;

        _frame = LoadBitmap("Catalog/ThumbTemplate.bmp");
        _vectorFrame = SimsVectorUiKit.ToOverlayImage(SimsVectorUiKit.RenderThumbTemplateStrip(45, scale: 4));
        _unknown = LoadBitmap("CatalogUnknown.bmp");
        _previous = SimsBitmapFont.SharpTextEnabled
            ? SimsVectorUiKit.ToOverlayImage(SimsVectorUiKit.RenderScrollArrowStrip(right: false, scale: 4))
            : LoadBitmap("Buttons/ScrollLeftBuy.bmp");
        _next = SimsBitmapFont.SharpTextEnabled
            ? SimsVectorUiKit.ToOverlayImage(SimsVectorUiKit.RenderScrollArrowStrip(right: true, scale: 4))
            : LoadBitmap("Buttons/ScrollRight.bmp");
        try
        {
            if (SimsVectorUiKit.TryRenderBuyCategoryStrip(
                "BuyFFolders",
                (int)OriginalBuyLayout.PluginCategoryIconWidth,
                (int)OriginalBuyLayout.PluginCategoryIconHeight,
                scale: 4) is { } folderStrip)
            {
                _pluginCategoryIcon = SimsVectorUiKit.ToOverlayImage(folderStrip);
            }
        }
        catch
        {
            _pluginCategoryIcon = null;
        }
    }

    private static SimsBitmapFont? TryLoadFont(GameContent content, string path)
    {
        try
        {
            return new SimsBitmapFont(content.Read(path));
        }
        catch
        {
            return null;
        }
    }

    public bool Choose(uint guid, int? budget = null)
    {
        _ = budget;
        if (Page?.Items.Any(item => item.Guid == guid) != true)
            return false;

        Selection.ChooseCatalog(guid);
        return true;
    }

    public void CancelSelection() => Selection.Cancel();

    public void Rotate(int steps = 1) => Selection.Rotate(steps);

    private GroupArt Art => _groupArt[Lot];

    private int GroupSlot => Math.Max(0, Art.Groups.ToList().FindIndex(group => group.Index == Room));

    public bool SetLot(BuyCatalogLot lot)
    {
        if (Lot == lot) return false;
        Lot = lot;
        ShowCategories();
        return true;
    }

    public void ShowCategories() => ShowCategories(Lot != BuyCatalogLot.Residential);

    public void ToggleMode() => ShowCategories(Lot != BuyCatalogLot.Residential || !RoomMode);

    public void ShowSampleCategory(int category)
    {
        if (Lot == BuyCatalogLot.Residential)
        {
            ClearCategory(category);
            return;
        }
        RoomMode = true;
        ClearRoom(0);
        ClearSubSort(Math.Max(0, OriginalBuyLayout.EngineCategories.ToList().IndexOf(category)));
    }

    private void ShowCategories(bool roomMode)
    {
        RoomMode = roomMode;
        SubSorting = false;
        FunctionSubSorting = false;
        Category = RoomMode ? -1 : OriginalBuyLayout.EngineCategories[0];
        Room = 0;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void ClearRoom(int room)
    {
        FunctionSubSorting = false;
        Room = room;
        SubSorting = true;
        SubSort = 0;
        Category = OriginalBuyLayout.EngineCategories[0];
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void ClearSubSort(int subSort)
    {
        SubSort = subSort;
        Category = OriginalBuyLayout.EngineCategories[subSort];
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void LeaveSubSort()
    {
        SubSorting = false;
        Category = -1;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void ClearCategory(int category)
    {
        RoomMode = false;
        SubSorting = false;
        FunctionSubSorting = false;
        Category = category;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void ClearFunctionCategory(int index)
    {
        RoomMode = false;
        SubSorting = false;
        FunctionSubSorting = true;
        FunctionCategory = index;
        Category = OriginalBuyLayout.EngineCategories[index];
        FunctionSubsort = 7;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void ClearFunctionSubsort(int index)
    {
        FunctionSubsort = index;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void LeaveFunctionSubsort()
    {
        FunctionSubSorting = false;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void SetPluginViews(IReadOnlyList<BuyCatalogPluginView> views)
    {
        _pluginViews = views ?? [];
        if (ActivePluginView is not null)
        {
            var refreshed = _pluginViews.FirstOrDefault(v =>
                string.Equals(v.PackId, ActivePluginView.PackId, StringComparison.Ordinal)
                && string.Equals(v.TabId, ActivePluginView.TabId, StringComparison.Ordinal));
            if (refreshed is null)
            {
                ExitPluginView();
            }
            else
            {
                ActivePluginView = refreshed;
                if (ActivePluginCollectionId is null
                    || !refreshed.Collections.Any(c => string.Equals(c.Id, ActivePluginCollectionId, StringComparison.Ordinal)))
                {
                    ActivePluginCollectionId = refreshed.Collections.FirstOrDefault()?.Id;
                }
                int maxScroll = Math.Max(0, refreshed.Collections.Count - FolderRows);
                _pluginScrollOffset = Math.Clamp(_pluginScrollOffset, 0, maxScroll);
            }
        }
    }

    public bool EnterPluginView(string packId, string tabId)
    {
        var view = _pluginViews.FirstOrDefault(v =>
            string.Equals(v.PackId, packId, StringComparison.Ordinal)
            && string.Equals(v.TabId, tabId, StringComparison.Ordinal));
        if (view is null)
            return false;

        ActivePluginView = view;
        ActivePluginCollectionId = view.Collections.FirstOrDefault()?.Id;
        _pluginScrollOffset = 0;
        RoomMode = false;
        SubSorting = false;
        FunctionSubSorting = false;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
        return true;
    }

    public bool SelectPluginCollection(string packId, string tabId, string collectionId)
    {
        var view = _pluginViews.FirstOrDefault(v =>
            string.Equals(v.PackId, packId, StringComparison.Ordinal)
            && string.Equals(v.TabId, tabId, StringComparison.Ordinal));
        if (view is null || !view.Collections.Any(c => string.Equals(c.Id, collectionId, StringComparison.Ordinal)))
            return false;

        ActivePluginView = view;
        ActivePluginCollectionId = collectionId;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
        return true;
    }

    public void ExitPluginView()
    {
        ActivePluginView = null;
        ActivePluginCollectionId = null;
        _pluginScrollOffset = 0;
        Page = null;
        _icons = [];
        _previews = [];
        Selection.Cancel();
    }

    public void Update(BuyCatalogPage page, string root, bool buildObjects = false, bool pluginCollection = false)
    {
        ArgumentNullException.ThrowIfNull(page);
        ArgumentNullException.ThrowIfNull(root);

        page.Validate(buildObjects, pluginCollection);
        string resolvedRoot = PackContentPaths.ResolveSymlinksInPath(Path.GetFullPath(root));
        var icons = new List<OriginalGameplayOverlay.Image?>(page.Items.Count);
        var previews = new List<OriginalGameplayOverlay.Image?>(page.Items.Count);

        foreach (var item in page.Items)
        {
            icons.Add(LoadThumbnail(item.Icon, resolvedRoot));
            previews.Add(LoadThumbnail(item.Preview, resolvedRoot));
        }

        Page = page;
        Category = page.Category;
        if (page.Room is { } pageRoom)
            Room = pageRoom;
        if (page.Subsort is { } pageSubsort)
            FunctionSubsort = pageSubsort;
        _icons = icons;
        _previews = previews;

        if (Selected is { } selGuid && !page.Items.Any(item => item.Guid == selGuid))
            Selection.Cancel();
    }

    internal OriginalGameplayOverlay.Image? LoadThumbnail(GameplayPanelState.Image? image, string resolvedRoot)
    {
        if (image is null)
            return null;

        string? safeFile = ResolveRootFile(resolvedRoot, image.File);
        if (safeFile is null)
            throw new ContentError("Catalog thumbnail escapes scene directory or exceeds size limit");

        var fileInfo = new FileInfo(safeFile);
        if (!fileInfo.Exists || fileInfo.Length > 4L * 1024 * 1024)
            throw new ContentError("Catalog thumbnail escapes scene directory or exceeds size limit");

        if (image.Columns <= 0 || image.Rows <= 0)
            throw new ContentError("Invalid catalog thumbnail dimensions");

        var bitmap = new SimsBitmap(File.ReadAllBytes(safeFile));
        if (bitmap.Width <= 0 || bitmap.Height <= 0
            || bitmap.Width > 512 || bitmap.Height > 512
            || bitmap.Width % image.Columns != 0 || bitmap.Height % image.Rows != 0)
        {
            throw new ContentError("Invalid catalog thumbnail dimensions");
        }

        return OriginalGameplayOverlay.CreateImage(
            Device,
            bitmap.Width,
            bitmap.Height,
            bitmap.Rgba,
            magenta: !bitmap.HasAlpha,
            decontaminateEdges: bitmap.HasAlpha);
    }

    private static string? ResolveRootFile(string resolvedRoot, string file)
    {
        if (string.IsNullOrEmpty(file)
            || file.IndexOfAny(['/', '\\', ':', '\0']) >= 0
            || file is "." or ".."
            || !string.Equals(file, Path.GetFileName(file), StringComparison.Ordinal))
        {
            return null;
        }

        string candidate = Path.Combine(resolvedRoot, file);
        if (PackContentPaths.IsSymbolicLink(candidate))
            return null;

        string resolvedFile = PackContentPaths.ResolveSymlinksInPath(candidate);
        string? parent = Path.GetDirectoryName(resolvedFile);
        if (parent is null)
            return null;

        var comparison = OperatingSystem.IsWindows() ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal;
        return string.Equals(
                PackContentPaths.TrimTrailingSeparator(parent),
                PackContentPaths.TrimTrailingSeparator(resolvedRoot),
                comparison)
            ? resolvedFile
            : null;
    }

    public void UpdateStatus(GameplayPanelState state)
    {
        ArgumentNullException.ThrowIfNull(state);

        string clock = _strings.ClockText(state.Hours, state.Minutes);
        string money = state.Budget is { } budget ? "§" + OriginalGameplayOverlay.Grouped(budget) : string.Empty;
        string key = clock + money;
        if (string.Equals(key, _statusKey, StringComparison.Ordinal))
            return;

        _statusKey = key;
        _pendingStatus = (clock, money);
    }

    private void RasterizePendingStatus()
    {
        if (_pendingStatus is not { } pending)
            return;

        _pendingStatus = null;
        var (clock, money) = pending;
        var parts = new List<OriginalGameplayOverlay.Part>(2);
        (string Value, SimsBitmapFont ItemFont, double X, double Y)[] fields =
        [
            (clock, _clockFont, 123, 85),
            (money, Font, 178, 125)
        ];

        foreach (var (value, itemFont, x, y) in fields)
        {
            if (string.IsNullOrEmpty(value))
                continue;

            var image = OriginalGameplayOverlay.Text(value, itemFont, Device, 0x29, 0xe6, 0x5e);
            parts.Add(new OriginalGameplayOverlay.Part(
                image,
                new CGRect(x - image.Size.Width / (y == 85 ? 2.0 : 1.0), y, image.Size.Width, image.Size.Height)));
        }

        _footer = parts;
    }

    public void ClearTextCaches()
    {
        _priceTips.Clear();
        _pluginTextCache.Clear();
        _statusKey = string.Empty;
        _pendingStatus = null;
        _footer.Clear();
    }

    private CGRect PluginCategoryRect(int index, CGSize canvas)
    {
        var pos = OriginalBuyLayout.PluginCategoryPosition(index);
        return new CGRect(
            pos.X,
            pos.Y + (canvas.Height - 150),
            OriginalBuyLayout.PluginCategoryIconWidth,
            OriginalBuyLayout.PluginCategoryIconHeight);
    }

    private OriginalGameplayOverlay.Image? PluginLabelImage(string text, byte r, byte g, byte b)
    {
        string key = $"{r}:{g}:{b}:{text}";
        if (_pluginTextCache.TryGetValue(key, out var cached))
            return cached;
        try
        {
            var img = OriginalGameplayOverlay.Text(text, _tooltipFont, Device, r, g, b);
            _pluginTextCache[key] = img;
            return img;
        }
        catch
        {
            return null;
        }
    }

    public List<OriginalGameplayOverlay.Part> StatusParts(CGSize canvas)
    {
        RasterizePendingStatus();
        var result = new List<OriginalGameplayOverlay.Part>(_footer.Count);
        double dy = canvas.Height - 150;
        foreach (var part in _footer)
            result.Add(new OriginalGameplayOverlay.Part(part.Image, part.Rect.OffsetBy(0, dy), part.UV));
        return result;
    }

    private int CategoryCount => RoomMode && !SubSorting && !FunctionSubSorting ? Art.Groups.Count : 8;

    private string CategoryName(int index) =>
        FunctionSubSorting ? OriginalBuyLayout.FunctionSubsortNames[index]
        : SubSorting ? OriginalBuyLayout.RoomSubSortNames[index]
        : RoomMode ? Art.Groups[index].Label
        : OriginalBuyLayout.Categories[index];

    private string CategoryTip(int index) =>
        FunctionSubSorting ? _strings.CatalogFunctionSubsortTip(FunctionCategory, index, CategoryName(index))
        : RoomMode && !SubSorting ? _strings.CatalogGroupTip(Art.Groups[index])
        : _strings.CatalogCategoryTip(index, CategoryName(index));

    private CGRect CategoryRect(int index, CGSize canvas) => CategoryIcon(index).Rect(canvas.Height);

    private PanelIcon CategoryIcon(int index)
    {
        if (FunctionSubSorting)
            return PanelIcon.Strip(OriginalBuyLayout.FunctionSubsortPositions[index], _functionSubSortButtons[FunctionCategory][index].Size, 33);
        if (SubSorting)
            return PanelIcon.Strip(OriginalBuyLayout.RoomSubSortPositions[index], Art.SubSorts[index].Size, 33);
        return RoomMode
            ? PanelIcon.Strip(Art.Groups[index].Position, Art.Buttons[index].Size, 33)
            : FunctionIcon(index);
    }

    private CGRect BackRect(CGSize canvas)
    {
        var image = FunctionSubSorting ? _functionBackButtons[FunctionCategory] : Art.Backs[GroupSlot];
        return new CGRect(OriginalBuyLayout.RoomBackPosition, new CGSize(image.Size.Width / 4.0, image.Size.Height))
            .OffsetBy(0, canvas.Height - 150);
    }

    private bool SubSortEnabled(int index)
    {
        if (Page?.FunctionCounts is not { Count: 8 } counts)
            return true;
        return counts[OriginalBuyLayout.EngineCategories[index]] > 0;
    }

    private bool FunctionSubsortVisible(int index) => index is >= 0 and <= 3 || index >= 6 || FunctionCategory == 7;

    private bool FunctionSubsortEnabled(int index)
    {
        if (Page?.FunctionSubsortCounts is not { Count: 8 } counts)
            return true;
        return counts[index] > 0;
    }

    private CGRect ArrowRect(bool forward, CGSize canvas)
    {
        var image = forward ? _next : _previous;
        return OriginalBuyLayout.Arrow(forward, new CGSize(image.Size.Width / 4.0, image.Size.Height), canvas, DisplayedPluginViewCount);
    }

    public (string Text, CGRect Rect)? ToolTipAt(CGPoint point, CGSize canvas)
    {
        int pluginCount = DisplayedPluginViewCount;
        if (ActivePluginView is { } activeView)
        {
            if (FolderToolTip(point, canvas) is { } folderTip)
                return folderTip;
            if (Page is { } pluginPage)
            {
                var prevRect = ArrowRect(false, canvas);
                if (pluginPage.Offset > 0 && Contains(prevRect, point))
                    return (_strings.PeoplePageTip(0, "Previous catalog page"), prevRect);
                var nextRect = ArrowRect(true, canvas);
                if (pluginPage.NextOffset(OriginalBuyLayout.Capacity(canvas, pluginCount)) is not null && Contains(nextRect, point))
                    return (_strings.PeoplePageTip(1, "Next catalog page"), nextRect);
            }
            return null;
        }

        for (int vi = 0; vi < pluginCount; vi++)
        {
            var catRect = PluginCategoryRect(vi, canvas);
            if (Contains(catRect, point))
            {
                var v = _pluginViews[vi];
                string tip = string.IsNullOrWhiteSpace(v.Hotkey)
                    ? v.TabLabel
                    : $"{v.TabLabel} ({v.Hotkey.ToUpperInvariant()})";
                return (tip, catRect);
            }
        }

        if (SubSorting || FunctionSubSorting)
        {
            var backRect = BackRect(canvas);
            if (Contains(backRect, point))
                return (_strings.CatalogBackTip("Back"), backRect);
        }

        for (int index = 0; index < CategoryCount; index++)
        {
            if (FunctionSubSorting && !FunctionSubsortVisible(index))
                continue;

            var rect = CategoryRect(index, canvas);
            if (!Contains(rect, point))
                continue;

            if (FunctionSubSorting && !FunctionSubsortEnabled(index))
                return null;
            if (SubSorting && !SubSortEnabled(index))
                return null;

            return (CategoryTip(index), rect);
        }

        if (Page is { } currentPage)
        {
            var prevRect = ArrowRect(false, canvas);
            if (currentPage.Offset > 0 && Contains(prevRect, point))
                return (_strings.PeoplePageTip(0, "Previous catalog page"), prevRect);

            var nextRect = ArrowRect(true, canvas);
            if (currentPage.NextOffset(OriginalBuyLayout.Capacity(canvas, pluginCount)) is not null && Contains(nextRect, point))
                return (_strings.PeoplePageTip(1, "Next catalog page"), nextRect);
        }

        return null;
    }

    public List<(string Label, CGRect Rect)> Controls(CGSize canvas)
    {
        int pluginCount = DisplayedPluginViewCount;
        var controls = new List<(string Label, CGRect Rect)>();
        if (ActivePluginView is not null)
        {
            AddFolderControls(controls, canvas);
        }
        else
        {
            for (int index = 0; index < CategoryCount; index++)
            {
                if (FunctionSubSorting && !FunctionSubsortVisible(index))
                    continue;

                var rect = CategoryRect(index, canvas);
                string fallback = CategoryName(index);
                string tip = CategoryTip(index);
                string prefixed = "Buy: " + fallback;

                controls.Add((fallback, rect));
                if (!string.Equals(tip, fallback, StringComparison.Ordinal))
                    controls.Add((tip, rect));
                controls.Add((prefixed, rect));
            }

            for (int vi = 0; vi < pluginCount; vi++)
            {
                var v = _pluginViews[vi];
                var rect = PluginCategoryRect(vi, canvas);
                controls.Add((v.TabLabel, rect));
                controls.Add(("Buy: " + v.TabLabel, rect));
            }
        }

        if (ActivePluginView is null && (SubSorting || FunctionSubSorting))
        {
            string backFallback = FunctionSubSorting ? "Back to function categories" : "Back to rooms";
            string backTip = _strings.CatalogBackTip(backFallback);
            var rect = BackRect(canvas);
            controls.Add((backFallback, rect));
            if (!string.Equals(backTip, backFallback, StringComparison.Ordinal))
                controls.Add((backTip, rect));
        }

        if (Page is { } currentPage)
        {
            int capacity = OriginalBuyLayout.Capacity(canvas, pluginCount);
            int count = Math.Min(currentPage.Items.Count, capacity);
            for (int index = 0; index < count; index++)
            {
                var item = currentPage.Items[index];
                controls.Add((item.Name + " — §" + item.Price, OriginalBuyLayout.Thumbnail(index, canvas, pluginCount)));
            }

            if (currentPage.Offset > 0)
                controls.Add(("Previous catalog page", ArrowRect(false, canvas)));
            if (currentPage.NextOffset(capacity) is not null)
                controls.Add(("Next catalog page", ArrowRect(true, canvas)));
        }

        return controls;
    }

    public Action? ActionAt(CGPoint point, CGSize canvas)
    {
        int pluginCount = DisplayedPluginViewCount;
        if (ActivePluginView is { } activeView)
        {
            if (FolderActionAt(point, canvas) is { } folderAction)
                return folderAction;

            if (Page is not { } pluginPage)
                return null;

            int pluginCap = OriginalBuyLayout.Capacity(canvas, pluginCount);
            if (pluginPage.Offset > 0 && Contains(ArrowRect(false, canvas), point))
                return new Action.Page(Math.Max(0, pluginPage.Offset - pluginCap));
            if (pluginPage.NextOffset(pluginCap) is { } pluginNext && Contains(ArrowRect(true, canvas), point))
                return new Action.Page(pluginNext);

            int pluginItemCount = Math.Min(pluginPage.Items.Count, pluginCap);
            for (int index = 0; index < pluginItemCount; index++)
            {
                if (Contains(OriginalBuyLayout.Thumbnail(index, canvas, pluginCount), point))
                    return new Action.Select(pluginPage.Items[index].Guid);
            }
            return null;
        }

        for (int vi = 0; vi < pluginCount; vi++)
        {
            if (Contains(PluginCategoryRect(vi, canvas), point))
            {
                var v = _pluginViews[vi];
                return new Action.PluginTab(v.PackId, v.TabId);
            }
        }

        if ((SubSorting || FunctionSubSorting) && Contains(BackRect(canvas), point))
            return FunctionSubSorting ? Action.FunctionBack.Instance : Action.Back.Instance;

        for (int index = 0; index < CategoryCount; index++)
        {
            if (!Contains(CategoryRect(index, canvas), point))
                continue;

            if (FunctionSubSorting)
                return FunctionSubsortVisible(index) && FunctionSubsortEnabled(index) ? new Action.FunctionSubsort(index) : null;
            if (SubSorting)
                return SubSortEnabled(index) ? new Action.SubSort(index) : null;
            return RoomMode ? new Action.Room(Art.Groups[index].Index) : new Action.FunctionCategory(index);
        }

        if (Page is not { } currentPage)
            return null;

        int capacity = OriginalBuyLayout.Capacity(canvas, pluginCount);
        if (currentPage.Offset > 0 && Contains(ArrowRect(false, canvas), point))
            return new Action.Page(Math.Max(0, currentPage.Offset - capacity));
        if (currentPage.NextOffset(capacity) is { } nextOffset && Contains(ArrowRect(true, canvas), point))
            return new Action.Page(nextOffset);

        int count = Math.Min(currentPage.Items.Count, capacity);
        for (int index = 0; index < count; index++)
        {
            if (Contains(OriginalBuyLayout.Thumbnail(index, canvas, pluginCount), point))
                return new Action.Select(currentPage.Items[index].Guid);
        }

        return null;
    }

    private OriginalGameplayOverlay.Part IconAt(int index, GameplayPanelState.Image? iconSpec, bool highlighted = false) =>
        OriginalBuildOverlay.Icon(index >= 0 && index < _icons.Count ? _icons[index] : null, iconSpec, _unknown, highlighted);

    public void Hover(CGPoint? point) => HoveredPoint = point;

    public void ClearHover() => HoveredPoint = null;

    internal OriginalGameplayOverlay.Image? PriceTooltip(int price, bool unaffordable)
    {
        string key = $"{price}:{(unaffordable ? 1 : 0)}";
        if (_priceTips.TryGetValue(key, out var cached))
            return cached;

        try
        {
            string label = "§" + OriginalGameplayOverlay.Grouped(price);
            (byte R, byte G, byte B) color = unaffordable ? ((byte)255, (byte)0, (byte)0) : ((byte)0, (byte)0, (byte)0);
            var image = OriginalGameplayOverlay.CreateImage(Device, PlacementTooltip.RasterizeBoxHiDpi(label, _tooltipFont, color));
            _priceTips[key] = image;
            return image;
        }
        catch
        {
            return null;
        }
    }

    public (OriginalCatalogPopup.Item Item, OriginalGameplayOverlay.Part Icon, double AnchorMidX)? PopupAt(CGPoint point, CGSize canvas)
    {
        if (Page is not { } currentPage)
            return null;

        int pluginCount = DisplayedPluginViewCount;
        int capacity = OriginalBuyLayout.Capacity(canvas, pluginCount);
        int count = Math.Min(currentPage.Items.Count, capacity);
        for (int index = 0; index < count; index++)
        {
            var thumbRect = OriginalBuyLayout.Thumbnail(index, canvas, pluginCount);
            if (!Contains(thumbRect, point))
                continue;

            var item = currentPage.Items[index];
            var preview = index < _previews.Count ? _previews[index] : null;
            var icon = index < _icons.Count ? _icons[index] : null;
            return (
                new OriginalCatalogPopup.Item(item.Name, item.Price, item.Description, item.Ratings ?? []) { BuyGuid = item.Guid },
                OriginalBuildOverlay.Icon(preview ?? icon, preview is null ? item.Icon : item.Preview, _unknown),
                thumbRect.MidX);
        }

        return null;
    }

    internal OriginalGameplayOverlay.Image PageArrow(bool forward) => forward ? _next : _previous;

    internal OriginalGameplayOverlay.Part ThumbnailIcon(OriginalGameplayOverlay.Image? image, GameplayPanelState.Image? spec, bool highlighted) =>
        OriginalBuildOverlay.Icon(image, spec, _unknown, highlighted);

    public List<OriginalGameplayOverlay.Part> Parts(CGSize canvas, int? budget = null, bool searching = false)
    {
        double top = canvas.Height - 150;
        var parts = new List<OriginalGameplayOverlay.Part>();
        _panel.AddBase(parts, canvas.Height);
        if (searching) return parts;

        int pluginCount = DisplayedPluginViewCount;
        if (ActivePluginView is { } activePluginView)
        {
            AddFolderParts(parts, canvas);
        }
        else
        {
            var displayedButtons = FunctionSubSorting
                ? _functionSubSortButtons[FunctionCategory]
                : SubSorting
                    ? Art.SubSorts
                    : RoomMode
                        ? Art.Buttons
                        : _buttons;

            for (int index = 0; index < displayedButtons.Length; index++)
            {
                if (FunctionSubSorting && !FunctionSubsortVisible(index))
                    continue;

                var icon = CategoryIcon(index);
                bool hovered = HoveredPoint is { } hp && Contains(icon.Rect(canvas.Height), hp);
                bool disabled = FunctionSubSorting ? !FunctionSubsortEnabled(index) : SubSorting && !SubSortEnabled(index);
                bool selected = FunctionSubSorting ? index == FunctionSubsort : SubSorting ? index == SubSort
                    : RoomMode ? Art.Groups[index].Index == Room && Page is not null : OriginalBuyLayout.EngineCategories[index] == Category;
                parts.Add(icon.Draw(displayedButtons[index], canvas.Height, hovered, selected, disabled));
            }

            for (int vi = 0; vi < pluginCount; vi++)
            {
                var rect = PluginCategoryRect(vi, canvas);
                bool hovered = HoveredPoint is { } hp && Contains(rect, hp);
                if (_pluginCategoryIcon is { } folderIcon)
                {
                    parts.Add(ClassicUi.Icon(folderIcon, rect, hovered));
                }
                else
                {
                    parts.Add(new OriginalGameplayOverlay.Part(
                        hovered ? SolidImage(90, 175, 240, 240) : SolidImage(55, 105, 175, 220),
                        rect));
                }
            }

            if (SubSorting || FunctionSubSorting)
            {
                var back = FunctionSubSorting ? _functionBackButtons[FunctionCategory] : Art.Backs[GroupSlot];
                var rect = BackRect(canvas);
                bool hovered = HoveredPoint is { } hp && Contains(rect, hp);
                parts.Add(ClassicUi.Icon(back, rect, hovered));
            }
        }

        if (Page is { } currentPage)
        {
            OriginalGameplayOverlay.Part? hoveredPricePart = null;
            int capacity = OriginalBuyLayout.Capacity(canvas, pluginCount);
            int count = Math.Min(currentPage.Items.Count, capacity);

            for (int index = 0; index < count; index++)
            {
                var item = currentPage.Items[index];
                var rect = OriginalBuyLayout.Thumbnail(index, canvas, pluginCount);
                bool chosen = Selected is { } selGuid && item.Guid == selGuid;
                bool hovered = HoveredPoint is { } hp && Contains(rect, hp);
                parts.Add(ClassicUi.Icon(ActiveFrame, rect, hovered, chosen));
                OriginalGameplayOverlay.Part thumbPart = SimsBitmapFont.SharpTextEnabled
                    && index < _previews.Count
                    && _previews[index] is { } hdPreview
                    && item.Preview is not null
                    ? OriginalBuildOverlay.Icon(hdPreview, item.Preview, _unknown)
                    : IconAt(index, item.Icon, highlighted: chosen || hovered);
                if (chosen && FinishIcon(item.Guid) is { } alternate) thumbPart = alternate;
                parts.Add(OriginalBuildOverlay.Fit(thumbPart, rect));

                if (hovered && PriceTooltip(item.Price, budget is { } b && item.Price > b) is { } tip)
                {
                    hoveredPricePart = new OriginalGameplayOverlay.Part(
                        tip,
                        new CGRect(rect.MinX, rect.MaxY - tip.Size.Height, tip.Size.Width, tip.Size.Height));
                }
            }

            if (hoveredPricePart is { } pricePart)
                parts.Add(pricePart);

            foreach (bool forward in new[] { false, true })
            {
                bool enabled = forward ? currentPage.NextOffset(capacity) is not null : currentPage.Offset > 0;
                var rect = ArrowRect(forward, canvas);
                bool hovered = HoveredPoint is { } hp && Contains(rect, hp);
                parts.Add(ClassicUi.Icon(forward ? _next : _previous, rect, hovered, disabled: !enabled));
            }
        }

        return parts;
    }

    private static bool Contains(CGRect rect, CGPoint point) =>
        rect.Width > 0 && rect.Height > 0 &&
        point.X >= rect.X && point.X < rect.X + rect.Width &&
        point.Y >= rect.Y && point.Y < rect.Y + rect.Height;
}
