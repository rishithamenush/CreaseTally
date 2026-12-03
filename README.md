# CreaseTally

CreaseTally is an offline Flutter scorebook for local cricket. Its first platform is Android. Matchdays group games, reusable squads and confirmed player records on one scoring device.

## Run on Android

Use Flutter 3.44.8 with Dart 3.12.2, an Android SDK and a connected Android device or emulator.

```sh
flutter pub get
flutter run
```

To create an installable development APK, run `flutter build apk --debug`. Flutter writes it to `build/app/outputs/flutter-apk/app-debug.apk`.

## Score a matchday

1. Choose **Create matchday**. Name the day and select attending players. **Add player** saves a name for future days.
2. Choose **New match this day**, select your playing team, set the overs and choose who bats first. With **Opposition names unknown** enabled, enter their player count if it differs from yours. The scorer numbers their batters and shows their bowling figures separately for each over. Switch this option off to select a named opposition lineup.
3. Choose the opening players for each named side. On the matchday, choose **Start scoring** for a new game or **Add score** for a live game. Inside the match, the scoring keypad is pinned to the bottom of the screen, under the live scoreboard, batters, bowler and this over. Tap a run value for each ordinary delivery. Use **Wide**, **No-ball**, **Extras**, **Wicket** or **More** for other outcomes, and **Undo** to take back the last ball. **Umpire ruling** is in **Match options (⋮)**.
4. Select your next bowler after six legal balls. Unnamed opposition bowling continues automatically. At the innings break, start the chase. **Confirm result** includes the match in player and day totals. Choose **View result** on the matchday to reopen both teams’ final scores, overs and winning margin.
5. Open **Day totals & leaders** or start another game using the previous lineups. Closing the matchday keeps its results in **History**.

For rain or another stoppage, open **Match options (⋮)** and choose **Pause play**. **Resume scoring** returns to the same delivery. Choose **Cancel match** to end with no result and record the reason. The partial card and player figures remain in history. Matchday leaderboards include every game with recorded play, including no results. Career totals use confirmed matches.

**Undo last delivery** restores the previous ends and counters. Use the edit button in delivery history for earlier corrections. The scorer previews reassigned deliveries and prompts for re-entry if later events cannot be replayed. Confirm the revised result to update official totals.

Use the match centre menu to save or restore a versioned backup. Matches and reports also have separate share actions.

## Verification

```sh
flutter analyze
flutter test
```

The tests cover batting and bowling examples, over boundaries, legal and illegal deliveries, wickets, corrections, aggregate records, SQLite reopening and the two-innings scorer on a phone-sized layout.

## Screen previews

`flutter test tool/screens/screens_test.dart --update-goldens` renders the main screens with real fonts and a sample scorebook into `tool/screens/out/` for visual review.

## Project structure

The domain layer owns cricket rules, scorebook validation and match summaries. The application layer coordinates scorebook revisions and scoring commands through a repository interface. The data layer implements that interface using SQLite transactions. Flutter screens, delivery forms and the two-team scoreboard live in the presentation layer.

Delete a game from its matchday, a whole matchday from History, or a player from Roster using the bin icon. Removing a roster player preserves their existing match figures.

Open **Match centre → ⋮ → Recently deleted** to restore a match, matchday or roster player within 30 days, or choose **Delete permanently**. A deleted matchday includes its remaining matches. Restore the day first to recover a game deleted separately. Expiry uses the original deletion time, including after restoring a backup. Expired items are cleaned while the app runs or when it next opens.
