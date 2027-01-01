using SimsSDL;
using SimsSDL.Core;

namespace SimsSDL.UI;

public sealed partial class OriginalBuyOverlay
{
    private const int FolderRows = 6;
    private const int FolderRowHeight = 15;
    private const int FolderInset = 4;
    private const float FolderHighlightRadius = 4f;
    private const int FolderWellHeight = FolderRows * FolderRowHeight + 2 * FolderInset;

    private OriginalGameplayOverlay.Image _folderBack;
    private ClassicScrollbar _folderScrollbar = null!;
    private (int Width, OriginalGameplayOverlay.Image Image) _folderWell;
    private readonly Dictionary<(int Width, byte Alpha), OriginalGameplayOverlay.Image> _folderHighlights = new();
    private readonly Dictionary<uint, OriginalGameplayOverlay.Image> _solidColorCache = new();
    private double? _folderThumbGrab;

    public bool DraggingFolderScroll => _folderThumbGrab is not null;

    private void LoadFolderArt(GameContent content)
    {
        var pixels = new SimsBitmap(content.Read("UIGraphics/cpanel/Catalog/BackButtons/BackFSeating.bmp"));
        _folderBack = SimsBitmapFont.SharpTextEnabled
            ? SimsVectorUiKit.ToOverlayImage(SvgIconRenderer.RenderBackButtonStrip("CPanel.Buy.buyf_folders", Math.Max(1, pixels.Width / 4), pixels.Height, scale: 4))
            : _panel.LoadIcon(Device, "Catalog/BackButtons/BackFSeating.bmp", "CPanel.Buy.buyf_folders");
        _folderScrollbar = new ClassicScrollbar(new SimsBitmap(content.Read(ClassicScrollbar.Resource)));
    }

    private int FolderCount => ActivePluginView?.Collections.Count ?? 0;
    private int MaxFolderScroll => Math.Max(0, FolderCount - FolderRows);

    private CGRect FolderBackRect(CGSize canvas) => new(
        OriginalBuyLayout.RoomBackPosition.X + 6,
        canvas.Height - 150 + OriginalBuyLayout.RoomBackPosition.Y,
        _folderBack.Size.Width / 4.0,
        _folderBack.Size.Height);

    private CGRect FolderAreaRect(CGSize canvas)
    {
        double x = FolderBackRect(canvas).X + FolderBackRect(canvas).Width + 8;
        double right = 392 + OriginalBuyLayout.ExtraLeftWidth(DisplayedPluginViewCount);
        return new CGRect(x, canvas.Height - 150 + 52, Math.Max(100, right - x), FolderWellHeight);
    }

    private CGRect FolderWellRect(CGSize canvas)
    {
        var area = FolderAreaRect(canvas);
        double bar = MaxFolderScroll > 0 ? ClassicScrollbar.ScrollbarWidth + 2 : 0;
        return new CGRect(area.X, area.Y, area.Width - bar, area.Height);
    }

    private CGRect FolderBarRect(CGSize canvas)
    {
        var area = FolderAreaRect(canvas);
        return new CGRect(area.X + area.Width - ClassicScrollbar.ScrollbarWidth, area.Y, ClassicScrollbar.ScrollbarWidth, area.Height);
    }

    private CGRect FolderRowRect(int row, CGSize canvas)
    {
        var well = FolderWellRect(canvas);
        return new CGRect(well.X + FolderInset, well.Y + FolderInset + row * FolderRowHeight, well.Width - 2 * FolderInset, FolderRowHeight);
    }

    private IEnumerable<(BuyCatalogPluginCollection Folder, CGRect Rect)> VisibleFolders(CGSize canvas)
    {
        if (ActivePluginView is not { } view) yield break;
        for (int row = 0; row < FolderRows && _pluginScrollOffset + row < view.Collections.Count; row++)
            yield return (view.Collections[_pluginScrollOffset + row], FolderRowRect(row, canvas));
    }

