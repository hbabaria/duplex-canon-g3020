using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using DuplexHelper.ViewModels;

namespace DuplexHelper.Controls;

/// <summary>
/// One step: a numbered badge on the coloured line, a title, and (when it is the
/// current step) its full content. Other steps show a one-line summary.
/// </summary>
public sealed class StepBlock : UserControl
{
    public static readonly DependencyProperty BadgeProperty = Register(nameof(Badge), typeof(string), "");
    public static readonly DependencyProperty TitleProperty = Register(nameof(Title), typeof(string), "");
    public static readonly DependencyProperty SummaryProperty = Register(nameof(Summary), typeof(string), "");
    public static readonly DependencyProperty AccentProperty = Register(nameof(Accent), typeof(Brush), Brushes.Gray);
    public static readonly DependencyProperty OnAccentProperty = Register(nameof(OnAccent), typeof(Brush), Brushes.White);
    public static readonly DependencyProperty StateProperty = Register(nameof(State), typeof(StepState), StepState.Upcoming);
    public static readonly DependencyProperty IsLastProperty = Register(nameof(IsLast), typeof(bool), false);
    public static readonly DependencyProperty IsAvailableProperty = Register(nameof(IsAvailable), typeof(bool), true);
    public static readonly DependencyProperty StepContentProperty = Register(nameof(StepContent), typeof(object), null);
    public static readonly DependencyProperty StepProperty = Register(nameof(Step), typeof(Step), Step.Side1);
    public static readonly DependencyProperty SelectCommandProperty = Register(nameof(SelectCommand), typeof(ICommand), null);

    private static DependencyProperty Register(string name, Type type, object? defaultValue) =>
        DependencyProperty.Register(name, type, typeof(StepBlock),
            new PropertyMetadata(defaultValue, (d, _) => ((StepBlock)d).Refresh()));

    public string Badge { get => (string)GetValue(BadgeProperty); set => SetValue(BadgeProperty, value); }
    public string Title { get => (string)GetValue(TitleProperty); set => SetValue(TitleProperty, value); }
    public string Summary { get => (string)GetValue(SummaryProperty); set => SetValue(SummaryProperty, value); }
    public Brush Accent { get => (Brush)GetValue(AccentProperty); set => SetValue(AccentProperty, value); }
    public Brush OnAccent { get => (Brush)GetValue(OnAccentProperty); set => SetValue(OnAccentProperty, value); }
    public StepState State { get => (StepState)GetValue(StateProperty); set => SetValue(StateProperty, value); }
    public bool IsLast { get => (bool)GetValue(IsLastProperty); set => SetValue(IsLastProperty, value); }
    public bool IsAvailable { get => (bool)GetValue(IsAvailableProperty); set => SetValue(IsAvailableProperty, value); }
    public object? StepContent { get => GetValue(StepContentProperty); set => SetValue(StepContentProperty, value); }
    public Step Step { get => (Step)GetValue(StepProperty); set => SetValue(StepProperty, value); }
    public ICommand? SelectCommand { get => (ICommand?)GetValue(SelectCommandProperty); set => SetValue(SelectCommandProperty, value); }

