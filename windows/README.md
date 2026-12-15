# Duplex Helper for Windows

WPF app for Windows 10 (1809) or Windows 11, built with .NET 10. See the [main README](../README.md#install-on-windows) for install instructions, how to use it, the test print and settings.

## Build and test

In this folder:

```powershell
dotnet test DuplexHelper.sln
```

```powershell
dotnet run --project src\DuplexHelper
```

To build and install it for your user, with a Start menu shortcut:

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
```

## How it works

- **PDFs** are read and rendered with Windows' built-in PDF engine (`Windows.Data.Pdf`) and printed at 300 dpi.
- **Pictures** are decoded with Windows Imaging Component. HEIC and WebP need the free image extensions from the Microsoft Store.
- **Text and RTF** are laid out on A4 with 2 cm margins.
- **Word, Excel, PowerPoint, ODT and HTML** are converted to PDF by Microsoft Office if it is installed, otherwise by LibreOffice (`C:\Program Files\LibreOffice`). Nothing is downloaded.
- **Printing** uses the Windows print system with a print ticket for A4, portrait, plain paper, one-sided, and pages at actual size.
- **Save side PDF** writes each page as a 200 dpi image.
- **Settings** are stored in `%APPDATA%\DuplexHelper\settings.json`.
- The window follows the Windows light or dark mode.

## Layout

```
src/DuplexHelper.Core/  Page ordering, printer choice, settings, PDF writer (cross-platform)
src/DuplexHelper/
  Documents/            Loading and converting files, the test print
  Printing/             Printing and saving PDFs
  ViewModels/           Window state and commands
  Controls/             Step blocks, illustrations, troubleshooting panel
  Views/                Test print and settings windows
tests/                  Unit tests (MSTest)
install.ps1             Build-and-install script
```