    private (string Text, CGRect Rect)? FolderToolTip(CGPoint point, CGSize canvas)
    {
        var back = FolderBackRect(canvas);
        if (Contains(back, point)) return (_strings.CatalogBackTip("Back"), back);
        foreach (var (folder, rect) in VisibleFolders(canvas))
            if (Contains(rect, point))
                return (folder.Tooltip ?? $"{folder.Label} ({folder.Count})", rect);
        return null;
    }

    private void AddFolderControls(List<(string, CGRect)> controls, CGSize canvas)
    {
        controls.Add(("Back", FolderBackRect(canvas)));
        foreach (var (folder, rect) in VisibleFolders(canvas))
            controls.Add((folder.Label, rect));
    }

    private Action? FolderActionAt(CGPoint point, CGSize canvas)
    {
        if (Contains(FolderBackRect(canvas), point)) return Action.ExitPluginView.Instance;
        if (ActivePluginView is not { } view) return null;
        foreach (var (folder, rect) in VisibleFolders(canvas))
            if (Contains(rect, point))
                return new Action.PluginCollection(view.PackId, view.TabId, folder.Id);
        return null;
    }

    public bool OverFolderScroll(CGPoint point, CGSize canvas) =>
        ActivePluginView is not null && MaxFolderScroll > 0 && Contains(FolderBarRect(canvas), point);

    public bool BeginFolderScroll(CGPoint point, CGSize canvas)
    {
        if (!OverFolderScroll(point, canvas)) return false;
        var bar = FolderBarRect(canvas);
        var thumb = ClassicScrollbar.ScrollbarThumbRect(bar, _pluginScrollOffset, MaxFolderScroll);
        if (Contains(thumb, point))
            _folderThumbGrab = point.Y - thumb.Y;
        else
            ClassicScrollbar.ApplyScrollbarClick(point, bar, ref _pluginScrollOffset, MaxFolderScroll, FolderRows);
        return true;
    }

    public void DragFolderScroll(CGPoint point, CGSize canvas)
    {
        if (_folderThumbGrab is { } grab && MaxFolderScroll > 0)
            _pluginScrollOffset = ClassicScrollbar.DragOffset(FolderBarRect(canvas), (int)Math.Round(point.Y - grab), ClassicScrollbar.ScrollbarButtonHeight, MaxFolderScroll);
    }

    public void EndFolderScroll() => _folderThumbGrab = null;

    public bool WheelFolders(CGPoint point, CGSize canvas, int step, out Action.Page? page)
    {
        page = null;
        if (ActivePluginView is null || step == 0 || point.Y < canvas.Height - 100) return false;
        if (point.X >= FolderAreaRect(canvas).X && point.X < 396 + OriginalBuyLayout.ExtraLeftWidth(DisplayedPluginViewCount))
        {
            _pluginScrollOffset = Math.Clamp(_pluginScrollOffset + step, 0, MaxFolderScroll);
            return true;
        }
        if (point.X < 396 + OriginalBuyLayout.ExtraLeftWidth(DisplayedPluginViewCount) || Page is not { } items) return false;
        int capacity = OriginalBuyLayout.Capacity(canvas, DisplayedPluginViewCount);
        if (step < 0 && items.Offset > 0)
            page = new Action.Page(Math.Max(0, items.Offset - capacity));
        else if (step > 0 && items.NextOffset(capacity) is { } next)
            page = new Action.Page(next);
        return true;
    }

