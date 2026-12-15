using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using DuplexHelper.ViewModels;

namespace DuplexHelper.Views;

public partial class TestPrintWindow : Window
{
    public TestPrintWindow()
    {
        InitializeComponent();
        SheetsPreview.Children.Add(Sheet("A", "1", "2"));
        SheetsPreview.Children.Add(Sheet("B", "3", "4"));
    }

    private static StackPanel Sheet(string name, string front, string back)
    {
        var pair = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
        pair.Children.Add(Page(front, Palette.Blue, Color.FromRgb(0xE6, 0xF0, 0xFF)));
        pair.Children.Add(Page(back, Palette.Yellow, Color.FromRgb(0xFF, 0xF2, 0xB3)));
        var panel = new StackPanel { Margin = new Thickness(0, 0, 28, 0) };
        panel.Children.Add(pair);
        var caption = new TextBlock { Text = $"Sheet {name}: front and back", FontSize = 13, Margin = new Thickness(0, 6, 0, 0), HorizontalAlignment = HorizontalAlignment.Center };
        caption.SetResourceReference(TextBlock.ForegroundProperty, "TextFillColorSecondaryBrush");
        panel.Children.Add(caption);
        return panel;
    }

    private static Border Page(string label, SolidColorBrush accent, Color fill) => new()
    {
        Width = 56,
        Height = 78,
        Margin = new Thickness(0, 0, 8, 0),
        CornerRadius = new CornerRadius(4),
        BorderThickness = new Thickness(2),
        BorderBrush = accent,
        Background = new SolidColorBrush(fill),
        Child = new TextBlock
        {
            Text = label,
            FontSize = 30,
            FontWeight = FontWeights.Black,
            Foreground = accent,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        },
    };

    private void OnUseTestPrint(object sender, RoutedEventArgs e)
    {
        ((MainViewModel)DataContext).LoadTestDocument();
        Close();
    }

    private void OnClose(object sender, RoutedEventArgs e) => Close();
}
