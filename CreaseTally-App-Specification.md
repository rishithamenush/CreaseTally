# CreaseTally
## Flutter app specification, version 1.1

**Product goal.** A teammate can record a delivery with one tap, hand the phone to another scorer between overs, and tell the team who scored the most across all games that day. A player can also look back at their highest innings and career totals.

**First release.** Android, built in Flutter. The team's requirements are ball-by-ball batting scores, automatic strike changes, short matches, multiple matches per day, and individual records over time. Proposed defaults are seven overs per innings, six legal balls per over, two innings per match (one per side), and one scoring device. The captain can change the overs and playing sides before starting each match. “Matchday” means a named session that groups games together, even if play continues past midnight.

## 1. From team setup to the end of the day

1. **Create the club roster.** Add players once. Give each player a permanent ID and editable display name. When two players share a name, add a nickname so the scorer can tell them apart.
2. **Start a matchday.** Select the local date and give the session a name, such as “Sunday at the oval.” Open **Today’s squad**, tick the players who are present from the saved club roster and confirm the selection. Offer “Select last squad” with checkboxes for changes. Type a name only when adding a new player; a late arrival can join the day without changing earlier match lineups.
3. **Set up match 1.** Select the two sides and tap the playing players from today’s squad (opposition names can come from a separate roster), overs per innings, and which side bats first. Allow smaller sides with at least two players each. Prevent one player from appearing on both sides of the same game. Save the lineups with the match.
4. **Start the innings.** Choose the striker, non-striker and opening bowler. The scorer can see who will receive the next ball before entering any runs.
5. **Score both innings.** Save each ball immediately. At the innings break, show the total and the chase target. After the chase, review the scorecard and confirm the result.
6. **Start the next game.** “New match this day” copies the previous format and offers the last lineups for editing. Give the new game fresh scores. Players can switch sides between games and keep their own records.
7. **Finish the day.** Open the day report with every match result and the full squad’s batting and bowling tables. Keep a separate scorecard for each game. Closing the matchday preserves its history.

## 2. The score marker

The top of the scoring screen reads, for example, **Side A 13/0 — 0.5 of 7 overs**. Beneath it, show **Facing: Fury 0 (0)**, **Other end: Alex 13 (5)**, the bowler, and the current over's delivery chips. During a chase, also show runs needed and legal balls remaining.

| Control | What the scorer does | What the app records |
|---|---|---|
| 0, 1, 2, 3, 4, 6 | Tap once for an ordinary delivery. | Runs for the facing batter, one ball faced, one legal ball and the resulting ends. The 4 and 6 buttons mean boundaries. |
| Extras | Pick wide, no-ball, bye or leg-bye. Enter additional runs and how they were made. | Separate the automatic extra, runs off the bat, other extras and actual changes of end. Show the proposed outcome before saving. |
| Wicket | Select the dismissal, dismissed batter and, where applicable, fielder, completed runs and end of dismissal. | Show the resulting score and who faces next. Ask for an incoming batter if another is available and play continues. |
| More | Enter uncommon completed-run totals, including an all-run four. | Credit the runs while preserving whether a boundary was hit. |
| Undo | Tap to review the last event, then confirm. | Restore the score, both ends, bowler, wickets and counters to the previous state. |
| End over | Review the completed over and choose the next bowler. | Show the next striker automatically. Keep run buttons disabled until the next bowler is selected. |

Each saved ball gets a visible chip and updates the facing label immediately. Disable repeat input while saving. Use text alongside colour for the striker, dot balls, extras and wickets. If a save fails, keep the prior score visible and offer a retry for the same delivery.

### When our team bowls

Choose the bowler by tapping a player in our playing lineup. Keep the bowler’s name and current overs, runs conceded and wickets beside the opposition score. Show **Wide (Wd)** and **No-ball (Nb)** beside the run buttons. For either extra, default to one penalty run and let the scorer add bat runs, further extras or a permitted dismissal in the same delivery before saving. A simple wide or no-ball leaves the legal-ball counter unchanged.

Each delivery in history shows bowler, striker, outcome, opposition total, runs charged to the bowler and any wicket credit. At the over break, choose the next bowler from the lineup. A returning bowler resumes their existing figures for this innings.

**Worked bowling over.** Alex bowls against the opposition. The following entries form one over.

| Entry | Outcome | Opposition total | Legal balls so far | Alex’s cumulative runs conceded / wickets |
|---|---|---:|---:|---:|
| 1 | Wide | 1/0 | 0 | 1/0 |
| 2 | Dot | 1/0 | 1 | 1/0 |
| 3 | Two off the bat | 3/0 | 2 | 3/0 |
| 4 | No-ball hit for four | 8/0 | 2 | 8/0 |
| 5 | One bye | 9/0 | 3 | 8/0 |
| 6 | Bowled | 9/1 | 4 | 8/1 |
| 7 | Dot | 9/1 | 5 | 8/1 |
| 8 | Single | 10/1 | 6 | 9/1 |

