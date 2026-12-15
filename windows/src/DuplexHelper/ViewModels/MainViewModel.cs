using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.CompilerServices;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using DuplexHelper.Core;
using DuplexHelper.Documents;
using DuplexHelper.Printing;
using Microsoft.Win32;

namespace DuplexHelper.ViewModels;

public enum Step { Side1, Flip, Side2, Done }

public enum StepState { Done, Current, Upcoming }

public enum PrintSide { One = 1, Two = 2 }

public abstract class ObservableObject : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler? PropertyChanged;

    protected void OnPropertyChanged([CallerMemberName] string? name = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    /// <summary>Refreshes every binding on this object.</summary>
    protected void OnAllChanged() => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(string.Empty));
}

public sealed class RelayCommand(Action<object?> execute, Func<object?, bool>? canExecute = null) : ICommand
{
    public RelayCommand(Action execute, Func<bool>? canExecute = null)
        : this(_ => execute(), canExecute is null ? null : _ => canExecute()) { }

    public event EventHandler? CanExecuteChanged
    {
        add => CommandManager.RequerySuggested += value;
        remove => CommandManager.RequerySuggested -= value;
    }

    public bool CanExecute(object? parameter) => canExecute?.Invoke(parameter) ?? true;
    public void Execute(object? parameter) => execute(parameter);
}

public static class Palette
{
    public static readonly SolidColorBrush Blue = Freeze(Color.FromRgb(0x00, 0x70, 0xED));
    public static readonly SolidColorBrush Red = Freeze(Color.FromRgb(0xE3, 0x40, 0x3D));
    public static readonly SolidColorBrush Yellow = Freeze(Color.FromRgb(0xF7, 0xBD, 0x0D));
    public static readonly SolidColorBrush Green = Freeze(Color.FromRgb(0x2E, 0xAB, 0x54));
    public static readonly SolidColorBrush Orange = Freeze(Color.FromRgb(0xF0, 0x8A, 0x00));

    private static SolidColorBrush Freeze(Color color)
    {
        var brush = new SolidColorBrush(color);
        brush.Freeze();
        return brush;
    }
}

public sealed class FileItem(LoadedFile file, int index)
{
    public LoadedFile File { get; } = file;
    public int Number => index + 1;
    public string Name => File.Name;
    public string PagesText => File.Pages.Count == 1 ? "1 page" : $"{File.Pages.Count} pages";
}

public sealed class NoteItem(string glyph, SolidColorBrush color, string text)
{
    public string Glyph { get; } = glyph;
    public SolidColorBrush Color { get; } = color;
    public string Text { get; } = text;
}

public sealed class ThumbItem : ObservableObject
{
    private BitmapSource? _image;

    public ThumbItem(int? page, bool isBlank, bool isFront)
    {
        Page = page;
        IsFront = isFront;
        var side = isFront ? "Front" : "Back";
        Caption = page is int n ? $"{side} · page {n}" : isBlank ? $"{side} · blank" : $"{side} · none";
        Placeholder = page is not null ? "" : isBlank ? "Blank" : "Nothing\nprinted";
    }

    public int? Page { get; }
    public bool IsFront { get; }
    public string Caption { get; }
    public string Placeholder { get; }
    public Brush Border => IsFront ? Palette.Blue : Palette.Yellow;

    public BitmapSource? Image
    {
        get => _image;
        set { _image = value; OnPropertyChanged(); }
    }
}

public sealed class SheetItem(int number, ThumbItem front, ThumbItem back)
{
    public string Title { get; } = $"Sheet {number}";
    public ThumbItem Front { get; } = front;
    public ThumbItem Back { get; } = back;
}

/// <summary>Everything the main window shows.</summary>
public sealed class MainViewModel : ObservableObject
{
    private readonly AppSettings _settings;
    private readonly string _settingsPath;
    private List<PageSource> _pages = [];
    private Step _step = Step.Side1;
    private bool _isLoading;
    private bool _isTestDocument;
    private string? _selectedPrinter;
    private int _revision;

