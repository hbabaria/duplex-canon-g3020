using System.IO;
using System.Windows;
using System.Windows.Threading;
using DuplexHelper.Core;
using DuplexHelper.Documents;
using DuplexHelper.ViewModels;

namespace DuplexHelper;

public partial class App : Application
{
    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        CleanTempFiles();
        DispatcherUnhandledException += OnUnhandledException;

        var window = new MainWindow(new MainViewModel(AppSettings.DefaultPath));
        MainWindow = window;
        window.Show();

        // Files passed on the command line (e.g. "Open with") are added straight away.
        if (e.Args.Length > 0)
            window.Dispatcher.BeginInvoke(async () =>
                await ((MainViewModel)window.DataContext).AddFilesAsync(e.Args.Where(File.Exists)), DispatcherPriority.ApplicationIdle);
    }

    protected override void OnExit(ExitEventArgs e)
    {
        CleanTempFiles();
        base.OnExit(e);
    }

    /// <summary>Removes converted documents left from earlier runs.</summary>
    private static void CleanTempFiles()
    {
        try
        {
            if (Directory.Exists(OfficeConverter.TempRoot))
                Directory.Delete(OfficeConverter.TempRoot, recursive: true);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            // Files still in use are cleaned up next time.
        }
    }

    private void OnUnhandledException(object sender, DispatcherUnhandledExceptionEventArgs e)
    {
        MessageBox.Show(MainWindow!, $"Something went wrong:\n\n{e.Exception.Message}\n\nYour document is still loaded. Try again, or restart Duplex Helper.",
            "Duplex Helper", MessageBoxButton.OK, MessageBoxImage.Error);
        e.Handled = true;
    }
}
