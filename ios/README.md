# BridgeFluent for iPhone and iPad

The app appears as **BridgeFluent** on the device. The project, scheme and build product retain the internal name `BridgeCoach`. Keep the existing bundle ID to install over earlier test builds and preserve on-device progress. The original [icon artwork](Design/BridgeFluent.svg) is exported to an opaque 1024 × 1024 PNG in the asset catalogue.

The SwiftUI app uses the local BridgeCore package for an offline Acol course, three starter questions, random bidding practice and full auctions. Appearance and learning progress survive relaunch. There is no network service, sign-in, analytics, payment or API key. The web prototype in the repository root remains separate.

## Our Acol System

Open **Our Acol System** below the course on Home, or expand **Our Acol agreements** in bidding practice or **Our lead agreements** during lead card selection. The offline reference uses the same guides as the course, with extra examples. It has no access to progress or the current deal.

At the next simulator milestone, search for **2NT** and compare the two response levels in lesson 6. Search for **take-out doubles** and check lessons 8 and 9, then **RKCB** for lesson 16. Try an unknown term and clear it. During a practice hand, open a topic, go back and tap Done. Check that the hand, feedback and totals are unchanged. Check larger text, VoiceOver and both appearances on iPhone and iPad.

## Advanced bidding

Open **Advanced bidding** for fresh South hands with specified auction situations. The trainer evaluates the visible holding under the stated agreements. The other three hands are not simulated. The separate **Full auctions and play** trainer lets you play out the resulting contract. See [PR24–26 simulator checks](PROGRESS-MILESTONE.md).