    public MainViewModel(string settingsPath)
    {
        _settingsPath = settingsPath;
        _settings = AppSettings.Load(settingsPath);

        ChooseFilesCommand = new RelayCommand(ChooseFiles, () => !IsLoading);
        ClearCommand = new RelayCommand(Clear);
        LoadTestCommand = new RelayCommand(LoadTestDocument);
        RemoveFileCommand = new RelayCommand(p => { if (p is FileItem f) RemoveFile(f); });
        MoveUpCommand = new RelayCommand(p => { if (p is FileItem f) MoveFile(f, -1); }, p => p is FileItem f && f.Number > 1);
        MoveDownCommand = new RelayCommand(p => { if (p is FileItem f) MoveFile(f, 1); }, p => p is FileItem f && f.Number < Files.Count);
        PrintSide1Command = new RelayCommand(async () => await PrintAsync(PrintSide.One), () => CanPrint);
        PrintSide2Command = new RelayCommand(async () => await PrintAsync(PrintSide.Two), () => CanPrint && Plan.NeedsSecondSide);
        SaveSide1Command = new RelayCommand(async () => await SaveAsync(PrintSide.One), () => HasDocument && !IsLoading);
        SaveSide2Command = new RelayCommand(async () => await SaveAsync(PrintSide.Two), () => HasDocument && Plan.NeedsSecondSide && !IsLoading);
        StackLoadedCommand = new RelayCommand(() => CurrentStep = Step.Side2);
        PrintAgainCommand = new RelayCommand(() => CurrentStep = Step.Side1);
        GoToStepCommand = new RelayCommand(p => { if (p is Step s && IsAvailable(s)) CurrentStep = s; });
        RefreshPrintersCommand = new RelayCommand(RefreshPrinters);
        OpenPrinterSettingsCommand = new RelayCommand(OpenPrinterSettings);
        ResetSettingsCommand = new RelayCommand(() => { _settings.ResetPaperOptions(); SaveSettings(); });
    }

    /// <summary>The window, for dialogs.</summary>
    public Window? Owner { get; set; }

    // Commands

    public ICommand ChooseFilesCommand { get; }
    public ICommand ClearCommand { get; }
    public ICommand LoadTestCommand { get; }
    public ICommand RemoveFileCommand { get; }
    public ICommand MoveUpCommand { get; }
    public ICommand MoveDownCommand { get; }
    public ICommand PrintSide1Command { get; }
    public ICommand PrintSide2Command { get; }
    public ICommand SaveSide1Command { get; }
    public ICommand SaveSide2Command { get; }
    public ICommand StackLoadedCommand { get; }
    public ICommand PrintAgainCommand { get; }
    public ICommand GoToStepCommand { get; }
    public ICommand RefreshPrintersCommand { get; }
    public ICommand OpenPrinterSettingsCommand { get; }
    public ICommand ResetSettingsCommand { get; }

    // Settings

    public bool AddBlankBack
    {
        get => _settings.AddBlankBack;
        set { _settings.AddBlankBack = value; SaveSettings(); }
    }

    public bool ReverseSide2
    {
        get => _settings.ReverseSide2;
        set { _settings.ReverseSide2 = value; SaveSettings(); }
    }

    public bool Side2TopsUp
    {
        get => _settings.Side2TopsUp;
        set { _settings.Side2TopsUp = value; SaveSettings(); }
    }

    public bool ShowPrintDialog
    {
        get => _settings.ShowPrintDialog;
        set { _settings.ShowPrintDialog = value; SaveSettings(); }
    }

    public bool HasSeenWelcome
    {
        get => _settings.HasSeenWelcome;
        set { _settings.HasSeenWelcome = value; _settings.Save(_settingsPath); }
    }

    private void SaveSettings()
    {
        _settings.Save(_settingsPath);
        Rebuild(resetStep: false, documentChanged: false);
    }

