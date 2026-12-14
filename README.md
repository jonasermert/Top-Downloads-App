# Top Downloads

A modern Android-only Flutter app that presents Apple's live top charts. It is
a complete Flutter reimplementation of the original native Android
`Top10Downloader` learning project.

See [CHANGELOG.md](CHANGELOG.md) for release notes.

## Features

- Top free apps, paid apps, and songs
- Switchable Top 10 and Top 25 charts
- Persistent country selection for Germany, Austria, Switzerland, and the US
- Locally saved favorites for apps and songs
- Live data from Apple's Marketing Tools RSS JSON API
- Offline fallback to the last successfully fetched chart, marked as stale with its local fetch time
- Rank changes compared with the previous successful fetch of the same chart
- Search titles and artists or developers and filter by genres in the loaded Top 10 or Top 25, including cached offline charts; filters reset when switching charts
- Pull-to-refresh, loading, empty, and error states
- Store links that open in the external browser or app
- Chart details with artwork, full title, artist or developer, genres, release date, and chart rank; unavailable data is marked and the Apple Store link is clearly labeled
- Responsive one-, two-, and three-column layouts
- Persistent light/dark mode using the Jonas theme
- Material 3 cards, ranking badges, and a gradient chart header

## Stack

- Flutter and Dart
- Material 3 with centralized Jonas design tokens
- Riverpod for application and asynchronous state
- `http` for Apple chart requests
- `cached_network_image` for artwork
- `shared_preferences` for settings, favorites, and the chart cache
- `url_launcher` for store links

## Requirements

- Flutter stable with Dart 3.4 or newer
- Java 17
- Android SDK
- Android Gradle Plugin 8.11.1 and Gradle 8.14.3

Only Android is configured. The Android namespace and application ID are
`com.jonas.ermert.top_downloads`, and the host code uses Java.

## Run

```shell
flutter pub get
flutter emulators --launch Pixel9
flutter run -d emulator-5554
```

The emulator ID shown by `flutter emulators` and the device ID shown by
`flutter devices` are different identifiers. Launch the emulator first, then
pass its device ID to `flutter run -d`.

## Quality checks

```shell
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --debug
```

## Architecture

The project uses a practical feature-oriented structure:

```text
lib/
├── main.dart
└── src/
    ├── core/theme/
    └── features/
        ├── charts/
        │   ├── application/
        │   ├── data/
        │   ├── domain/
        │   └── presentation/
        └── settings/application/
```

## Data source

Chart data and artwork are supplied by Apple. Availability and content can vary
by country and over time. The app defaults to the United States charts; the
selected country is saved locally.

Successful chart responses are stored locally per country, category, and list
length. If a later request fails, the matching saved chart is shown as stale
with its last fetch time. Without a usable cached chart, the normal error is
shown. Artwork may be unavailable offline if it was not cached separately.

Rank changes compare the two latest successful fetches separately for each
country, category, and limit using Apple IDs. The first fetch has no comparison;
later fetches show positions gained or lost, unchanged ranks, and entries new to
that Top N. Entries without an unambiguous ID are not compared. If the previous
list contains missing or duplicate IDs, new entries cannot be identified safely.
Offline fallback preserves the last comparison and its two local fetch times;
it does not create or replace a snapshot. A chart entry leaving the displayed
Top N is not necessarily absent from other charts.

The detail screen plots up to 30 successful local fetches for the same country,
category, and list length. Fetches are equally spaced, not a continuous time
scale; the endpoints show local fetch times. Only unique non-empty Apple IDs are
matched. Missing, duplicate, or absent IDs produce gaps rather than inferred
ranks outside the known Top N. Offline fallback never adds a history point.
History starts with locally available fetches and is not a historical Apple feed.

From a chart entry's details, select countries to compare the same Apple ID in
the same category and Top 10 or Top 25. Each country loads independently; a
failure uses only its matching cached chart, with its local fetch time, or shows
an error if no cache exists. “Not in loaded Top N” does not imply absence from
the complete chart. Missing or duplicate IDs can make a comparison unknown.
The original detail rank and history remain unchanged.

## License

MIT — see [LICENSE](LICENSE).