    private readonly Rectangle _line = new() { Width = 6, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 46, 0, 0) };
    private readonly Ellipse _badgeCircle = new() { Width = 48, Height = 48, StrokeThickness = 4 };
    private readonly TextBlock _badgeText = new() { FontSize = 22, FontWeight = FontWeights.Bold, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
    private readonly Button _badgeButton = new();
    private readonly TextBlock _title = new() { FontSize = 22, FontWeight = FontWeights.SemiBold };
    private readonly TextBlock _doneTag = new() { Text = "Done", FontSize = 14, VerticalAlignment = VerticalAlignment.Center };
    private readonly Button _headerButton = new() { HorizontalContentAlignment = HorizontalAlignment.Stretch };
    private readonly TextBlock _summary = new() { FontSize = 15, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 0) };
    private readonly ContentPresenter _content = new() { Margin = new Thickness(0, 14, 0, 0) };
    private readonly Border _card = new() { CornerRadius = new CornerRadius(16) };
    private readonly Grid _root = new();

    public StepBlock()
    {
        _root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(64) });
        _root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var badge = new Grid { Width = 48, Height = 48 };
        badge.Children.Add(_badgeCircle);
        badge.Children.Add(_badgeText);
        _badgeButton.Content = badge;
        _badgeButton.VerticalAlignment = VerticalAlignment.Top;
        _badgeButton.HorizontalAlignment = HorizontalAlignment.Center;
        _badgeButton.Click += (_, _) => Select();
        _badgeButton.SetResourceReference(StyleProperty, "PlainButton");

        var column = new Grid();
        column.Children.Add(_line);
        column.Children.Add(_badgeButton);
        Grid.SetColumn(column, 0);
        _root.Children.Add(column);

        var header = new DockPanel { LastChildFill = true };
        DockPanel.SetDock(_doneTag, Dock.Right);
        header.Children.Add(_doneTag);
        header.Children.Add(_title);
        _headerButton.Content = header;
        _headerButton.Click += (_, _) => Select();
        _headerButton.SetResourceReference(StyleProperty, "PlainButton");
        _doneTag.SetResourceReference(TextBlock.ForegroundProperty, "TextFillColorSecondaryBrush");
        _summary.SetResourceReference(TextBlock.ForegroundProperty, "TextFillColorSecondaryBrush");

        var stack = new StackPanel();
        stack.Children.Add(_headerButton);
        stack.Children.Add(_summary);
        stack.Children.Add(_content);
        _card.Child = stack;
        Grid.SetColumn(_card, 1);
        _root.Children.Add(_card);

        Content = _root;
        Refresh();
    }

    private void Select()
    {
        if (State != StepState.Current && IsAvailable && SelectCommand?.CanExecute(Step) == true)
            SelectCommand.Execute(Step);
    }

    private void Refresh()
    {
        if (_card is null) return; // called during construction

        bool current = State == StepState.Current;
        bool upcoming = State == StepState.Upcoming;

        _line.Fill = Accent;
        _line.Visibility = IsLast ? Visibility.Collapsed : Visibility.Visible;
        _root.Margin = new Thickness(0, 0, 0, IsLast ? 0 : 0);
        _card.Margin = new Thickness(6, 0, 0, IsLast ? 0 : 24);

        _badgeCircle.Stroke = Accent;
        if (upcoming) _badgeCircle.SetResourceReference(Shape.FillProperty, "SolidBackgroundFillColorBaseBrush");
        else _badgeCircle.Fill = Accent;
        _badgeText.Foreground = upcoming ? Accent : OnAccent;
        _badgeText.Text = State == StepState.Done ? "✓" : Badge;
        _badgeButton.IsEnabled = IsAvailable;
        _badgeButton.ToolTip = $"Go to “{Title}”";

        _title.Text = Title;
        _doneTag.Visibility = State == StepState.Done ? Visibility.Visible : Visibility.Collapsed;
        _headerButton.IsEnabled = IsAvailable && !current;
        _headerButton.Cursor = current ? Cursors.Arrow : Cursors.Hand;

        bool showContent = current && IsAvailable;
        _summary.Text = Summary;
        _summary.Visibility = showContent ? Visibility.Collapsed : Visibility.Visible;
        _content.Content = StepContent;
        _content.Visibility = showContent ? Visibility.Visible : Visibility.Collapsed;

        _card.Padding = new Thickness(current ? 20 : 10);
        _card.BorderThickness = new Thickness(current ? 3 : 0);
        _card.BorderBrush = Accent;
        if (current) _card.SetResourceReference(Border.BackgroundProperty, "CardBackgroundFillColorDefaultBrush");
        else _card.Background = Brushes.Transparent;

        Opacity = !IsAvailable ? 0.4 : upcoming ? 0.7 : 1;
    }
}
