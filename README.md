# Duplex Helper

A small macOS app for manual two-sided printing on a Canon PIXMA G3020 (or any printer without automatic duplex).

It prints the odd pages, shows you how to turn the stack over, then prints the even pages on the backs.

- macOS 14 Sonoma or later
- SwiftUI, PDFKit and AppKit only: no third-party code, no network access

## Install

Duplex Helper is built from source with Xcode. It takes about 10 minutes the first time, most of it downloading Xcode.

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
cd duplex-canon-g3020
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

### Updating

From the `duplex-canon-g3020` folder, get the latest code and repeat steps 3 and 4:

```bash
git pull
```

### Troubleshooting

| Problem | Fix |
| --- | --- |
| `A required plugin failed to load` or `Library not loaded: …CoreSimulator` | Run `sudo xcodebuild -runFirstLaunch`, then build again. |
| `xcode-select: error: tool 'xcodebuild' requires Xcode` | Run the `xcode-select -s` command from step 1. |
| `You have not agreed to the Xcode license` | Run `sudo xcodebuild -license accept`. |
| `WARNING: Using the first of multiple matching destinations` | Harmless. The `-destination 'platform=macOS'` option hides it. |

### Uninstall

Drag **Duplex Helper** from Applications to the Bin. To also forget its settings:

```bash
defaults delete local.duplexhelper.DuplexHelper
```

## Develop and test

Open `DuplexHelper.xcodeproj` in Xcode 15 or later, choose the **DuplexHelper** scheme and **My Mac**, and press **⌘R** to run or **⌘U** to run the unit tests. From Terminal:

```bash
xcodebuild test -project DuplexHelper.xcodeproj -scheme DuplexHelper -destination 'platform=macOS'
```

The app is signed with "Sign to Run Locally", so no Apple developer account is needed.

## Using it

1. **Add a document.** Drop files on the window or click **Choose Files…**. Supported: PDF, JPEG, PNG, HEIC, TIFF, GIF, WebP, plain text, RTF, Word (.doc, .docx), ODT and HTML. If LibreOffice is installed at `/Applications/LibreOffice.app`, Excel, PowerPoint and other files work too. Several files are combined into one job, in the order you add them (you can reorder them).
2. **Check the sheet map.** Each card is one sheet of paper: the front (blue) and the back (yellow).
3. **Step 1: Print side 1.** The odd pages (1, 3, 5 …) are printed.
4. **Step 2: Flip the stack.** Follow the animation and instructions, then click **The stack is loaded**.
5. **Step 3: Print side 2.** The even pages (2, 4, 6 …) are printed on the backs.
6. **Done.** If page 1 isn't on top, turn the stack over.

Printing uses actual size (no scaling), portrait, A4 plain paper. You can turn the macOS print dialog on or off, or save each side as a PDF.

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
- **Show the macOS print dialog** (on).

The printer you pick is remembered. Otherwise the app selects any printer whose name contains G3020 (or another G30x0), and if there is none, the system default.

## Notes

- The app is not sandboxed, so it can run LibreOffice's command-line converter. It makes no network connections.
- Converted documents (text, Word, ODT, HTML) are laid out on A4 with 2 cm margins. Pictures go one per page, centred, and are turned sideways if they are wider than tall.
- Password-protected PDFs ask for the password. PDFs that forbid printing are refused with an explanation.
- Plain paper is requested with the standard CUPS `MediaType` option. Drivers that don't recognise it use the paper type set on the printer.

## Project layout

```
DuplexHelper/
  App/          App entry point
  Model/        Page ordering (DuplexPlan), settings, printer choice, job state
  Services/     File conversion, side PDFs, printing, test document
  Views/        SwiftUI views and illustrations
  Assets.xcassets  App icon and accent colour
DuplexHelperTests/  Unit tests
```