    // Printers

    public ObservableCollection<string> Printers { get; } = [];

    public string? SelectedPrinter
    {
        get => _selectedPrinter;
        set
        {
            if (value == _selectedPrinter) return;
            _selectedPrinter = value;
            if (value is not null)
            {
                _settings.PrinterName = value;
                _settings.Save(_settingsPath);
            }
            OnPropertyChanged();
            OnPropertyChanged(nameof(PrinterLabel));
        }
    }

    public bool HasPrinters => Printers.Count > 0;
    public bool NoPrinters => Printers.Count == 0;
    public string PrinterLabel => SelectedPrinter is null ? "" : $"Printer: {SelectedPrinter}";

    public void RefreshPrinters()
    {
        var names = PrintService.PrinterNames();
        Printers.Clear();
        foreach (var name in names) Printers.Add(name);
        _selectedPrinter = PrinterChooser.Choose(_settings.PrinterName, names, PrintService.DefaultPrinterName());
        OnAllChanged();
    }

    public static void OpenPrinterSettings() =>
        Process.Start(new ProcessStartInfo("ms-settings:printers") { UseShellExecute = true });

    // Document

    public ObservableCollection<FileItem> Files { get; } = [];
    public ObservableCollection<SheetItem> Sheets { get; } = [];
    public ObservableCollection<NoteItem> Notes { get; } = [];

    public bool IsLoading
    {
        get => _isLoading;
        private set { _isLoading = value; OnPropertyChanged(); }
    }

    public bool HasDocument => _pages.Count > 0;
    public bool HasFiles => Files.Count > 0;
    public bool NoFiles => Files.Count == 0;
    public bool ShowMoveButtons => Files.Count > 1;
    public bool IsTestDocument => _isTestDocument;
    public bool IsLibreOfficeInstalled => OfficeConverter.LibreOfficePath is not null;

    public DuplexPlan Plan => new(_pages.Count, _settings.AddBlankBack, _settings.ReverseSide2);

    public string PageCountText => Plan.PageCount.ToString();
    public string PageCountLabel => Plan.PageCount == 1 ? "page" : "pages";
    public string SheetCountText => Plan.SheetCount.ToString();
    public string SheetCountLabel => Plan.SheetCount == 1 ? "sheet of paper" : "sheets of paper";

    private string JobName
    {
        get
        {
            if (Files.Count == 0) return "Document";
            var first = Path.GetFileNameWithoutExtension(Files[0].Name);
            return Files.Count == 1 ? first : $"{first} and {Files.Count - 1} more";
        }
    }

    public async Task AddFilesAsync(IEnumerable<string> paths)
    {
        var list = paths.ToList();
        if (list.Count == 0 || IsLoading || Owner is null) return;
        IsLoading = true;
        var problems = new List<string>();
        try
        {
            foreach (var path in list)
            {
                try
                {
                    var file = await DocumentLoader.LoadAsync(path, Owner);
                    if (_isTestDocument)
                    {
                        Files.Clear();
                        _isTestDocument = false;
                    }
                    Files.Add(new FileItem(file, Files.Count));
                }
                catch (DocumentException e)
                {
                    problems.Add(e.Message);
                }
                catch (Exception e)
                {
                    problems.Add($"“{Path.GetFileName(path)}” couldn't be opened: {e.Message}");
                }
            }
        }
        finally
        {
            IsLoading = false;
        }
        Rebuild(resetStep: true, documentChanged: true);

        if (problems.Count > 0)
            ShowMessage(problems.Count == 1 ? "A file couldn't be added" : $"{problems.Count} files couldn't be added",
                string.Join("\n\n", problems), MessageBoxImage.Warning);
    }

    private async void ChooseFiles()
    {
        var dialog = new OpenFileDialog
        {
            Title = "Choose documents to print",
            Multiselect = true,
            Filter = DocumentLoader.OpenFilter,
        };
        if (dialog.ShowDialog(Owner) == true)
            await AddFilesAsync(dialog.FileNames);
    }

