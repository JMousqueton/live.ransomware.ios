# Ransomware.live for iOS

The iOS app for [Ransomware.live](https://www.ransomware.live): follow the claims ransomware groups publish, search them,
read group profiles and see the trends. Written in SwiftUI, with no third-party libraries.

> Entries are claims made by criminal groups. They have not been verified and may be false or incomplete.
> They must not be used to prospect, solicit or advertise to the listed organisations.

Public beta: [join on TestFlight](https://testflight.apple.com/join/Nw6wue3r). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

<p align="center">
  <img src="docs/screenshots/feed.png" alt="Feed of the latest victims" width="300">
  &nbsp;&nbsp;
  <img src="docs/screenshots/stats.png" alt="Statistics with claims per month and top groups" width="300">
</p>

<p align="center">
  <img src="docs/screenshots/widget-medium.png" alt="Medium widget with this month's count and the three latest claims" width="360">
  &nbsp;&nbsp;
  <img src="docs/screenshots/widget-small.png" alt="Small widget with this month's count and the latest claim" width="170">
</p>

## Features

- **Feed:** latest victims grouped by day, filtered by several countries and sectors; long-press a claim to share it or open its group or web page
- **Search:** by company or domain, country and sector, with your recent searches
- **Groups:** claims per month, top countries and sectors, profile, MITRE ATT&CK techniques, vulnerabilities, tools and contact methods (names only, never addresses)
- **Statistics:** claims per month and top groups, sectors and countries, each tappable
- **Widget and Siri:** a home screen widget for all countries or one, where a tap opens the claim, and "Latest victims in France" from Siri or Shortcuts
- **Wide screens:** list and details side by side on an open iPhone Duo, on iPad and on large iPhones held sideways
- Sharing, and a 30-minute local cache, with copies kept for 24 hours as offline data

## Update check

Each time it comes to the front, the app reads [version.txt](version.txt) from this repository. If the number there is higher than the app's build number, it offers to open TestFlight. Change the file only once that build can be installed by testers. If you fork the app, change the address in `App/Data/UpdateCheck.swift`.

## Requirements

- Xcode with the iOS 17 SDK or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- A Ransomware.live API Pro key, for live data

## Build

Without a key the app builds and shows invented sample data:

```bash
xcodegen generate
```

Then open `RansomwareLive.xcodeproj` and run.

## API key

The app reads its key for `api-pro.ransomware.live` from `App/Secrets.plist`, which git ignores:

```bash
cp Secrets.example.plist App/Secrets.plist
```

Put your key in `APIToken`. `CVEPassphrase` is optional: it is the website's passphrase for CVE page addresses, and without it a tapped CVE opens the group's page. Then run `xcodegen generate` again. Archiving without a key fails on purpose.

A key shipped inside an app can be extracted by anyone who has the app, so use one you can replace.

## Development notes

- Responses are reused for 30 minutes, across launches. Pulling down on a list fetches fresh data, and About can reset the cache.
- Launch with `-sampleData YES` to show sample data even when a key is present.
- Behind a proxy that inspects HTTPS, the iOS Simulator rejects the certificate
  ("A TLS error caused the secure connection to fail") until it trusts the proxy's root certificate:

```bash
xcrun simctl keychain booted add-root-cert /path/to/root.cer
```

## Publishing your own build

Change the bundle ID (`live.ransomware.ios`) and `DEVELOPMENT_TEAM` in `project.yml`. Archive with `xcodebuild archive`,
then run `xcodebuild -exportArchive`. If the export fails with "Copy failed", run it with
`PATH=/usr/bin:/bin:/usr/sbin:/sbin`: a Homebrew `rsync` causes this.

## Third-party

The title font is [Permanent Marker](https://fonts.google.com/specimen/Permanent+Marker), under the Apache License 2.0
([LICENSE-PermanentMarker.txt](LICENSE-PermanentMarker.txt)).

## License

The code is under the [MIT License](LICENSE).
