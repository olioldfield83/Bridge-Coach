# Bridge Coach for iPhone and iPad

This is the first offline build. The SwiftUI app links the local BridgeCore package. There are three fixed, original practice questions, one each for opening bids, opening leads and declarer play. Each answer gives written feedback. Only the appearance preference survives relaunch. There is no network service, sign-in, analytics, payment or API key. The web prototype in the repository root remains separate.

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

For manual checks, use Airplane Mode on a device, retry each question, switch topics and check that feedback resets. In Settings try System, Light and Dark. Check large text, VoiceOver suit and rank announcements, rotation and compact iPad windows. The answer key is 1NT, king of spades and queen of hearts.

## Roadmap

The next step is legal card play and trick evaluation. Full games, history, StoreKit, artwork and distribution setup are later work.

Later enhancement — let the learner select a photo of a hand, recognise cards on device, correct the detected cards, confirm seat and auction, then request advice from the same offline rules. This build requests no camera or photo permissions.

## Deal a hand

From Home, open **Deal a hand**. The first board starts with North dealing and South selected. Switch through all four seats, then return to South to confirm the same cards remain. Each hand has 13 cards, sorted high to low within each suit. A dash means a void. Tap **New deal** to shuffle all 52 cards, rotate the dealer clockwise and keep the selected seat. Closing this screen discards the board.

The explorer is separate from the three fixed questions. It does not yet grade random hands. The package tests cover deck completeness, invalid hands, clockwise distribution, repeatable shuffle inputs and 1,000 shuffled boards.

## Check your count

Open **Deal a hand** and count the honours before tapping **Check my count**. Compare each suit with the breakdown. Switch seats or tap **New deal** to hide the answer. Check all four seats of one board to verify the total is 40 HCP. Repeat with large accessibility text and VoiceOver.

BridgeCore keeps suit lengths in spade, heart, diamond, club order and reports shape longest first. The Rule of 20 is a guideline for borderline hands. A balanced shape alone does not determine a bid. Basic Losing Trick Count assumes a trump fit and gives no extra credit for a singleton king or doubleton queen. No adjusted half-losers or distribution points are added to HCP.

The tests cover the three balanced shapes, unbalanced examples, 19/20/21 totals, short suits, extreme hands and 100 random boards.