    private void RemoveFile(FileItem item)
    {
        var remaining = Files.Where(f => f != item).Select(f => f.File).ToList();
        ReplaceFiles(remaining);
        if (Files.Count == 0) _isTestDocument = false;
        Rebuild(resetStep: true, documentChanged: true);
    }

    private void MoveFile(FileItem item, int offset)
    {
        var list = Files.Select(f => f.File).ToList();
        int index = item.Number - 1, target = index + offset;
        if (target < 0 || target >= list.Count) return;
        (list[index], list[target]) = (list[target], list[index]);
        ReplaceFiles(list);
        Rebuild(resetStep: true, documentChanged: true);
    }

    private void ReplaceFiles(IEnumerable<LoadedFile> files)
    {
        var list = files.ToList();
        Files.Clear();
        foreach (var file in list) Files.Add(new FileItem(file, Files.Count));
    }

    public void Clear()
    {
        Files.Clear();
        _isTestDocument = false;
        Rebuild(resetStep: true, documentChanged: true);
    }

    public void LoadTestDocument()
    {
        ReplaceFiles([TestDocument.Make()]);
        _isTestDocument = true;
        Rebuild(resetStep: true, documentChanged: true);
    }

    /// <summary>Recomputes everything that depends on the files or the settings.</summary>
    private void Rebuild(bool resetStep, bool documentChanged)
    {
        if (documentChanged)
        {
            _pages = Files.SelectMany(f => f.File.Pages).ToList();
            _revision++;
        }
        if (resetStep) _step = Step.Side1;

        var plan = Plan;

        Sheets.Clear();
        foreach (var sheet in plan.Sheets)
        {
            var back = sheet.Back;
            Sheets.Add(new SheetItem(sheet.Number,
                new ThumbItem(sheet.Front, false, isFront: true),
                new ThumbItem(back is { IsBlank: false } b ? b.Page : null, back is { IsBlank: true }, isFront: false)));
        }
        _ = LoadThumbnailsAsync(_revision);

        Notes.Clear();
        if (_isTestDocument)
            Notes.Add(new NoteItem("", Palette.Blue, "This is the test print. Follow the three steps on the right, then check the two sheets."));
        if (plan.PageCount == 1)
            Notes.Add(new NoteItem("", Palette.Blue, "This document has only one page, so there's no side 2. Just print side 1."));
        else if (plan.AddsBlankPage)
            Notes.Add(new NoteItem("", Palette.Yellow, "Odd number of pages: the last sheet gets a blank back, so the whole stack goes through again and comes out together."));
        else if (plan.RemoveLastSheetBeforeSide2)
            Notes.Add(new NoteItem("", Palette.Orange, $"Odd number of pages: take the last sheet (page {plan.PageCount}) out of the stack before you print side 2."));

        OnAllChanged();
        CommandManager.InvalidateRequerySuggested();
    }

    private async Task LoadThumbnailsAsync(int revision)
    {
        var thumbs = Sheets.SelectMany(s => new[] { s.Front, s.Back }).Where(t => t.Page is not null).ToList();
        foreach (var thumb in thumbs)
        {
            await Dispatcher.Yield(DispatcherPriority.Background);
            if (revision != _revision) return; // the document changed meanwhile
            try
            {
                var page = _pages[thumb.Page!.Value - 1];
                thumb.Image = await page.RenderBitmapAsync(96 * 180 / page.Size.Width); // about 180 pixels wide
            }
            catch (Exception)
            {
                // A thumbnail that fails to render just stays empty.
            }
        }
    }

    // Steps

    public Step CurrentStep
    {
        get => _step;
        set { _step = value; OnAllChanged(); }
    }

    public bool IsAvailable(Step step) => !HasDocument
        ? step == Step.Side1
        : step is Step.Side1 or Step.Done || Plan.NeedsSecondSide;

