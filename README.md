# Duplex Helper

Two-sided printing for the Canon PIXMA G3020, or any printer without automatic duplex, on **Mac**, **Windows** and **iPad**.

It prints the odd pages, shows you how to turn the stack over, then prints the even pages on the backs.

| | Mac | Windows | iPad |
| --- | --- | --- | --- |
| Needs | macOS 14 Sonoma or later | Windows 10 (1809) or Windows 11 | iPadOS 17 or later, and a Mac to install it from |
| Built with | SwiftUI, PDFKit, AppKit | WPF, .NET 10, Windows' built-in PDF engine | SwiftUI, PDFKit, UIKit, AirPrint |
| Code | [`macos/`](macos) | [`windows/`](windows) | [`ipados/`](ipados) |

No version uses third-party code or connects to the internet (except to your printer).

- [Install on Mac](#install-on-mac)
- [Install on Windows](#install-on-windows)
- [Install on iPad](#install-on-ipad)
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

## Install on iPad

Apps that aren't in the App Store have to be installed on an iPad from a Mac with Xcode. You need:

- a Mac with **Xcode** (see [Install on Mac](#1-install-xcode-one-time-only), step 1)
- an iPad with **iPadOS 17** or later, and a cable to connect it to the Mac
- an **Apple Account** (the free one you use for the App Store is enough)

### 1. Get the code

In **Terminal** on the Mac:

```bash
git clone https://github.com/hbabaria/duplex-canon-g3020.git
```

```bash
open duplex-canon-g3020/ipados/DuplexHelper.xcodeproj
```

If you already cloned it for the Mac version, run `git pull` in the `duplex-canon-g3020` folder instead, then open `ipados/DuplexHelper.xcodeproj`.

### 2. Sign in to Xcode (one time only)

1. In Xcode, choose **Xcode › Settings… › Accounts**, click **+**, and sign in with your Apple Account.
2. In the left column of the project window, click **DuplexHelper** (the blue icon at the top), then the **DuplexHelper** target, then **Signing & Capabilities**.
3. Next to **Team**, choose your name (it says *Personal Team*).
4. If Xcode says the bundle identifier isn't available, change **Bundle Identifier** to something of your own, such as `com.yourname.duplexhelper`.

### 3. Prepare the iPad (one time only)

1. Connect the iPad to the Mac with the cable. Unlock it and tap **Trust**.
2. On the iPad, open **Settings › Privacy & Security › Developer Mode**, turn it on and let the iPad restart. (The option only appears after the iPad has been connected to Xcode.)

### 4. Install

1. In the bar at the top of the Xcode window, click the device name and choose your iPad.
2. Press **⌘R** (or the ▶ button). Xcode builds the app and installs it. The first time takes a few minutes.
3. The first time it opens, the iPad says the developer isn't trusted. Go to **Settings › General › VPN & Device Management**, tap your Apple Account, and tap **Trust**.

Duplex Helper is now on the Home Screen. You can disconnect the cable.

**With a free Apple Account the app stops opening after 7 days.** Connect the iPad and press **⌘R** again to renew it; your settings are kept. A paid [Apple Developer Program](https://developer.apple.com/programs/) membership makes it last a year and lets you share it with others through TestFlight.

### How the iPad version differs

- **Printer:** iPadOS prints with AirPrint, so the Canon G3020 must be on the same Wi-Fi as the iPad. iPadOS doesn't let apps list printers, so pick your printer once, with the printer button at the top or in the print options. Duplex Helper remembers it and checks it is switched on.
- **Print options:** with **Show print options** off, each side goes straight to the remembered printer. iPadOS doesn't let apps choose the paper type, so the printer uses its own setting (plain paper unless you've changed it).
- **Adding files:** tap **Choose Files**, drag files in from Files, Mail or Photos in Split View, or use **Share › Duplex Helper** in another app.
- **Word, Excel, PowerPoint, Pages, Numbers and Keynote** files are laid out by iPadOS's built-in viewer, which can differ a little from the original. For an exact copy, export the file as a PDF first. ODT files aren't supported.

### Update or uninstall on iPad

To update, run `git pull` in the `duplex-canon-g3020` folder, open the project and press **⌘R** with the iPad connected. To uninstall, touch and hold the app icon and choose **Remove App**.

---

## Using it

1. **Add a document.** Drop files on the window or click **Choose Files…** (on iPad, tap **Choose Files** or drag files in). Several files are combined into one job, in the order you add them. You can reorder or remove them.
2. **Check the sheet map.** Each card is one sheet of paper: the front (blue) and the back (yellow).
3. **Step 1: Print side 1.** Put plain A4 paper in the rear tray, print side facing you. The odd pages (1, 3, 5 …) are printed.
4. **Step 2: Flip the stack.** Follow the animation and instructions, then click **The stack is loaded**.
5. **Step 3: Print side 2.** The even pages (2, 4, 6 …) are printed on the backs.
6. **Done.** If page 1 isn't on top, turn the stack over.

Printing uses actual size (no scaling), portrait, A4 plain paper. You can turn the print dialog on or off, or save each side as a PDF.

### File types

| | Mac | Windows | iPad |
| --- | --- | --- | --- |
| PDF | ✓ | ✓ | ✓ |
| Pictures: JPEG, PNG, TIFF, GIF | ✓ | ✓ | ✓ |
| Pictures: HEIC, WebP | ✓ | ✓ with the free Microsoft Store image extensions | ✓ |
| Plain text, RTF | ✓ | ✓ | ✓ |
| Word (.doc, .docx), HTML | ✓ | with Microsoft Word or LibreOffice | ✓ (approximate layout) |
| ODT | ✓ | with Microsoft Word or LibreOffice | ✗ |
| Excel, PowerPoint | with LibreOffice | with Microsoft Office or LibreOffice | ✓ (approximate layout) |
| Pages, Numbers, Keynote | ✗ (export as PDF) | ✗ (export as PDF) | ✓ (approximate layout) |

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
- **Reverse the order of side 2** (off).
- **Load side 2 with the tops pointing up** (off). The flip instructions and animation change to match.
- **Show the print dialog** (on). On iPad this is **Show print options**.

The printer you pick is remembered. Otherwise the Mac and Windows versions select any printer whose name contains G3020 (or another G30x0), and if there is none, the system default. The iPad version asks you to pick the printer the first time.

## For developers

**Mac:** open `macos/DuplexHelper.xcodeproj` in Xcode 15 or later and press **⌘R** to run or **⌘U** to test. From Terminal, in the `macos` folder:

```bash
xcodebuild test -project DuplexHelper.xcodeproj -scheme DuplexHelper -destination 'platform=macOS'
```

**iPad:** open `ipados/DuplexHelper.xcodeproj`. It shares the page-ordering code, drawings and unit tests with the Mac version (they live in `macos/`). To run the tests on a simulator, in the `ipados` folder:

```bash
xcodebuild test -project DuplexHelper.xcodeproj -scheme DuplexHelper -destination 'platform=iOS Simulator,name=iPad Air 11-inch (M3)'
```

Use any iPad simulator listed by `xcrun simctl list devices`.

**Windows:** open `windows/DuplexHelper.sln` in Visual Studio 2022 or later (with the ".NET desktop development" workload), or use the command line, in the `windows` folder:

```powershell
dotnet test DuplexHelper.sln
```

```powershell
dotnet run --project src\DuplexHelper
```

The page-ordering logic and its unit tests are in `windows/src/DuplexHelper.Core`, which also builds and tests on macOS and Linux.

Every push builds and tests all three versions on GitHub Actions. Pushing a tag such as `v1.0.0` also publishes a release with the Windows download.

### Layout

```
macos/
  DuplexHelper/          Swift app: App, Model, Services, Views, Assets
  DuplexHelperTests/     Unit tests
ipados/
  DuplexHelper/          iPad app (also uses shared files from macos/)
windows/
  src/DuplexHelper.Core/ Page ordering, printer choice, settings, PDF writer (no Windows code)
  src/DuplexHelper/      WPF app: Documents, Printing, ViewModels, Controls, Views
  tests/                 Unit tests (MSTest)
  install.ps1            Build-and-install script
.github/workflows/       Builds and tests all three versions
```