The opposition scored 10. Alex conceded 9 runs and took 1 wicket in 1.0 over. The bye accounts for the remaining run. Eight delivery entries remain visible in the over history.

### Worked first over

Alex opens on strike. Fury is at the other end. There are no extras or wickets.

| Ball | Facing | Tap | Team | Alex, runs (balls) | Fury, runs (balls) | Faces next |
|---|---|---:|---:|---:|---:|---|
| 0.1 | Alex | 2 | 2/0 | 2 (1) | 0 (0) | Alex |
| 0.2 | Alex | 4 | 6/0 | 6 (2) | 0 (0) | Alex |
| 0.3 | Alex | 6 | 12/0 | 12 (3) | 0 (0) | Alex |
| 0.4 | Alex | 0 | 12/0 | 12 (4) | 0 (0) | Alex |
| 0.5 | Alex | 1 | 13/0 | 13 (5) | 0 (0) | Fury |
| 0.6 | Fury | 6 | 19/0 | 13 (5) | 6 (1) | Alex starts over 2 |

The fourth delivery is a dot and still counts as a ball faced. Alex's single changes ends. Fury's six leaves the batters at those ends. Bowling switches ends for the next over, so Alex faces. The sixth delivery appears as 0.6 in history and the scoreboard reads **1.0 overs** after it is saved.

## 3. Scoring rules and innings transitions

