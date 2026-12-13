using System.Windows;
using System.Windows.Input;

namespace ModernWigiDash.Tests;

/// <summary>
/// The main window's input predicates (MainWindowInputPolicy) — pure
/// geometry/focus rules, assertable without a UI tree.
/// </summary>
[TestClass]
public class MainWindowInputPolicyTests
{
    // ── Delete/Back key guard ──

    [TestMethod]
    public void ShouldHandleDeleteKey_FocusInTextBox_ReturnsFalse()
    {
        Assert.IsFalse(MainWindowInputPolicy.ShouldHandleDeleteKey(Key.Delete, focusIsTextBox: true),
            "Delete in a focused field must edit the field, not delete the selected widget");
    }

    [TestMethod]
    public void ShouldHandleDeleteKey_FocusElsewhere_ReturnsTrue()
    {
        Assert.IsTrue(MainWindowInputPolicy.ShouldHandleDeleteKey(Key.Delete, focusIsTextBox: false));
    }

    [TestMethod]
    public void ShouldHandleDeleteKey_Backspace_NeverDeletesWidgets()
    {
        // Backspace must never delete a widget — even outside a text box —
        // because typing in a field that momentarily lost focus (e.g. an
        // inspector rebuild) would otherwise nuke the selection while the user
        // corrects text. Only Delete deletes.
        Assert.IsFalse(MainWindowInputPolicy.ShouldHandleDeleteKey(Key.Back, focusIsTextBox: false));
        Assert.IsFalse(MainWindowInputPolicy.ShouldHandleDeleteKey(Key.Back, focusIsTextBox: true));
    }

    // ── click-outside-deselect ──

    [TestMethod]
    public void ShouldDeselect_PointInsideCanvas_ReturnsFalse()
    {
        Assert.IsFalse(MainWindowInputPolicy.ShouldDeselect(
            new Point(100, 100), new Size(1016, 592),
            new Point(-10, -10), new Size(400, 600)));
    }

    [TestMethod]
    public void ShouldDeselect_PointExactlyOnCanvasEdge_ReturnsFalse()
    {
        // The bounds are inclusive — a click exactly on an edge still belongs
        // to the canvas and must not deselect.
        Assert.IsFalse(MainWindowInputPolicy.ShouldDeselect(
            new Point(1016, 592), new Size(1016, 592),
            new Point(-10, -10), new Size(400, 600)));
    }

    [TestMethod]
    public void ShouldDeselect_PointOutsideCanvasButInsideInspector_ReturnsFalse()
    {
        Assert.IsFalse(MainWindowInputPolicy.ShouldDeselect(
            new Point(1017, 300), new Size(1016, 592),
            new Point(200, 300), new Size(400, 600)),
            "a click over the inspector panel must not deselect, even outside the canvas");
    }

    [TestMethod]
    public void ShouldDeselect_PointOutsideBothPanels_ReturnsTrue()
    {
        Assert.IsTrue(MainWindowInputPolicy.ShouldDeselect(
            new Point(1017, 300), new Size(1016, 592),
            new Point(200, 650), new Size(400, 600)));
    }

    [TestMethod]
    public void ShouldDeselect_NegativeCoordinatesOutsideBothPanels_ReturnsTrue()
    {
        Assert.IsTrue(MainWindowInputPolicy.ShouldDeselect(
            new Point(-5, 300), new Size(1016, 592),
            new Point(200, -5), new Size(400, 600)),
            "a click left or above a panel edge is outside it and must deselect");
    }

    // ── DIP-to-framebuffer pointer mapping ──

    [TestMethod]
    public void ToFramebufferPoint_ExactFramebufferSize_ReturnsIdentity()
    {
        var mapped = MainWindowInputPolicy.ToFramebufferPoint(
            new Point(508, 296),
            new Size(DisplayGeometry.FramebufferWidth, DisplayGeometry.FramebufferHeight));

        Assert.AreEqual(508.0, mapped.X, 1e-6);
        Assert.AreEqual(296.0, mapped.Y, 1e-6);
    }

    [TestMethod]
    public void ToFramebufferPoint_BorderInsetPreviewSize_ScalesToFullFramebuffer()
    {
        // PreviewFrame is 1016x592 with BorderThickness=1, leaving SkiaCanvas at 1014x590 DIPs.
        var mapped = MainWindowInputPolicy.ToFramebufferPoint(
            new Point(1014, 590),
            new Size(1014, 590));

        Assert.AreEqual(DisplayGeometry.FramebufferWidth, mapped.X, 1e-6);
        Assert.AreEqual(DisplayGeometry.FramebufferHeight, mapped.Y, 1e-6);
    }

    [TestMethod]
    public void ToFramebufferPoint_NonPositiveOrNaNElementSize_FallsBackToInputPoint()
    {
        var input = new Point(123, 45);
        Assert.AreEqual(input, MainWindowInputPolicy.ToFramebufferPoint(input, new Size(0, 590)));
        Assert.AreEqual(input, MainWindowInputPolicy.ToFramebufferPoint(input, new Size(1014, 0)));
        Assert.AreEqual(input, MainWindowInputPolicy.ToFramebufferPoint(input, new Size(double.NaN, 590)));
        Assert.AreEqual(input, MainWindowInputPolicy.ToFramebufferPoint(input, new Size(1014, double.NaN)));
    }
}
