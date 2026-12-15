using System.Windows;
using System.Windows.Controls;
using DuplexHelper.Controls;
using DuplexHelper.ViewModels;
using DuplexHelper.Views;

namespace DuplexHelper;

public partial class MainWindow : Window
{
    private readonly MainViewModel _model;

    public MainWindow(MainViewModel model)
    {
        InitializeComponent();
        _model = model;
        _model.Owner = this;
        DataContext = model;
        _model.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName is "" or nameof(MainViewModel.CurrentStep)) ScrollToCurrentStep();
        };

        Loaded += (_, _) =>
        {
            _model.RefreshPrinters();
            if (!_model.HasSeenWelcome)
            {
                _model.HasSeenWelcome = true;
                ShowTestPrint();
            }
        };
        Activated += (_, _) => _model.RefreshPrinters();
    }

    private Step _lastScrolledStep = Step.Side1;

    private void ScrollToCurrentStep()
    {
        if (_model.CurrentStep == _lastScrolledStep) return;
        _lastScrolledStep = _model.CurrentStep;
        StepBlock block = _model.CurrentStep switch
        {
            Step.Flip => FlipBlock,
            Step.Side2 => Side2Block,
            Step.Done => DoneBlock,
            _ => Side1Block,
        };
        Dispatcher.BeginInvoke(() => block.BringIntoView(), System.Windows.Threading.DispatcherPriority.Loaded);
    }

    private void OnDragOver(object sender, DragEventArgs e)
    {
        e.Effects = e.Data.GetDataPresent(DataFormats.FileDrop) && !_model.IsLoading ? DragDropEffects.Copy : DragDropEffects.None;
        e.Handled = true;
    }

    private async void OnDrop(object sender, DragEventArgs e)
    {
        if (e.Data.GetData(DataFormats.FileDrop) is string[] files)
            await _model.AddFilesAsync(files);
    }

    private void OnTestPrint(object sender, RoutedEventArgs e) => ShowTestPrint();

    private void ShowTestPrint() =>
        new TestPrintWindow { Owner = this, DataContext = _model }.ShowDialog();

    private void OnSettings(object sender, RoutedEventArgs e) =>
        new SettingsWindow { Owner = this, DataContext = _model }.ShowDialog();
}
