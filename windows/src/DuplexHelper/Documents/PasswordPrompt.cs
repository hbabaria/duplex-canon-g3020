using System.Windows;
using System.Windows.Controls;

namespace DuplexHelper.Documents;

/// <summary>A small dialog asking for a PDF's password.</summary>
public static class PasswordPrompt
{
    public static string? Ask(Window owner, string fileName, bool retry)
    {
        var box = new PasswordBox { Margin = new Thickness(0, 12, 0, 0), FontSize = 15, MinWidth = 300 };
        var open = new Button { Content = "Open", IsDefault = true, MinWidth = 90, Margin = new Thickness(0, 0, 8, 0) };
        var cancel = new Button { Content = "Cancel", IsCancel = true, MinWidth = 90 };
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 18, 0, 0) };
        buttons.Children.Add(open);
        buttons.Children.Add(cancel);

        var panel = new StackPanel { Margin = new Thickness(22) };
        panel.Children.Add(new TextBlock
        {
            Text = retry ? "That password didn't work." : $"“{fileName}” is password-protected.",
            FontSize = 17,
            FontWeight = FontWeights.SemiBold,
            TextWrapping = TextWrapping.Wrap,
        });
        panel.Children.Add(new TextBlock { Text = "Enter the password to open it for printing.", Margin = new Thickness(0, 6, 0, 0) });
        panel.Children.Add(box);
        panel.Children.Add(buttons);

        var dialog = new Window
        {
            Title = "Password needed",
            Content = panel,
            SizeToContent = SizeToContent.WidthAndHeight,
            ResizeMode = ResizeMode.NoResize,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            Owner = owner,
            ShowInTaskbar = false,
        };
        open.Click += (_, _) => dialog.DialogResult = true;
        dialog.Loaded += (_, _) => box.Focus();
        return dialog.ShowDialog() == true ? box.Password : null;
    }
}
