# Changelog

## 0.1 (Build 6) - 2026-12-24

- About shows the version and build at the bottom, and says when an update is available.

## 0.1 (Build 5) - 2026-12-24

- The app asks you to update, with a button to open TestFlight, when `version.txt` in this repository names a newer build. The button opens the TestFlight app.

## 0.1 (Build 4) - 2026-12-24

### Security

- The app only accepts the API's certificate when it chains to a Let's Encrypt root, so a proxy that inspects traffic is refused. On such a network, only data already saved on the device is shown.

### Project

- The API key moved to `App/Secrets.plist`, which is not part of the repository.
- MIT license.

## 0.1 (Build 3) - 2026-12-24

First version in this changelog, available on TestFlight.

### Features

- Feed of latest victims, grouped under Today, Yesterday and Earlier, with country and sector filters shown as removable chips
- Search by company or domain, country and sector
- Group list and profiles: activity, contact methods, MITRE ATT&CK, vulnerabilities and tools
- Victim pages with infostealer exposure and a blurred leak-site screenshot
- Statistics from a single summary request, with tappable groups, sectors and countries
- Share button on victim and group pages
- 30-minute local cache, with the age of the data and an offline notice
- About: legal disclaimer, cache age and cache reset
