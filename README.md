# Duplex Helper

Two-sided printing for the Canon PIXMA G3020, or any printer without automatic duplex, on **Mac** and **Windows**.

It prints the odd pages, shows you how to turn the stack over, then prints the even pages on the backs.

| | Mac | Windows |
| --- | --- | --- |
| Needs | macOS 14 Sonoma or later | Windows 10 (1809) or Windows 11 |
| Built with | SwiftUI, PDFKit, AppKit | WPF, .NET 10, Windows' built-in PDF engine |
| Code | [`macos/`](macos) | [`windows/`](windows) |

Neither version uses third-party code or connects to the internet.

- [Install on Mac](#install-on-mac)
- [Install on Windows](#install-on-windows)
- [Using it](#using-it)
- [First run: the test print](#first-run-the-test-print)
- [Settings](#settings)

---

## Install on Mac

The Mac version is built from source with Xcode. The first time takes about 10 minutes, most of it downloading Xcode.

### 1. Install Xcode (one time only)

1. Install **Xcode** from the Mac App Store.
2. Open Xcode once, click **Agree** to the licence, and let it install its components.
3. In **Terminal** (Applications › Utilities), point the command-line tools at Xcode and finish its setup:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

```bash
sudo xcodebuild -runFirstLaunch
```

```bash
sudo xcodebuild -license accept
```

Check that it works. This should print an Xcode version with no errors:

```bash
xcodebuild -version
```

### 2. Get the code

Clone the repository (or click **Code › Download ZIP** on GitHub and unzip it):

```bash
git clone https://github.com/hbabaria/duplex-canon-g3020.git
```

```bash
cd duplex-canon-g3020/macos
```

### 3. Build

```bash
xcodebuild -project DuplexHelper.xcodeproj -scheme DuplexHelper -configuration Release -derivedDataPath build -destination 'platform=macOS'
```

Wait for `** BUILD SUCCEEDED **`.

### 4. Copy to Applications

```bash
cp -R "build/Build/Products/Release/Duplex Helper.app" /Applications/
```

Open **Duplex Helper** from Launchpad or the Applications folder. If macOS says it can't be opened, right-click the app, choose **Open**, then click **Open** again (only needed once).

### Updating on Mac

From the `duplex-canon-g3020` folder, get the latest code, then repeat steps 3 and 4 from the `macos` folder:

```bash
git pull
```

### Mac troubleshooting

| Problem | Fix |
| --- | --- |
| `A required plugin failed to load` or `Library not loaded: …CoreSimulator` | Run `sudo xcodebuild -runFirstLaunch`, then build again. |
| `xcode-select: error: tool 'xcodebuild' requires Xcode` | Run the `xcode-select -s` command from step 1. |
| `You have not agreed to the Xcode license` | Run `sudo xcodebuild -license accept`. |
| `WARNING: Using the first of multiple matching destinations` | Harmless. The `-destination 'platform=macOS'` option hides it. |

### Uninstall on Mac

Drag **Duplex Helper** from Applications to the Bin. To also forget its settings:

```bash
defaults delete local.duplexhelper.DuplexHelper
```

---

## Install on Windows

There are two ways: download the ready-made app, or build it yourself. Both install for your user only and don't need administrator rights.

### Option A: download (easiest)

1. Open the repository's [**Releases**](https://github.com/hbabaria/duplex-canon-g3020/releases) page and download **DuplexHelper-Windows-x64.zip** from the latest release.
2. Right-click the zip, choose **Extract All…**, and move **DuplexHelper.exe** somewhere permanent, for example a new folder `Documents\Duplex Helper`.
3. Double-click **DuplexHelper.exe**. The app isn't code-signed, so Windows may show **"Windows protected your PC"**. Click **More info**, then **Run anyway** (only needed once).
4. To add it to the Start menu, right-click **DuplexHelper.exe** and choose **Pin to Start**.

If there's no release yet, use option B, or download the zip from the latest successful run on the repository's **Actions** tab (you need to be signed in to GitHub).

### Option B: build from source

#### 1. Install the tools (one time only)

Open **PowerShell** from the Start menu and install Git and the .NET 10 SDK:

```powershell
winget install --id Git.Git -e
```

```powershell
winget install --id Microsoft.DotNet.SDK.10 -e
```

Close PowerShell and open a new window, so it can find the new tools. Check that .NET works. This should list a version starting with 10:

```powershell
dotnet --list-sdks
```

#### 2. Get the code

```powershell
git clone https://github.com/hbabaria/duplex-canon-g3020.git
```

```powershell
cd duplex-canon-g3020\windows
```

#### 3. Build and install

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
```

This builds a standalone copy of the app (about 2 minutes the first time), installs it in `%LOCALAPPDATA%\Programs\Duplex Helper`, and adds **Duplex Helper** to the Start menu. Add `-DesktopShortcut` to the end of the command for a desktop shortcut too.

Open **Duplex Helper** from the Start menu.

### Updating on Windows

From the `duplex-canon-g3020\windows` folder:

```powershell
git pull
```

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
```

### Windows troubleshooting

| Problem | Fix |
| --- | --- |
| `winget` isn't recognised | Install **App Installer** from the Microsoft Store, or download Git from git-scm.com and .NET from dotnet.microsoft.com/download/dotnet/10.0. |
| `The .NET 10 SDK is needed` or `dotnet` isn't recognised | Install the SDK (step 1), then open a **new** PowerShell window. |
| `running scripts is disabled on this system` | Use the full command from step 3, which includes `-ExecutionPolicy Bypass`. |
| "Windows protected your PC" | Click **More info**, then **Run anyway**. |
| Word, Excel or PowerPoint files won't open | These need Microsoft Office or LibreOffice installed. Or save the file as a PDF first. |
| HEIC or WebP photos won't open | Install **HEIF Image Extensions** or **Webp Image Extensions** from the Microsoft Store. |

### Uninstall on Windows

From the `windows` folder:

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1 -Uninstall
```

If you used option A, just delete **DuplexHelper.exe**. Settings are kept in `%APPDATA%\DuplexHelper`. Delete that folder to forget them.

---

## Using it

1. **Add a document.** Drop files on the window or click **Choose Files…**. Several files are combined into one job, in the order you add them. You can reorder or remove them.
2. **Check the sheet map.** Each card is one sheet of paper: the front (blue) and the back (yellow).
3. **Step 1: Print side 1.** Put plain A4 paper in the rear tray, print side facing you. On Mac the even pages (the backs) are printed first, last page first; on Windows the odd pages (1, 3, 5 …).
4. **Step 2: Flip the stack.** Follow the animation and instructions, then click **The stack is loaded**.
5. **Step 3: Print side 2.** The other pages are printed on the other side. On Mac this is the odd pages, ending with page 1.
6. **Done.** On Mac the stack comes out in order with page 1 on top. On Windows, turn the stack over if page 1 isn't on top.

Printing uses actual size (no scaling), portrait, A4 plain paper. You can turn the print dialog on or off, or save each side as a PDF.

### File types

| | Mac | Windows |
| --- | --- | --- |
| PDF | ✓ | ✓ |
| Pictures: JPEG, PNG, TIFF, GIF | ✓ | ✓ |
| Pictures: HEIC, WebP | ✓ | ✓ with the free Microsoft Store image extensions |
| Plain text, RTF | ✓ | ✓ |
| Word (.doc, .docx), ODT, HTML | ✓ | with Microsoft Word or LibreOffice |
| Excel, PowerPoint and others | with LibreOffice | with Microsoft Office or LibreOffice |

Text documents are laid out on A4 with 2 cm margins. Pictures go one per page, centred, and are turned sideways if they are wider than tall. Password-protected PDFs ask for the password.

## First run: the test print

Canon doesn't say which edge of the paper feeds first or how the pages stack, so the app starts with a 4-page test on 2 sheets.

| What you see | What to do |
| --- | --- |
| 2 behind 1 and 4 behind 3, all upright | Nothing. Your settings are right. |
| 4 behind 1 | Turn on **Reverse the order of side 2**. |
| The backs are upside down | Turn on **Load side 2 with the tops pointing up**. |
| Side 2 printed over side 1 | When you reload, the printed side must face away from you. |

You can run the test again at any time with **Test Print** at the top of the window.

## Settings

All settings are remembered.

- **Add a blank back for an odd page count** (on): the last sheet goes through again, so the whole stack comes out together. When off, you take the last sheet out before side 2.
- **Finish with page 1 on top** (Mac only, on): prints the even pages first and the odd pages last, so the finished stack is in order with page 1 on top and no sheets need turning. Turn off to print the odd pages first. While it's on, an odd page count always gets a blank back.
- **Reverse the order of side 2** (off).
- **Load side 2 with the tops pointing up** (off). The flip instructions and animation change to match.
- **Print a reload arrow** (Mac only, on): a small grey arrow in the top-left corner of the pages printed in step 1, pointing at the top edge. Before step 3, peek at the back of the stack to check the arrows point the way the instructions say.
- **Print long documents in batches of** (Mac only, 20 sheets): a paper jam then only spoils one batch. The last batch is printed first; put each finished batch face up on top of the pile, and the whole document ends up in order with page 1 on top.
- **Show the print dialog** (on for Windows, off for Mac). When off, each side goes straight to the selected printer.

The printer you pick is remembered. Otherwise the app selects any printer whose name contains G3020 (or another G30x0), and if there is none, the system default.

## For developers

**Mac:** open `macos/DuplexHelper.xcodeproj` in Xcode 15 or later and press **⌘R** to run or **⌘U** to test. From Terminal, in the `macos` folder:

```bash
xcodebuild test -project DuplexHelper.xcodeproj -scheme DuplexHelper -destination 'platform=macOS'
```

**Windows:** open `windows/DuplexHelper.sln` in Visual Studio 2022 or later (with the ".NET desktop development" workload), or use the command line, in the `windows` folder:

```powershell
dotnet test DuplexHelper.sln
```

```powershell
dotnet run --project src\DuplexHelper
```

The page-ordering logic and its unit tests are in `windows/src/DuplexHelper.Core`, which also builds and tests on macOS and Linux.

Every push to `main` builds and tests both versions on GitHub Actions. Pushing a tag such as `v1.0.0` also publishes a release with the Windows download.

### Layout

```
macos/
  DuplexHelper/          Swift app: App, Model, Services, Views, Assets
  DuplexHelperTests/     Unit tests
windows/
  src/DuplexHelper.Core/ Page ordering, printer choice, settings, PDF writer (no Windows code)
  src/DuplexHelper/      WPF app: Documents, Printing, ViewModels, Controls, Views
  tests/                 Unit tests (MSTest)
  install.ps1            Build-and-install script
.github/workflows/       Builds and tests both versions
```