    private StepState StateOf(Step step) => step == _step ? StepState.Current : step < _step ? StepState.Done : StepState.Upcoming;

    public StepState Side1State => StateOf(Step.Side1);
    public StepState FlipState => StateOf(Step.Flip);
    public StepState Side2State => StateOf(Step.Side2);
    public StepState DoneState => StateOf(Step.Done);
    public bool Side1Available => IsAvailable(Step.Side1);
    public bool FlipAvailable => IsAvailable(Step.Flip);
    public bool Side2Available => IsAvailable(Step.Side2);
    public bool DoneAvailable => IsAvailable(Step.Done);

    private bool OnePageOnly => HasDocument && !Plan.NeedsSecondSide;
    public string Side1Summary => "The odd pages: 1, 3, 5 …";
    public string FlipSummary => OnePageOnly ? "Not needed for a one-page document" : "Turn the stack over and load it again";
    public string Side2Summary => OnePageOnly ? "Not needed for a one-page document" : "The even pages, on the backs";
    public string DoneSummary => "Check your pages";

    public string Side1Detail => HasDocument
        ? $"Prints the odd pages {DuplexPlan.Describe(Plan.Side1)} on {Plan.Side1.Count} sheet{(Plan.Side1.Count == 1 ? "" : "s")}."
        : "Add a document on the left first.";

    public bool ShowOnePageNote => OnePageOnly;

    public string Side2Detail
    {
        get
        {
            var plan = Plan;
            var evens = plan.Side2.Where(s => !s.IsBlank).Select(s => s.Page).OrderBy(n => n).ToList();
            var lines = new List<string> { $"Prints the even pages {DuplexPlan.Describe(evens)} on the backs." };
            if (plan.AddsBlankPage)
                lines.Add(plan.ReverseSide2
                    ? "Starts with a blank page, so the last sheet goes through too."
                    : "Ends with a blank page, so the last sheet goes through too.");
            if (plan.ReverseSide2) lines.Add("In reverse order (Reverse side 2 is on).");
            if (_settings.Side2TopsUp) lines.Add("Stack loaded with the tops up (Tops up is on).");
            return string.Join("\n", lines);
        }
    }

    public bool RemoveLastSheet => Plan.RemoveLastSheetBeforeSide2;
    public string RemoveLastSheetText => $"Take out the sheet with page {Plan.PageCount} on it. It has no back, so it stays out.";
    public string CheckLastSheetText => $"Make sure the sheet with page {Plan.PageCount} is out of the stack.";

    public IReadOnlyList<string> FlipInstructions
    {
        get
        {
            var steps = new List<string>
            {
                "Wait for the last sheet, then take the stack from the front tray. Keep the sheets in the same order.",
            };
            if (Plan.RemoveLastSheetBeforeSide2) steps.Add(RemoveLastSheetText);
            steps.Add("Hold the stack upright with the printed side toward you and the tops pointing up.");
            steps.Add(_settings.Side2TopsUp
                ? "Turn it around, like turning the page of a book, so the printed side faces away from you. The tops still point up."
                : "Tip it over forwards, so the printed side faces away from you and the tops point down.");
            steps.Add("Load it back in the rear tray just like that.");
            return steps.Select((s, i) => $"{i + 1}.  {s}").ToList();
        }
    }

    public string DoneText => Plan.NeedsSecondSide || !HasDocument
        ? "Take the stack from the front tray. If page 1 isn't on top, turn the whole stack over."
        : "Take your page from the front tray.";

    // Printing

    private bool CanPrint => HasDocument && HasPrinters && !IsLoading;

    private IReadOnlyList<PageSource>? SidePages(PrintSide side)
    {
        if (!HasDocument) return null;
        var plan = Plan;
        if (side == PrintSide.One) return plan.Side1.Select(n => _pages[n - 1]).ToList();
        if (!plan.NeedsSecondSide) return null;
        var blankSize = _pages[^1].Size;
        return plan.Side2.Select(s => s.IsBlank ? new BlankPageSource(blankSize) : _pages[s.Page - 1]).ToList();
    }