    private void AddFolderParts(List<OriginalGameplayOverlay.Part> parts, CGSize canvas)
    {
        var back = FolderBackRect(canvas);
        parts.Add(ClassicUi.Icon(_folderBack, back, HoveredPoint is { } over && Contains(back, over)));

        var well = FolderWellRect(canvas);
        int width = (int)well.Width;
        if (_folderWell.Width != width)
            _folderWell = (width, ClassicUi.Well(width, FolderWellHeight));
        parts.Add(new OriginalGameplayOverlay.Part(_folderWell.Image, well));

        if (FolderCount == 0)
        {
            AddFolderText(parts, "Your Downloads folder is empty", well.X + 8, FolderRowRect(2, canvas), 165, 185, 220);
            return;
        }

        foreach (var (folder, row) in VisibleFolders(canvas))
        {
            bool selected = string.Equals(folder.Id, ActivePluginCollectionId, StringComparison.Ordinal);
            bool hovered = HoveredPoint is { } point && Contains(row, point);
            if (selected || hovered)
                parts.Add(new OriginalGameplayOverlay.Part(FolderHighlight((int)row.Width, selected ? (byte)110 : (byte)55), row));
            var (r, g, b) = selected ? ((byte)0, (byte)255, (byte)255)
                : hovered ? ((byte)255, (byte)255, (byte)255)
                : ((byte)180, (byte)200, (byte)235);
            double right = row.X + row.Width - 5;
            if (PluginLabelImage(folder.Count.ToString(), r, g, b) is { } count)
            {
                right -= count.Size.Width;
                parts.Add(new OriginalGameplayOverlay.Part(count, new CGRect(right, row.Y + Math.Floor((row.Height - count.Size.Height) / 2), count.Size.Width, count.Size.Height)));
            }
            AddFolderText(parts, Fit(folder.Label, right - row.X - 14, r, g, b), row.X + 9, row, r, g, b);
        }

        if (MaxFolderScroll > 0)
            _folderScrollbar.Draw(FolderBarRect(canvas), _pluginScrollOffset, MaxFolderScroll, HoveredPoint,
                (image, rect) => parts.Add(new OriginalGameplayOverlay.Part(image, rect, ClassicScrollbar.Whole)));
    }

    private string Fit(string label, double width, byte r, byte g, byte b)
    {
        string text = label;
        for (int length = label.Length - 1; length > 1 && PluginLabelImage(text, r, g, b) is { } image && image.Size.Width > width; length--)
            text = label[..length].TrimEnd(' ', '/') + "...";
        return text;
    }

    private void AddFolderText(List<OriginalGameplayOverlay.Part> parts, string text, double x, CGRect row, byte r, byte g, byte b)
    {
        if (PluginLabelImage(text, r, g, b) is { } image)
            parts.Add(new OriginalGameplayOverlay.Part(image, new CGRect(x, row.Y + Math.Floor((row.Height - image.Size.Height) / 2), image.Size.Width, image.Size.Height)));
    }

    private OriginalGameplayOverlay.Image FolderHighlight(int width, byte alpha)
    {
        if (_folderHighlights.TryGetValue((width, alpha), out var cached)) return cached;
        const int scale = 4;
        int w = width * scale, h = FolderRowHeight * scale;
        float radius = FolderHighlightRadius * scale;
        byte[] pixels = new byte[w * h * 4];
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                float dx = Math.Max(0, Math.Max(radius - (x + 0.5f), x + 0.5f - (w - radius)));
                float dy = Math.Max(0, Math.Max(radius - (y + 0.5f), y + 0.5f - (h - radius)));
                float coverage = Math.Clamp(radius - MathF.Sqrt(dx * dx + dy * dy) + 0.5f, 0f, 1f);
                int i = (y * w + x) * 4;
                (pixels[i], pixels[i + 1], pixels[i + 2], pixels[i + 3]) = (80, 140, 220, (byte)(alpha * coverage));
            }
        }
        return _folderHighlights[(width, alpha)] = OriginalGameplayOverlay.CreateImage(Device, w, h, pixels);
    }

    private OriginalGameplayOverlay.Image SolidImage(byte r, byte g, byte b, byte a)
    {
        uint key = (uint)(r << 24 | g << 16 | b << 8 | a);
        if (_solidColorCache.TryGetValue(key, out var image)) return image;
        return _solidColorCache[key] = OriginalGameplayOverlay.CreateImage(Device, 1, 1, new[] { r, g, b, a });
    }
}
