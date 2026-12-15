using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using DuplexHelper.ViewModels;

namespace DuplexHelper.Controls;

internal static class Paper
{
    /// <summary>A sheet of paper with an optional big number and a "top" arrow.</summary>
    public static Grid Sheet(Brush fill, Brush accent, string? label, double width, double height, double labelSize, bool topArrow)
    {
        var grid = new Grid { Width = width, Height = height };
        grid.Children.Add(new Border
        {
            Background = fill,
            BorderBrush = accent,
            BorderThickness = new Thickness(2),
            CornerRadius = new CornerRadius(4),
            Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 4, ShadowDepth = 1, Opacity = 0.25 },
        });
        if (label is not null)
            grid.Children.Add(new TextBlock
            {
                Text = label,
                FontSize = labelSize,
                FontWeight = FontWeights.Black,
                Foreground = accent,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
            });
        if (topArrow)
            grid.Children.Add(new TextBlock
            {
                Text = "▲",
                FontSize = 9,
                Foreground = accent,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Top,
                Margin = new Thickness(0, 4, 0, 0),
            });
        return grid;
    }

    public static Brush Tint(Brush brush, double opacity)
    {
        var color = ((SolidColorBrush)brush).Color;
        var tinted = new SolidColorBrush(Color.FromArgb((byte)(255 * opacity), color.R, color.G, color.B));
        tinted.Freeze();
        return tinted;
    }

    // White blended with the colour, so paper stays light in dark mode.
    public static Brush Light(Brush brush, double amount)
    {
        var c = ((SolidColorBrush)brush).Color;
        byte Mix(byte v) => (byte)(255 - (255 - v) * amount);
        var light = new SolidColorBrush(Color.FromRgb(Mix(c.R), Mix(c.G), Mix(c.B)));
        light.Freeze();
        return light;
    }
}

/// <summary>A simple printer with a sheet standing in its rear tray.</summary>
public sealed class PrinterIllustration : UserControl
{
    public static readonly DependencyProperty AccentProperty = DependencyProperty.Register(
        nameof(Accent), typeof(Brush), typeof(PrinterIllustration), new PropertyMetadata(Palette.Blue, (d, _) => ((PrinterIllustration)d).Build()));
    public static readonly DependencyProperty LabelProperty = DependencyProperty.Register(
        nameof(Label), typeof(string), typeof(PrinterIllustration), new PropertyMetadata("1", (d, _) => ((PrinterIllustration)d).Build()));

    public Brush Accent { get => (Brush)GetValue(AccentProperty); set => SetValue(AccentProperty, value); }
    public string Label { get => (string)GetValue(LabelProperty); set => SetValue(LabelProperty, value); }

    public PrinterIllustration()
    {
        Width = 124;
        Height = 120;
        Build();
    }

    private void Build()
    {
        var canvas = new Canvas { Width = 124, Height = 120 };
        var sheet = Paper.Sheet(Paper.Light(Accent, 0.15), Accent, Label, 48, 66, 24, topArrow: true);
        Canvas.SetLeft(sheet, 38);
        Canvas.SetTop(sheet, 14);
        canvas.Children.Add(sheet);

        var body = new Border
        {
            Width = 118,
            Height = 52,
            CornerRadius = new CornerRadius(12),
            Background = new LinearGradientBrush(Color.FromRgb(0xCC, 0xCC, 0xCC), Color.FromRgb(0x94, 0x94, 0x94), 90),
        };
        Canvas.SetLeft(body, 3);
        Canvas.SetTop(body, 68);
        canvas.Children.Add(body);

        var slot = new Rectangle { Width = 70, Height = 6, RadiusX = 3, RadiusY = 3, Fill = new SolidColorBrush(Color.FromRgb(0x47, 0x47, 0x47)) };
        Canvas.SetLeft(slot, 27);
        Canvas.SetTop(slot, 102);
        canvas.Children.Add(slot);

        var light = new Ellipse { Width = 8, Height = 8, Fill = Accent };
        Canvas.SetLeft(light, 102);
        Canvas.SetTop(light, 78);
        canvas.Children.Add(light);

        Content = canvas;
    }
}

/// <summary>Two printed sheets and a tick.</summary>
public sealed class DoneIllustration : UserControl
{
    public DoneIllustration()
    {
        var canvas = new Canvas { Width = 124, Height = 120 };
        var back = Paper.Sheet(Paper.Light(Palette.Yellow, 0.3), Palette.Yellow, "2", 58, 80, 26, false);
        back.RenderTransform = new RotateTransform(8, 29, 40);
        Canvas.SetLeft(back, 49);
        Canvas.SetTop(back, 16);
        var front = Paper.Sheet(Paper.Light(Palette.Blue, 0.15), Palette.Blue, "1", 58, 80, 26, false);
        front.RenderTransform = new RotateTransform(-6, 29, 40);
        Canvas.SetLeft(front, 19);
        Canvas.SetTop(front, 20);
        var tick = new Grid { Width = 40, Height = 40 };
        tick.Children.Add(new Ellipse { Fill = Palette.Green, Stroke = Brushes.White, StrokeThickness = 2 });
        tick.Children.Add(new TextBlock
        {
            Text = "✓",
            FontSize = 24,
            FontWeight = FontWeights.Bold,
            Foreground = Brushes.White,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        });
        Canvas.SetLeft(tick, 78);
        Canvas.SetTop(tick, 74);
        canvas.Children.Add(back);
        canvas.Children.Add(front);
        canvas.Children.Add(tick);
        Content = canvas;
        Width = 124;
        Height = 120;
    }
}

