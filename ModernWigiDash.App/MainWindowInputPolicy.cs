using System.Windows.Input;

namespace ModernWigiDash.App;

/// <summary>
/// The main window's input predicates and coordinate mapping, pure so the
/// geometry/focus rules are assertable without a UI tree: the Delete/Back-key
/// focus guard, the click-outside-deselect rule, and DIP-to-framebuffer
/// pointer mapping.
/// </summary>
internal static class MainWindowInputPolicy
{
    /// <summary>
    /// Whether a key press should delete the selected widget. Only Delete
    /// deletes — Backspace never does, because typing in a field that
    /// momentarily lost focus (e.g. an inspector rebuild) would otherwise
    /// nuke the selection while the user corrects text. Delete is also
    /// suppressed while a text box owns focus (it edits the field instead).
    /// </summary>
    public static bool ShouldHandleDeleteKey(Key key, bool focusIsTextBox)
        => key == Key.Delete && !focusIsTextBox;

    /// <summary>
    /// Whether a mouse-down outside both panels should deselect the selected
    /// widget: true only when the click lies outside the canvas AND outside
    /// the inspector. Bounds are inclusive — a click exactly on an edge still
    /// counts as inside its panel.
    /// </summary>
    public static bool ShouldDeselect(
        Point canvasPos, Size canvasSize,
        Point inspectorPos, Size inspectorSize)
        => !IsInside(canvasPos, canvasSize) && !IsInside(inspectorPos, inspectorSize);

    /// <summary>
    /// Maps a WPF element-relative pointer position (in DIPs) to the
    /// 1016×592 framebuffer coordinate space so hit-testing matches the
    /// rendered bitmap even when the preview element's DIP size differs
    /// from the framebuffer (e.g. border inset). Falls back to
    /// <paramref name="elementPos"/> when either dimension is non-positive.
    /// </summary>
    public static Point ToFramebufferPoint(Point elementPos, Size elementSize)
    {
        if (!(elementSize.Width > 0 && elementSize.Height > 0))
            return elementPos;

        return new Point(
            elementPos.X * DisplayGeometry.FramebufferWidth / elementSize.Width,
            elementPos.Y * DisplayGeometry.FramebufferHeight / elementSize.Height);
    }

    private static bool IsInside(Point pos, Size size)
        => pos.X >= 0 && pos.Y >= 0 && pos.X <= size.Width && pos.Y <= size.Height;
}