    private async Task PrintAsync(PrintSide side)
    {
        var pages = SidePages(side);
        if (pages is null) return;
        if (SelectedPrinter is null)
        {
            ShowNoPrinter();
            return;
        }

        IsLoading = true;
        PrintOutcome outcome;
        try
        {
            if (!await PrepareAsync(pages)) return;
            outcome = await PrintService.PrintAsync(pages, SelectedPrinter, ShowPrintDialog, $"{JobName} – side {(int)side}");
        }
        finally
        {
            IsLoading = false;
        }

        switch (outcome)
        {
            case PrintOutcome.Printed:
                CurrentStep = side == PrintSide.One ? (Plan.NeedsSecondSide ? Step.Flip : Step.Done) : Step.Done;
                break;
            case PrintOutcome.PrinterMissing:
                if (Ask($"“{SelectedPrinter}” isn't available",
                        "The printer may have been removed. Pick another printer at the top of the window, or add it again in Settings > Bluetooth & devices > Printers & scanners.\n\nOpen printer settings now?"))
                    OpenPrinterSettings();
                RefreshPrinters();
                break;
            case PrintOutcome.Failed:
                ShowMessage("Printing didn't start",
                    "Windows couldn't set up the print job. Try again, or save the side as a PDF and print it from another app.",
                    MessageBoxImage.Error);
                break;
        }
    }

    /// <summary>Renders slow pages (PDF) ahead of printing or saving.</summary>
    private async Task<bool> PrepareAsync(IReadOnlyList<PageSource> pages)
    {
        try
        {
            foreach (var page in pages.Distinct()) await page.PrepareAsync();
            return true;
        }
        catch (Exception e)
        {
            ShowMessage("A page couldn't be prepared", $"Windows couldn't render a page of this document: {e.Message}", MessageBoxImage.Error);
            return false;
        }
    }

    private async Task SaveAsync(PrintSide side)
    {
        var pages = SidePages(side);
        if (pages is null) return;
        var dialog = new SaveFileDialog
        {
            Title = side == PrintSide.One ? "Save side 1 (odd pages)" : "Save side 2 (even pages, in print order)",
            Filter = "PDF|*.pdf",
            FileName = $"{JobName} – side {(int)side}.pdf",
        };
        if (dialog.ShowDialog(Owner) != true) return;
        try
        {
            IsLoading = true;
            if (!await PrepareAsync(pages)) return;
            Mouse.OverrideCursor = Cursors.Wait;
            PrintService.SavePdf(pages, dialog.FileName);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            ShowMessage("Couldn't save the PDF", $"Duplex Helper couldn't write “{Path.GetFileName(dialog.FileName)}”. Try another folder.", MessageBoxImage.Error);
        }
        finally
        {
            Mouse.OverrideCursor = null;
            IsLoading = false;
        }
    }

    // Messages

    public void ShowNoPrinter()
    {
        if (Ask("No printer found",
                "Duplex Helper can't find a printer. Add your Canon G3020 in Settings > Bluetooth & devices > Printers & scanners, then come back and try again.\n\nOpen printer settings now?"))
            OpenPrinterSettings();
    }

    private void ShowMessage(string title, string message, MessageBoxImage icon)
    {
        if (Owner is null) MessageBox.Show(message, title, MessageBoxButton.OK, icon);
        else MessageBox.Show(Owner, message, title, MessageBoxButton.OK, icon);
    }

    private bool Ask(string title, string message) =>
        (Owner is null
            ? MessageBox.Show(message, title, MessageBoxButton.YesNo, MessageBoxImage.Question)
            : MessageBox.Show(Owner, message, title, MessageBoxButton.YesNo, MessageBoxImage.Question)) == MessageBoxResult.Yes;
}
