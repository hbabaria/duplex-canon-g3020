# Duplex Helper for Mac

SwiftUI app for macOS 14 or later. See the [main README](../README.md#install-on-mac) for install instructions, how to use it, the test print and settings.

## Build and test

In this folder:

```bash
xcodebuild -project DuplexHelper.xcodeproj -scheme DuplexHelper -configuration Release -derivedDataPath build -destination 'platform=macOS'
```

```bash
xcodebuild test -project DuplexHelper.xcodeproj -scheme DuplexHelper -destination 'platform=macOS'
```

## Notes

- The app is not sandboxed, so it can run LibreOffice's command-line converter. It makes no network connections.
- Plain paper is requested with the standard CUPS `MediaType` option. Drivers that don't recognise it use the paper type set on the printer.
- PDFs that forbid printing are refused with an explanation.

## Layout

```
DuplexHelper/
  App/             App entry point
  Model/           Page ordering (DuplexPlan), settings, printer choice, job state
  Services/        File conversion, side PDFs, printing, test document
  Views/           SwiftUI views and illustrations
  Assets.xcassets  App icon and accent colour
DuplexHelperTests/ Unit tests
```