/// <summary>A sheet being turned over the way the user should turn the stack, on a 5-second loop.</summary>
public sealed class FlipIllustration : UserControl
{
    public static readonly DependencyProperty TopsUpProperty = DependencyProperty.Register(
        nameof(TopsUp), typeof(bool), typeof(FlipIllustration), new PropertyMetadata(false, (d, _) => ((FlipIllustration)d).Build()));

    /// <summary>True: turn like a book page, tops stay up. False: tip forwards, tops end up down.</summary>
    public bool TopsUp { get => (bool)GetValue(TopsUpProperty); set => SetValue(TopsUpProperty, value); }

    private readonly ScaleTransform _scale = new();
    private readonly Grid _stage = new() { Width = 150, Height = 150 };
    private readonly TextBlock _caption = new() { FontSize = 14, FontWeight = FontWeights.SemiBold, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 8, 0, 0) };
    private UIElement _front = new Grid();
    private UIElement _back = new Grid();
    private readonly DateTime _start = DateTime.Now;

    public FlipIllustration()
    {
        _caption.SetResourceReference(TextBlock.ForegroundProperty, "TextFillColorSecondaryBrush");
        var panel = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center };
        panel.Children.Add(_stage);
        panel.Children.Add(_caption);
        Content = panel;
        Build();
        Loaded += (_, _) => CompositionTarget.Rendering += OnFrame;
        Unloaded += (_, _) => CompositionTarget.Rendering -= OnFrame;
    }

    private void Build()
    {
        _front = Paper.Sheet(Paper.Light(Palette.Blue, 0.15), Palette.Blue, "1", 86, 120, 44, topArrow: true);
        ((Grid)_front).Children.Add(new TextBlock
        {
            Text = "TOP", FontSize = 9, FontWeight = FontWeights.Heavy, Foreground = Palette.Blue,
            HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(0, 15, 0, 0),
        });

        // The blank back, with page 1 faintly showing through the paper.
        var back = Paper.Sheet(Brushes.White, Brushes.Gray, null, 86, 120, 44, topArrow: false);
        back.Children.Add(new TextBlock
        {
            Text = "1", FontSize = 44, FontWeight = FontWeights.Black, Foreground = Paper.Tint(Palette.Blue, 0.18),
            HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center,
            RenderTransformOrigin = new Point(0.5, 0.5),
            RenderTransform = new ScaleTransform(TopsUp ? -1 : 1, TopsUp ? 1 : -1),
        });
        back.Children.Add(new TextBlock
        {
            Text = TopsUp ? "▲\nTOP" : "TOP\n▼",
            FontSize = 9, FontWeight = FontWeights.Heavy, Foreground = Palette.Red, TextAlignment = TextAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = TopsUp ? VerticalAlignment.Top : VerticalAlignment.Bottom,
            Margin = new Thickness(4),
        });
        _back = back;

        _stage.Children.Clear();
        _stage.Children.Add(_front);
        _stage.Children.Add(_back);
        _stage.RenderTransformOrigin = new Point(0.5, 0.5);
        _stage.RenderTransform = _scale;
        ToolTip = TopsUp
            ? "Turn the stack around like a page so the printed side faces away and the tops stay up."
            : "Tip the stack forwards so the printed side faces away and the tops point down.";
        Update(0);
    }

    private void OnFrame(object? sender, EventArgs e) => Update(Angle((DateTime.Now - _start).TotalSeconds));

    private void Update(double angle)
    {
        bool flipped = angle > 90;
        double squash = Math.Abs(Math.Cos(angle * Math.PI / 180));
        _scale.ScaleX = TopsUp ? squash : 1;
        _scale.ScaleY = TopsUp ? 1 : squash;
        _front.Visibility = flipped ? Visibility.Hidden : Visibility.Visible;
        _back.Visibility = flipped ? Visibility.Visible : Visibility.Hidden;
        _caption.Text = flipped
            ? $"Printed side away · tops {(TopsUp ? "up" : "down")}"
            : "Printed side toward you · tops up";
    }

    /// <summary>Hold, turn over, hold, turn back.</summary>
    public static double Angle(double seconds)
    {
        double t = seconds % 5;
        static double Ease(double x) => x < 0.5 ? 2 * x * x : 1 - Math.Pow(-2 * x + 2, 2) / 2;
        if (t < 1.0) return 0;
        if (t < 2.3) return 180 * Ease((t - 1.0) / 1.3);
        if (t < 4.2) return 180;
        return 180 * (1 - Ease((t - 4.2) / 0.8));
    }
}