Use the [MCC Laws of Cricket, 2026 edition](https://www.lords.org/getmedia/a4ef9f77-2a25-4f5b-a286-4601f08e6334/Laws-of-Cricket-2017-Code-4th-Edition-%282026%29_5.pdf) as the reference for ends, overs, runs, extras and dismissals (Laws 17–23 and 32–40). The app's initial scope is ordinary local limited-overs play. Capture any team-specific variations as explicit match settings before supporting them.

| Delivery | Team runs | Batter runs | Legal ball | Balls faced and ends |
|---|---|---|---|---|
| Dot or runs off the bat | Runs scored | Runs scored | Yes | Add one ball faced. Odd completed runs swap ends. Ordinary boundaries leave ends unchanged. |
| Wide | One plus additional wides | Zero | No | No ball faced. A plain wide leaves ends unchanged. A wide plus one completed run adds two wides and swaps ends. |
| No-ball | One plus any bat runs, byes or leg-byes | Only runs off the bat | No | Proposed scorebook convention: count one ball faced when the striker hits it, zero otherwise. The penalty alone never swaps ends. |
| Byes or leg-byes on a legal delivery | Extras awarded | Zero | Yes | Add one ball faced. Use completed runs to determine ends. |
| Wicket | Valid runs and extras on that event | Only valid bat runs | Depends on delivery | Record pre-ball batter IDs and resolve the dismissal and ends before applying an over change. |

**Rules for the scorer.** No-ball overrides wide. Restrict the ordinary wicket menu to bowled, caught, LBW, stumped, hit wicket and run out. On a no-ball, offer run out from this set. On a wide, offer stumped, hit wicket and run out. For a catch on an ordinary ball, the incoming batter takes the dismissed striker's end even if the batters crossed. For a run out, allow either batter to be dismissed and record the surviving batter's end explicitly. Rare umpire rulings outside the supported set require a visible manual ruling with a reason and explicit score, counter and end adjustments before play resumes.

**Overs.** Store an integer count of legal balls. Display quotient and remainder on division by six. For instance, 17 legal balls displays as 2.5 overs. Process any change of ends during the ball first, then change bowling ends at the over boundary. A single on the sixth legal ball normally leaves the same batter facing the next over.

**Ending an innings.** Check the target after every scoring event, including extras. End on reaching the target, exhausting the over limit, or losing all available wickets (playing side size minus one under the default format). Finish the event before displaying the result. An innings-ending event takes priority over prompts for a new bowler or batter.

**Results.** The second side chases first-innings runs plus one. A successful chase wins by wickets remaining. A failed chase loses by the difference in runs. Equal completed scores produce a tie by default. Retain an abandoned match’s partial card and include recorded play in matchday figures. Career aggregates use confirmed matches.

## 4. Scorecards, player records and leaderboards

| View | Fields and calculation |
|---|---|
| Batting card | For every selected player show runs, balls, boundary fours, sixes, strike rate and status (batting, out, not out or did not bat). Show extras separately. Team runs must equal all batter runs plus extras. |
| Bowling card | Legal balls shown as overs, runs conceded, wickets and economy. Charge bat runs, wides and no-ball penalties to the bowler. Exclude byes and leg-byes. Run outs count as team wickets only. |
| Matchday leaderboard | Rank players by combined batting runs in all games with recorded play linked to the day. Show matches played, innings batted, total balls, best innings and total runs. Equal totals share rank. |
| Player profile | Show match history, best innings, career runs, matches, innings, dismissals, not-outs, average and strike rate. Filter by matchday or date range. A name change preserves all earlier records. |
| Match result | Show both innings totals, overs, result margin, batting and bowling cards, extras breakdown and chronological delivery history. |

**Definitions.** Count a match played once for each selected participant. Count a batting innings when a player comes in, including a non-striker run out before facing a ball. A player who did not bat gets a match appearance and no batting innings. Best innings is the maximum individual innings score. Mark an unbeaten score with an asterisk. If the highest score occurs several times, retain all matching innings and their statuses. Best matchday is the maximum of a player's daily totals.

**Rates.** Batting strike rate = 100 × runs / balls faced. Batting average = runs / dismissals. Economy = 6 × bowler runs conceded / legal balls. Use a dash for a zero denominator. Compute aggregate rates from summed counts before rounding to two decimals.

**Five-match example.** Alex scores 12, 28, 7, 19 and 34. His day shows **100 runs in five innings**, with **34** as his highest innings. Fury scores 41, 0, 8, 13 and 9 for **71 runs**, with a best of **41**. Alex leads these two on total runs. Fury has the day's highest individual innings. Label each award so the team can distinguish them.

**Live and confirmed totals.** The live match card updates after every delivery. The day tables update with every saved delivery, including in games that later end with no result. Career tables update on match confirmation. Show “1 match in progress” beside the day table if relevant. After a correction, replace the affected contribution exactly once.

### End-of-day report

Open the report from the matchday. Select a game to inspect its scorecard or a player to see how each game contributed to their day.

| Report section | What the team sees |
|---|---|
| All matches | One row per game in playing order, with opponent, both innings scores and overs, result and margin, or current status. Show abandoned and unfinished games with their status. Indicate which games contribute to the totals. |
| Everyone who attended | One row per selected squad member, including players who sat out. Count appearances from lineups of games with at least one recorded delivery. Label unused players “Did not play”, “Did not bat” or “Did not bowl” as appropriate. |
| Batting | Matches, batting innings, runs, balls faced, fours, sixes, dismissals, not-outs, highest innings, batting average and strike rate. |
| Bowling | Matches bowled, legal balls shown as overs, maidens, runs conceded, credited wickets, wide deliveries, wide runs, no-ball deliveries, no-ball penalty runs, economy and best innings figures. |
| Day leaders | Most runs, highest individual innings, most wickets and best bowling in one innings. Rank best bowling by wickets taken, then fewest runs conceded. Show joint leaders on an exact tie. |

For maidens, count a complete over bowled by one player with zero runs charged to that bowler. Derive each bowler’s totals from deliveries assigned to their ID. Add legal balls before formatting overs. For example, if Alex bowls 1.0 over for 9 runs and 1 wicket in game one and 1.2 overs for 6 runs and 2 wickets in game two, his day reads **2.2 overs, 15 runs conceded, 3 wickets, economy 6.43, best 2/6**. In best-figures notation, wickets come first.

## 5. Flutter implementation

**Proposed architecture.** Use Flutter screens for entry and review, a pure Dart scoring engine for cricket rules, and SQLite for local persistence. Start with one scorer writing to one device. Scoring and reopening a match must work offline without an account. The database is the source for rebuilding views after the app restarts.

| Stored record | Essential fields and relationships |
|---|---|
| Club and player | Stable IDs, club name, player display name, optional nickname, archived flag. Archived players remain in historical cards. |
| Matchday | ID, club, local date, timezone, name and open/closed state. |
| Matchday squad | Unique matchday and player ID pairs. Store attendance separately from match appearances. |
| Match and lineup | Matchday ID, match sequence, frozen rule settings, sides, player IDs by side, batting order of sides, state and result. |
| Innings | Match ID, batting and bowling sides, innings number, starting ends, target and end reason. |
| Scoring event | Stable event ID, innings ID, sequence, kind, pre-ball batter and bowler IDs, bat runs, extras by type, completed runs, boundary, dismissal and end details, legal-ball and ball-faced flags. Store bowler and batter selections as ordered events too. |
| Revision and projections | Original event reference, replacement or reversal, reason and timestamp. Rebuild innings state from effective events in order. Index matchday, match and player IDs for summaries. |

**Write path.** A tap submits an event with a unique ID and expected innings revision. In one transaction validate the revision and current players, append the event and update the current score. A retry with the same ID returns the existing result. Reload state on revision conflict. Render the new score only after commit.

**Corrections.** Support one-tap access to last-ball undo and a review flow for earlier deliveries. Replay later events after an edit. If a changed single alters the next striker, show the affected deliveries and require the scorer to resolve player assignments before saving. Apply revisions and rebuild dependent match, day and player totals atomically. Reopening a completed match or changing a first innings that alters a chase requires a result review.

**Navigation.** Home opens the active matchday or saved history. A matchday opens its matches, leaderboard and new-match action. Each match opens its live scorer or confirmed scorecard. A player name on a card opens their profile. System back exits the screen safely. Resume returns to the last committed delivery.

**Device recovery.** Provide a versioned backup export and validated restore through the device file picker. Preview the club, match count and backup date before restore. Preserve the existing database until the replacement has passed validation. Explicit sharing exports the selected scorecard or leaderboard without exposing the whole roster database.

## 6. Acceptance tests

| Scenario | Expected result |
|---|---|
| Enter 2, 4, 6, 0, 1, 6 with Alex opening | 19/0 after 1.0 overs. Alex 13 (5), Fury 6 (1). Alex faces next. Undo the six and Fury faces at 13/0 after 0.5. |
| Sixth legal ball is a single | Apply both end changes. The same batter faces the first ball of the new over. |
| Enter a wide at 0.5, then a dot | Team gains one. Wide leaves 0.5 and the striker unchanged. Dot completes the over. |
| Enter a no-ball hit for four | Add five to the team, four to the batter and one no-ball extra. Legal-ball count stays unchanged. |
| Record one legal leg-bye | Batter gains a ball faced and zero runs. Team gains one, ends swap and bowler concedes zero. |
| Non-striker run out with no completed run | Remove the selected non-striker, retain the striker, add one team wicket and zero bowler wickets. |
| Target 20, batting side 19/0, next ball wide | Finish immediately at 20/0, with legal balls unchanged. Display the result without another ball prompt. |
| Seven overs expire or a five-player side loses its fourth wicket | End the innings at 42 legal balls or at the fourth wicket, whichever comes first. |
| Record Alex's five sample scores and confirm all games | Day total 100, best innings 34, five appearances. Reopening the app preserves these values. |
| A confirmed 34 is corrected to 30 | Once reconfirmed, Alex's day total is 96 and best innings is 30. Old totals disappear. |
| Lose connectivity, close app after saving a single, reopen | Correct striker and score return. Replaying the same save request creates no duplicate. |
| Two players share a name, or one switches sides in match 2 | Each player's profile aggregates only events tied to their permanent ID. |
| Select Alex and Fury for the day and start a second game | Both names are selectable without typing. Sitting out game two leaves that player with one appearance. |
| Score Alex’s eight-entry example above | Opposition 10/1, Alex 1.0 overs, 9 conceded, 1 wicket, 1 wide delivery and 1 no-ball delivery. |
| Confirm both games in the bowling example | Alex totals 14 legal balls, 15 conceded, 3 wickets, economy 6.43 and best 2/6. Each game still opens its own card. |
| Change a bowled wicket to a run out with zero completed runs | Team wicket count stays unchanged. Alex loses one bowling wicket. After confirmation, rebuild day leaders and best figures. |

## 7. Delivery and commercial plan

1. **Scoring prototype.** Implement the pure Dart rules, the marker screen and the Alex–Fury test. Ask a teammate to score one over and undo a mistake without coaching.
2. **Team pilot.** Add both innings, result confirmation, roster reuse, matchdays, player history, correction and backup. Score a full multi-match day alongside the existing scorebook. Reconcile every batter's runs, balls faced, team total and day ranking.
3. **Google Play release.** Prepare a signed Android App Bundle, listing, real screenshots, support contact, privacy information and data disclosures matching the build. Test install, update, restore and offline scoring on a teammate's phone. Verify current Play Console requirements before submission.
4. **Revenue experiment.** Keep ball entry, undo, scorecards and matchday rankings free. Test demand for a paid club tier offering multi-device backup, longer-term comparisons and branded exports. Avoid ads during live scoring. Judge demand by repeat matchdays and requests from captains before setting a price.

**Decisions for the team pilot.** Confirm the no-ball balls-faced convention, whether bowlers may bowl consecutive overs under local rules, whether a last batter may continue alone, and whether abandoned matches count toward personal records. Proposed defaults are standard alternating bowlers, two batters required, and confirmed completed matches only. Record the settings used for each game so future rule changes preserve past scorecards.
