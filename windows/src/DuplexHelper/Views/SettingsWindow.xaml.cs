using System.Windows;

namespace DuplexHelper.Views;

public partial class SettingsWindow : Window
{
    public SettingsWindow() => InitializeComponent();

    private void OnDone(object sender, RoutedEventArgs e) => Close();
}
