# Clumsy Hen Race

An arcade obstacle runner about a hen with more enthusiasm than balance. Guide
her across farm tracks packed with fences, puddles and rolling barrels, deliver
her eggs in one piece, and collect the stars for a clean run.

## Features

- **Campaign** — hand-built levels that unlock as you clear them, each scored
  from one to three stars.
- **Chaos Run** — an endless mode on Easy and Hard, with a saved personal best
  for each.
- **Statistics** — levels cleared, stars earned, perfect runs, lifetime games
  and deliveries, plus a player card you can put your own photo on.
- **How to Play** — a short tutorial that opens on the first launch and stays
  available from the tab bar.

## Running the project

```bash
flutter pub get
cd ios && pod install && cd ..
flutter run
```

The project targets iOS. Notifications, attribution and the tracking prompt
only work on a real device — the simulator cannot deliver any of them.

## Layout

- `lib/game/` — the simulation: hen physics, level definitions, particles and
  the painter that draws a run.
- `lib/screens/` — splash, tab shell, level select, gameplay and the in-app
  browser used for the privacy and support pages.
- `lib/widgets/` — shared presentation pieces (backgrounds, buttons, the player
  card).
- `lib/core/` — persistence, theming, haptics and asset paths.
- `lib/coop/` — launch routing, campaign attribution and notifications.
- `tool/build_coop_bundle.dart` — rebuilds the settings bundle read by
  `lib/coop/coop_settings.dart`.