The [EBU Standard English Modern Acol notes](https://www.ebu.co.uk/documents/laws-and-ethics/convention-cards/Modern%20Acolv2.pdf) inform the negative double and fourth-suit examples. These lessons use our partnership choices, including no transfers and a natural 10-point minimum for a two-level new suit. They cover selected auctions, not every possible application of a convention.

- After Stayman, match a four-card major where possible. A heart reply may still conceal spades, so the trainer skips unresolved spade enquiries.
- After a one-level major overcall of partner’s minor, distinguish four cards in the other major from a natural five-card response.
- With game values and three suits bid naturally, ask for help via the fourth suit or show a clear no-trump stop with no major fit. The three-level enquiry forces game.
- With spades agreed we use [Roman Key Card Blackwood (1430)](https://unit165.org/wp-content/uploads/2025/05/rkc_blackwood_1430.pdf). Count the four aces and ♠K. Respond 5♣ with 1 or 4, 5♦ with 3 or 0, and 5♥ or 5♠ with 2 or 5 depending on whether the ♠Q is absent or present. We exclude voids and use the actual queen.
- After all five key cards and the ♠Q are accounted for, 5NT asks for the cheapest side king. Bid 6♠ with none.
- A direct 4NT raise of the 12–14 opening is quantitative. The trainer skips borderline 13-point replies.

Advanced bidding has its own first-choice totals. It enters the personalised mix after an advanced practice result or a matching missed lesson when there is no accuracy comparison. No new storage format is required. Existing identifiers and saved results are preserved.

## Personalised practice

Open **Personalised practice** on Home or under **My Progress → Where to focus**. Preview six hands, start the session, answer each hand and select **See results** after the last one. **Plan another session** recalculates the mix.

- Use the same comparison as My Progress. The lowest first-choice accuracy among eligible trainers determines the focus. Whole auctions, declarer contracts and defended contracts are separate measures.
- Before a comparison is available, use missed course questions from lessons 3–9, 11 and 13–16. Multiple misses in the same topic do not multiply its weight. If there is no matching miss, play one hand from each of the six least practised eligible topics.
- Normally four hands go to the focus topics in rotation and two go to other, less practised topics. If five or six topics tie for priority, each gets a turn.
- The plan stays fixed during play. The first answer per hand updates the existing on-device totals immediately. Retry keeps the same cards and score. Leaving early keeps submitted results and discards the unfinished plan. The course review list changes only when you answer the actual course questions.

## Personalised practice milestone checks

1. On a fresh simulator verify that all six trainers appear once. Leave before answering and check that totals stay at zero.
2. Miss lesson 9 question 4 with 1♠. Expect four takeout hands. Correct it with 1NT and check that the next preview returns to mixed practice.
3. With five or more hands in two trainers with differing accuracy, compare the focus with My Progress. Check that consecutive hands in the same trainer reset the cards and feedback.
4. Retry a wrong answer, then finish. Check the first-answer summary by topic and verify that exactly six results were added. Start a fresh session, answer once and leave. Confirm that one extra result survives relaunch.

## My Progress

Open **My Progress** from Home to review course completion by lesson, correct missed questions and see practice results. The app uses the existing app-only UserDefaults store. The versioned key `bridgeCoach.learning.v1` contains starter topics, latest course choices, aggregate counts and up to 20 dated practice outcomes (including the contract for declarer play and defence). Full deals, individual bids in random practice and trick histories are not persisted. There is no account or cross-device sync.

- Course scores use the latest answer. Fixed exercises and starters are separate from the total practice hands.
- Bidding and lead trainers count the first choice per hand. Guided auctions count once on completion, requiring every first South decision to be accepted. Recommended calls and accepted alternatives both count. Free auctions, skipped questions and unscored deal exploration add nothing.
- Declarer results count the first completion per deal. Replaying a board does not change the result.
- Strongest and suggested topics compare single-decision bidding and lead drills after at least five hands per topic. Ties are shown together and identical rates give no ranking.
- Resetting the course affects only its answers. **Reset all learning progress** requires confirmation, removes the learning key and leaves appearance unchanged.

### Progress milestone checks

1. On a clean simulator answer 9.4 with 1♠ and finish a starter question. Relaunch. Review the missed question from My Progress and choose 1NT. Confirm the miss clears and one course question is recorded.
2. Answer a lead incorrectly, retry correctly and skip the next hand. Expect one hand and zero correct. Check a first-choice accepted bidding alternative earns full credit.
3. Complete a guided auction with a wrong first call, then retry and restart. Expect one unsuccessful auction. Complete and replay a declarer board. Expect one contract result.
4. Check comparison thresholds, history order, light and dark mode, large text and iPad windows. Relaunch offline and compare the totals. Cancel reset, then test course-only and full reset on disposable simulator data.

## Acol course

Open **Acol course** on the home screen. The 16 lessons each contain ten original exercises with three choices and an explanation. There are 150 distinct starting hands and ten questions about reading auctions. These are separate from the three starter questions and the random trainers.

| Lessons | Focus |
| --- | --- |
| 1–2 | Count high card points, recognise shape and use the Rule of 20 |
| 3–6 | Open, respond to a weak no trump or a suit, and choose a rebid |
| 7–9 | Weigh vulnerability, decide when to double and respond to a takeout double |
| 10 | Identify declarer, leader, legal calls and trick targets |
| 11–12 | Choose an opening lead and plan individual declarer decisions |
| 13 | Continue after Stayman |
| 14 | Use a negative double |
| 15 | Ask with the fourth suit |
| 16 | Roman Key Card Blackwood and slam invitations |

The course uses our stated Acol agreements. These are practice choices that can vary between partnerships. All examples and explanations were created for this app. No external lesson bank, images, recordings or player data are included. The written answer key for lessons 1–9 and 13–16 is checked against the same BridgeCore rules used in random practice.

Use the question menu to revisit any exercise. Reopening a lesson starts at its first unanswered question, or question one if complete. Review uses a snapshot of missed questions so correcting an answer cannot move the next question out of reach. The latest answer determines review status. Progress is shared across app windows on the device and is independent of the starter questions.

See [Bidding milestone testing](BIDDING-MILESTONE.md) for the combined review of the course and trainers.

## Run in Xcode

1. On your Mac, use Xcode 16 or later with an iOS simulator runtime installed. Check out the branch containing this folder.
2. Open `ios/BridgeCoach.xcodeproj` in Finder. Select the **BridgeCoach** scheme in Xcode.
3. Pick an iPhone simulator running iOS 17 or later, then press **⌘R**. No signing team is needed for a simulator.
4. Select a topic, choose an answer and tap **Try again**. Use Back to change topics.
5. Repeat with an iPad simulator. In landscape, change topics in the sidebar. If the sidebar is hidden, use the sidebar button.
6. For a physical device, select the BridgeCoach target in Signing & Capabilities and choose your development team. The bundle ID is provisional. Confirm it is available before distribution.

## Verify

Run these commands from the repository root on a Mac with Xcode selected.

```sh
swift test --package-path ios/BridgeCore
xcodebuild -project ios/BridgeCoach.xcodeproj -scheme BridgeCoach \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

The package tests run separately from the app scheme. They check topic coverage, the answer key, holdings, explanations and retry behaviour. CI runs both commands. It does not boot a simulator.

For manual checks, use Airplane Mode on a device, retry each question, switch topics and check that feedback resets. In Settings try System, Light and Dark. Check large text, VoiceOver suit and rank announcements, rotation and compact iPad windows. The starter answer key is 1NT, king of spades and queen of hearts.

## Roadmap

BridgeCore supports duplicate scoring. StoreKit, artwork and distribution setup are later work.

Later enhancement — let the learner select a photo of a hand, recognise cards on device, correct the detected cards, confirm seat and auction, then request advice from the same offline rules. This build requests no camera or photo permissions.

## Deal a hand

From Home, open **Deal a hand**. The first board starts with North dealing and South selected. Switch through all four seats, then return to South to confirm the same cards remain. Each hand has 13 cards, sorted high to low within each suit. A dash means a void. Tap **New deal** to shuffle all 52 cards, rotate the dealer clockwise and keep the selected seat. Closing this screen discards the board.

The explorer is separate from the three fixed questions. It does not yet grade random hands. The package tests cover deck completeness, invalid hands, clockwise distribution, repeatable shuffle inputs and 1,000 shuffled boards.

## Check your count

Open **Deal a hand** and count the honours before tapping **Check my count**. Compare each suit with the breakdown. Switch seats or tap **New deal** to hide the answer. Check all four seats of one board to verify the total is 40 HCP. Repeat with large accessibility text and VoiceOver.

BridgeCore keeps suit lengths in spade, heart, diamond, club order and reports shape longest first. The Rule of 20 is a guideline for borderline hands. A balanced shape alone does not determine a bid. Basic Losing Trick Count assumes a trump fit and gives no extra credit for a singleton king or doubleton queen. No adjusted half-losers or distribution points are added to HCP.

The tests cover the three balanced shapes, unbalanced examples, 19/20/21 totals, short suits, extreme hands and 100 random boards.

## Play a board in BridgeCore

Create a `BoardPlay` with a deal, declarer and optional trump suit (nil for no trumps). The player to declarer's left leads. Use `turn` and `legalCards` to show the next choices and call `play(_:from:)` with the seat holding the card, including dummy. A rejected play leaves the board unchanged. Each completed trick records four plays and its winner. After 13 tricks the turn is nil. The play history lives only in the board value. The deal explorer does not yet expose a playing table.

The package tests cover opening leads, following suit, discards, ruffs, overruffs, dummy, invalid attempts and complete boards in all five strains. They use generated deals and an ordered deck.

## Native release checklist

- Open Settings in Airplane Mode and check the privacy text against actual behaviour. Check the appearance preference survives relaunch. Verify that the archived app contains PrivacyInfo.xcprivacy and inspect Xcode’s privacy report. The manifest declares app-only UserDefaults access for appearance and local learning progress (CA92.1).
- Before submission, publish a privacy policy with operator and contact details, make it accessible in the app and App Store Connect, and verify the App Privacy answers against the distribution build. Review support correspondence and any diagnostics separately. This checklist covers only the native app.
- Use original explanations and deals. Keep evidence of authorship or commercial redistribution rights for every lesson, image, font and dependency. Avoid copying published problems, rulebook wording, logos or club materials. Clear the app name and branding in intended markets and avoid implying endorsement.
- Reassess rights, data flows, retention, UK data protection and storage rules before adding a solver, purchases, photo recognition or third-party SDKs. Review any new licence obligations before linking or distributing code.

Reference links for review include [Apple privacy requirements](https://developer.apple.com/app-store/review/guidelines/#privacy), [required reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api), [UK copyright](https://www.gov.uk/copyright) and [UK trade marks](https://www.gov.uk/search-for-trademark).

## Score a duplicate board

Call `board.score(level:vulnerability:doubling:)` after the final trick. The board supplies the declarer, trump suit and tricks won. For standalone exercises use `DuplicateScore.calculate` with the total number of tricks won (0–13). Use `DuplicateScore.passedOut` for an auction with four initial passes.

The result exposes signed raw scores for declarer, North–South and East–West. The penalty is a positive amount deducted from declarer’s score. Matchpoints and IMPs require comparisons and are outside this calculation. The scoring API has no storage, network calls or changes to the app screens.

For example, with neither side vulnerable, South taking nine tricks in 2NT earns 70 contract points, 30 for the overtrick and 50 for a part-score. In 3NT the same nine tricks earn 100 contract points and a 300 game bonus. The additional trick only counts towards game when bid.

The calculations follow [WBF Law 77](https://www.worldbridge.org/wp-content/uploads/2016/12/2017LawsofDuplicateBridge-paginated.pdf#page=58). The implementation, test scenarios and explanation are original. Run the BridgeCore tests above to check scoring and integration with completed boards.

## Offline solver research

The [double-dummy feasibility review](Research/OfflineSolver.md) records the licence, standalone test results and open iOS questions. The research files are outside the shipping app. No solver installation is needed to build or use BridgeFluent.

## Practice session checks

The home screen offers a random deal and a guided session. Each topic counts once when answered, including answers that need review. The count measures participation, not accuracy. Starter completion survives relaunch. Starting a new session clears only the starter topics.

- On a compact iPhone, open **Opening leads** first. Pick the seven, review the king and retry. Choose the king. Confirm one topic is marked answered. Continue to Opening bids, then Declarer play. Check that the last answer offers **Back to practice**. Start a new session and verify the counter returns to zero.
- On iPad, start from the detail pane. Switch topics in the sidebar, hide it, rotate and try a narrow window. Check that the next question skips answered topics. Open a random deal and dismiss it without changing the session count.
- Try Light, Dark, VoiceOver and the largest text sizes. Verify the hand reads in suit order, voids are announced, red suits remain legible and feedback is announced. Check that answer buttons stack and the seat control becomes a menu at larger sizes.
- Reveal a count and switch seats. The evaluation should disappear. Reveal it again, then choose **New deal**. Verify the seat stays selected, the dealer rotates and the view returns to the new hand.

## Opening bid practice

Choose **Opening bid practice** on Home for a fresh hand. South deals and neither side is vulnerable. Select Pass or any opening at the one or two level. Feedback explains the choice and shows points and shape. **Try again** keeps the cards. **Next hand** deals another exercise. Only the first result per hand counts towards practice statistics.

The baseline is [Standard English Modern Acol](https://www.ebu.co.uk/documents/laws-and-ethics/convention-cards/Modern%20Acolv2.pdf), sections 1.1, 1.3, 2.1 and 2.10.4. The explanations and test holdings are original. These are practice agreements and judgement calls can vary.

- Balanced 12–14 opens 1NT. With five hearts or spades, prefer the major when it has an ace, king or queen. Recognise the other choice as an alternative. Balanced 15–19 starts with a suit, 20–22 with 2NT and 23+ with artificial 2♣.
- Open the longest suit. With two equal suits prefer the higher, except with four of each major where hearts come first. For 4–4–4–1 use the singleton to choose a rebiddable sequence.
- At 9–11 points use the Rule of 20 and check whether the two longest suits contain more than half the points. Treat Pass and the suit bid as alternatives when the total reaches 20.
- Weak twos use six diamonds, hearts or spades, 5–9 points, two of the top three honours and no side suit of four or more. This is a conservative teaching filter.
- The drill samples passes less frequently to give more practice with active bids. The generator skips seven-card or longer suits, unbalanced hands with 20+ points or at most four basic losers, and weak six-card hands below the Rule of 20 outside the weak-two filter. It does not model every strong hand, pre-empt or position.

For manual review, check an incorrect bid and a retry, skip an unanswered hand and close the drill. Confirm that answers stay hidden on the next deal and guided progress is unchanged. Repeat with large text, VoiceOver and both appearance modes.

## Respond to partner

North deals and opens using the existing opening rules. East is assumed to pass. The exercise displays South’s hand and the auction. Advice uses only those two inputs. The first result is recorded without the cards. The response options depend on the auction, so they do not give away the answer. As in opening practice, the first selection locks until retry or a new deal.

These are introductory partnership agreements. [Standard English Modern Acol](https://www.ebu.co.uk/documents/laws-and-ethics/convention-cards/Modern%20Acolv2.pdf) informs the natural suit choices, including five hearts for 1♠–2♥. The drill uses simplified point ranges, natural takeouts without transfers and original explanations.

- After one of a suit, normally respond with six points. Use four-card support and 6–9, 10–12 or 13–15 points for major raises to two, three or game. Look for a new suit before raising a minor. Use ten points as a conservative threshold for changing suit at the two level. A limited 1NT response can cover hands with no suitable cheap bid.
- After 12–14 1NT, use Stayman with a four-card major and at least 11 points. Without a major, invite with 11–12 balanced and bid game with 13–15. Weak two-level takeouts are natural. Show a single five-card major with game values at the three level.
- After 20–22 2NT, use three clubs for Stayman. Skip borderline 3–4 point hands. Over strong two clubs, this partnership uses two diamonds waiting on every hand. With weak support hands opposite a weak two, practise obstructive raises based on combined trump length.
- The trainer filters out unsupported decisions such as slam exploration, invitational five-card majors over 1NT and many distributional exceptions. It does not simulate interference or partner’s rebid. Different partnerships can legitimately choose other calls.

At the bidding milestone, include both practice screens in regression testing. Check first-response legality, natural takeouts, retry and next-hand behaviour, VoiceOver auction announcements, large text, red suits, light and dark modes, and unchanged guided progress.

## Opener’s rebid

South deals and opens, West passes, North responds and East passes. The drill deals fresh boards and uses both previous trainers to construct the auction. South’s second decision depends only on South’s hand and the meaning of North’s call. Retry keeps the hand and auction together. Next hand starts a new board. The first result is recorded without the deal.

The teaching baseline draws on sections 1.2 and 2.5 of [Standard English Modern Acol](https://www.ebu.co.uk/documents/laws-and-ethics/convention-cards/Modern%20Acolv2.pdf). Hand examples and explanations are original. The following are practice agreements.

- After a natural change of suit, support a known major fit first. In particular, 1♠–2♥ promises five hearts in this partnership. Otherwise, for balanced 15–19 hands, show 15–16 with the cheapest no-trump rebid, 17–18 with a jump and 19 with 3NT.
- With distributional hands, introduce an economical second suit or repeat a long suit. A two-level reverse takes partner above two of the original suit. Use a conservative 16-point threshold. A strong six-card suit can justify a jump rebid.
- After limited raises, use points on balanced hands and basic Losing Trick Count with an unbalanced major fit. After a 1NT response, consider partner’s limited range.
- Over Stayman show hearts before spades with both majors. A diamond reply denies a major. Over a weak 1NT opening, pass natural weak takeouts and accept 2NT with 14. A middle-range 13 can reasonably accept or decline. Following a strong 2♣ and waiting 2♦, practise 23–24 and 25–27 balanced rebids.

The generator filters out passed openings, direct game conclusions and unsupported decisions including many minor-suit raises, three-level reverses, competitive auctions and slam exploration. Choices cover part-scores and games through four spades, excluding 4NT. Pass stays available so the coach can explain forcing sequences.

At the bidding milestone, review auction order and VoiceOver announcements, retry without changing the auction, next-hand reset and the shared controls in all three bidding drills.

## Competitive bidding

South acts after East opens one of a suit, after North opens and East overcalls, or after West opens, North overcalls and East passes. The latter two exercises use simple one-level suit overcalls. East’s pass in the last sequence is assumed. The generator samples those longer auctions more often and thins out passes to give a mix of practice. Advice uses only the displayed hand, auction and vulnerability. Results are recorded locally.

The natural bidding baseline draws on section C of [Standard English Modern Acol](https://www.ebu.co.uk/documents/laws-and-ethics/convention-cards/Modern%20Acolv2.pdf). The following thresholds and weak jumps are practice agreements. The explanations and example hands are original.

- For a simple overcall, look for five or more cards and suit quality. Start at eight points at the one level and ten at the two level. Add one when vulnerable. A direct 1NT shows 16–18 balanced with a guard in their suit.
- A weak jump shows 6–9 points, two of the top three honours and six cards at the two level or seven at the three level. When vulnerable require at least eight points and three honours from ace through jack.
- After interference, practise passing, showing a five-card suit at the one level, raising a major with four-card support or bidding 1NT with a guard and 8–9 balanced.
- After partner overcalls, raise with three trumps and 6–9 points. With support and 10–12, bid the opening suit to invite game. With a guard and no fit, a balanced 9–12 can bid 1NT.

The drill skips unsupported decisions and leaves doubles for a separate lesson. At the bidding milestone after PR #16, include all three competitive positions, vulnerability announcements and retry with the same auction and vulnerability.

## Takeout doubles

Choose mixed practice, the initial decision, the response, the doubler’s rebid, balancing doubles, penalty conversions or play after interference. Personalised practice uses the mix. All options record one first answer per hand in the existing takeout total. Opponents pass after their opening in the original drills. The rebid drill uses an East opening, South’s double and a reply selected from North’s actual cards. The advice sees only South’s hand, vulnerability and the calls.

The teaching baseline is sections C.3 and C.4 of [Standard English Modern Acol](https://www.ebu.co.uk/documents/laws-and-ethics/convention-cards/Modern%20Acolv2.pdf). Examples and explanations are original. The drill uses these simplified agreements.

- Start with 12 high card points, at most two cards in the opening suit and at least three in each other suit. Compare this with the natural overcalls from competitive practice. Selected strong hands double first with a plan to show a long suit or 19–21 balanced later.
- After a pass, choose an unbid suit cheaply with 0–8 or jump one level with 9–12. Prefer a major at equal length. With balanced shape, a guard and no unbid four-card major, practise 1NT with 6–9, 2NT with 10–12 and 3NT with 13–15. With 11+ and no clear choice, practise a forcing cue bid.
- Only at favourable vulnerability, accept a light double as an alternative to Pass on 11 with four cards in every other suit and a small singleton. With 13–15 opposite a double, practise game in a clear five-card major, guarded 3NT or a forcing cue bid to investigate the fit.
- For the doubler’s second turn we use teaching agreements. Pass with a normal minimum opposite a forced suit reply. With 16–18 and four-card major support invite opposite a cheap reply and bid game opposite a jump. Strong doubles can show a long suit or 19–21 balanced at the cheapest no-trump level. We also select clear replies to no-trump advances and forcing cue bids.
- In protective seat distinguish the lighter double after two passes from a direct double. Compare 11–14 protective 1NT and 15–18 double then no trumps. The 9 HCP shape threshold and vulnerability alternative are teaching choices.
- The three new modes use 29 original South hand patterns with specified auctions with random small cards and vulnerability. They do not infer hidden hands. In penalty practice compare five trumps headed by AKQJ plus an outside ace against five small and a clear escape. These are deliberately contrasting examples, not a minimum rule for converting. The ordinary response drill can also recognise these cases.
- After an opposing raise, 1NT or a one-level change of suit, practise passing and free suit bids. We agree responsive doubles after a single raise to two with 8–10 and both four-card majors over minors or both four-card minors without the other major over majors. After a redouble we practise escaping with a long suit. Other judgement calls and subsequent competitive rounds are outside these drills.
- The drill skips ambiguous continuations. Full auctions include only lines with a supported ending. Standalone rebid practice stops after the decision.

At the next milestone check each menu option and Next hand. In balancing check both passes. In penalty practice check the contrast between strong and weak trumps. After interference check the available bids against East’s call, including no further double over a redouble. Verify that East’s opening, South’s double, West’s pass, North’s reply and East’s pass appear in order. Check that retry keeps the cards, the first answer alone scores, and Our Acol System finds “doubler’s rebid”. Try a guided double in Full auctions and verify that the auction still counts once.


## Full auctions and play

**Guided South** deals fresh boards and selects a sequence the existing teaching rules can finish. You see South’s hand and the calls so far. Choose a call, read the explanation, then continue with the coach’s call or retry. If you prefer your own call, switch to controlling all seats from that exact point on the same deal. No further automatic advice is given in that mode. The guided review shows the calls made on the coached line.

The partnership exercises cover selected suit raises, weak twos, no-trump invitations, natural takeouts, Stayman and major fits. For example, after Stayman over 1NT, invite with 11–12 points and accept with 14. Selected competitive boards start with an opponent opening, followed by a simple overcall or a takeout double, partner’s response and the doubler’s rebid. When East or West opens and both North and South have balanced hands of at most nine points with no five-card suit, the guided exercise can run the East–West partnership sequence while North–South pass. Opponents otherwise pass by assumption. The coach filters out unsupported sequences including slam exploration and further interference. Its recommendation is one teaching line and other legal choices may be reasonable.

**All four seats** deals an unrestricted board. Bid each hand in turn through seven no trumps, with doubles and redoubles when legal. Changing the mode with the picker starts a fresh board. Restart keeps the current board and vulnerability and goes back to the dealer. This ungraded mode does not record results.

The auction engine handles in-turn calls, including four opening passes, three consecutive passes after a bid, and the first player of the winning partnership to name the final strain. See the [EBU law book](https://www.ebu.co.uk/documents/laws-and-ethics/laws/law-book-2017-ebu.pdf), definitions and Laws 17–22. Results show the contract, declarer, opening leader and tricks required. A passed-out board scores zero. Otherwise choose Play the contract or Defend as South. The same board, dealer, vulnerability, auction and doubling carry into play. The learner plays North and South when either declares, including when South is dummy. When East or West declares, the learner plays only South. Dummy appears after the opening lead. In All four seats the earlier auction already exposed hands.

After 13 tricks, view signed duplicate scores and expand the declarer breakdown. Review auction and play includes the actual calls, guided South explanations where applicable, decisions and all 13 tricks. Replay this contract keeps the auction and resets play. Go back to restart bidding or choose Next deal. A completed guided auction still records one result. The continuation and free auctions do not record separate practice attempts.

### Next milestone checks

- Finish a Guided South auction. Compare the dealer, original South hand, calls, vulnerability, leader and target before and after entering play. Finish the hand, review the score and auction, then replay without adding a second result.
- In All four seats pass until North opens one heart. Pass as East, raise to two hearts as South, then pass three times. Check North declares, East leads, South is dummy and the target is eight. Try a minor part-score and a slam too.
- Pass until East opens one diamond. Double as South and redouble as West, then pass three times. South leads before dummy appears. The defence needs seven tricks. Confirm the signed scores cancel and the review names the correct side.
- Try four opening passes. Check that there is no play button. Check both device sizes, larger text, VoiceOver and both appearances.

At the bidding milestone after PR #16, cover a guided auction with multiple South decisions, an alternative continued manually, four passes, a doubled contract, restart and a new board. Check auction order, VoiceOver, large text and both appearances on iPhone and iPad.

## Opening lead practice

In Card play, choose the opening card as West against South’s 3NT, four hearts or four spades. The exercise gives the suit to isolate card selection. Only West’s cards, the given suit and the contract inform the answer. Ambiguous holdings are filtered out. Try again preserves the hand and Next hand deals a new one. The contract is set on a random deal with 25–29 points between North and South and either two balanced hands for 3NT or a major fit with at least four trumps in South. No auction or makeability is assumed.

## Defence trainer

Open Card play → Defence trainer. West starts against 3NT. New defence deal lets you choose West or East against 3NT, four hearts or four spades. South declares. West leads before dummy is exposed. East first sees the opening lead and North’s play. Take five tricks against 3NT or four against a major game to defeat it.

The partner and hint engine use only their own holding, exposed dummy and public play. The practice declarer uses North and South and public play. These are offline rules and can miss stronger lines. Suggestions are captured before later cards appear. Review completed tricks to compare your card with the suggestion. Fourth-seat feedback can identify a cheaper winner, a missed trick or a change of lead without predicting the whole deal.

Only the first completed result counts per deal, including when hints are used. Replaying preserves all hands, position, contract and vulnerability. My Progress shows contracts defeated separately from single-decision accuracy. Cards and trick reviews stay in memory.

## Declarer table

Open Card play → Declarer play. Choose New deal for a fresh 3NT, four hearts or four spades. These are undoubled practice contracts with South declaring and randomly assigned vulnerability. The same game filters as in opening leads apply. The board is independent of the auction trainer.

West leads before dummy appears. Play North and South through 13 tricks. Cards that cannot be played are disabled. Each completed trick stays visible until Next trick. Replay preserves the deal, vulnerability and opening lead. North–South receives the raw duplicate score.

West chooses the opening lead from West’s hand and the contract. Once dummy appears, defenders use their legal cards, dummy and public play. They can cover honours, avoid overtaking a winning partner, return the opening suit at no trumps and look for ruffs when partner has shown a void. These are practice heuristics. Defence can make mistakes and the contract is not guaranteed to make.

### Plan the play

After West leads, expand Plan the play before touching a card. Compare an optional 0–13 count with the four suit rows. In 3NT count consecutive ranks from each ace, capped at the longer holding. This assumes entries and unblocking. In four hearts or four spades use the longer trump hand (South when equal). For a side suit of length N in that hand, count missing ranks among the top N across the two hands. In trumps limit N to the rounds needed for a near-even split. For example, with five out, A K x x x opposite x x x has one potential loser, the missing queen on the third round.

This is an initial risk estimate before allowing for the lead, distribution, promotion, discards, finesses or ruffs. It is not a prediction or a bidding point count. Comparing never plays a card or records a result. The first card from North switches to live hints. New deals and replay clear the estimate.

### Declarer techniques

Open Card play → Declarer techniques for nine original no-trump questions. Select a topic, answer, read the explanation and retry or continue. These short exercises are unscored and keep no history.

On a deal, use Plan the play → Compare counts → Ideas for this deal. The final section appears only for recognised holdings outside the opening suit. Suggestions use North and South alone, with at most one example per technique. They cover leading towards ace–queen, crossing to an ace, forcing out an ace and developing a long suit on a hypothetical split. They are possibilities for later tricks and do not assess the best line, lead or timing.

## Hand review

After trick 13, open Review all 13 tricks. The score breakdown uses the same duplicate result as the table. Each trick shows the four cards in order and its winner. Highlights cover ruffs and selected fourth-seat decisions. The reviewer reconstructs the acting hand at that point from the completed play record, restricts alternatives to legal cards and checks whether a cheaper card could have won immediately. It does not estimate how an alternative would affect future tricks. A duck or unblock may be intentional. Review stays in memory and resets with the board.

### Detailed post-hand analysis

Complete all 13 tricks in either role and open the trick review. The summary tracks when either side reached its target, counts wins by the winning card’s suit, and reveals the starting hands. Declarer can compare the reconstructed opening estimate with the actual result. This uses the planner’s calculation, not the learner’s typed estimate. Suit contracts also show the defenders’ original trump split and the number of ruffs that won tricks.

Decisions to revisit shows up to two comparisons and two examples of successful technique. The review only attributes plays to the controlled seat or seats. An alternative is offered for a fourth-seat decision where the other three plays are known. No future gain is assumed. Expand Hands before a trick to reconstruct each holding, including the card about to be played. During unfinished defence the ordinary review remains available without the full deal. Reports are calculated offline from the completed history and do not alter practice totals.
