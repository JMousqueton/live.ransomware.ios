# Changelog

## 0.1 (Build 13) - 2027-01-01

- Tapping a claim in the widget opens that victim's page.
- Long-press a claim in any list to share it, open its group or open its web page.
- The Feed filter takes several countries and several sectors at once. It can also show claims with no country or no sector.
- The widget can follow one country: long-press it and choose Edit Widget.
- Claims with no real text no longer show an empty "Claim" box.
- Group pages load faster.
- Company logos are kept on the device for 7 days.
- Search lists your recent searches, kept on the device only.
- Fixed wording such as "1 results", and large numbers are written the same way everywhere.

## 0.1 (Build 12) - 2026-12-26

- Saved data is deleted after 24 hours; until then it is still shown when offline.
- About shows when data was last updated instead of the age of the oldest saved copy.

## 0.1 (Build 11) - 2026-12-26

- On wide screens (iPhone Duo open, iPad, large iPhones held sideways), Feed, Search and Groups show the list and the details side by side.

## 0.1 (Build 8) - 2026-12-26

- Victim pages show the website's editorial notices before the claim.
- A red "Emerging" tag marks groups whose first claim is less than 30 days old.
- About links to the privacy policy and has an icon in its heading.

## 0.1 (Build 7) - 2026-12-25

- Group pages show claims per month and the top countries and sectors over six months.
- A coloured dot shows each vulnerability's CVSS severity on group pages.
- Tapping a CVE on a group page opens its page on ransomware.live.
- Home screen widget with this month's count and the latest claims, each with the company logo and group tag, in three sizes.
- Siri and Shortcuts: "Latest victims in France on Ransomware.live".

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
