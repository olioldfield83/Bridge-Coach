# Combined iPhone and iPad test

Use the current milestone branch. It includes the course, bidding trainers and all three card-play changes. Open the BridgeCoach project, choose an iPhone simulator and press Command-R. Repeat the layout checks on iPad.

1. On Home, open Card play → Opening lead practice. Pick a card in the named suit. Check the recommended lead and reason, then retry. The same 13 cards should remain. Next hand should clear the answer.
2. Open Declarer play. West leads against 3NT. North is dummy. Play one legal card from dummy and check that East follows automatically. Try a disabled card. It must leave the trick unchanged.
3. Complete the trick. Read the four cards and winner before tapping Next trick. The winner leads, including when a defender wins. Confirm that the two trick counts add up to the number of completed tricks.
4. Try New deal during play and cancel. Keep the same board. Finish all 13 tricks. Nine are needed in 3NT. Open Review all 13 tricks and expand the score. Check the winner and order of the last trick against the table. Toggle highlights if present. A hand can have no highlights.
5. Close review and replay the same board. Verify the opening card and both hands are unchanged and the score and review have cleared. Choose a new deal in four hearts or four spades. Ten tricks are needed. Check that a player who cannot follow suit may discard or trump.
6. Repeat a few tricks with dark appearance, larger text and VoiceOver. Check card names, inactive cards and current player. On iPad try both orientations. On a physical device try Airplane Mode.
7. Replay a board using the same North and South cards for all 13 tricks. Compare the defenders’ cards, winners and final score with the first review. Repeat in a suit contract and at no trumps. In fourth seat, look for a defender saving a high card when partner is winning or using the cheapest winning card when the opponents are winning.
8. Include the [bidding and course walkthrough](BIDDING-MILESTONE.md) in this same testing session. There is no need to repeat it for each branch.

For problems, capture a screenshot with the game, hand, trick number and cards visible before changing deals. Practice results persist. The full deal and trick review are in memory only.

## Opening plan checks for the next card-play milestone

- Before playing from dummy in 3NT, expand Plan the play. Check both hands match the table. Try a count, compare it and add up the four rows. The shortfall should be nine minus the winners, floored at zero.
- Change the count and compare again. The opening lead, score and turn should stay unchanged. Replay before playing and check that the answer is hidden and the count reset.
- In four hearts and four spades check the longer trump hand is used (South on ties). Verify the assumed split, the missing ranks in each suit and how many potential losers exceed three.
- Play directly without comparing. Check live hints replace the opening exercise, then replay and try a new deal. Check larger text and VoiceOver. Only finishing the hand should record a practice result.

## Declarer techniques at the next milestone

- Open Card play → Declarer techniques. Answer a question incorrectly and read the explanation. Retry, choose the correct answer and advance. Check that switching topics clears the answer and starts at question one. Complete all three topics and confirm practice totals have not changed.
- At the declarer table compare counts before playing. Where Ideas for this deal appears, check each holding against North and South. The opening suit must be excluded. Leading towards North’s ace–queen puts West second, and leading towards South puts East second.
- Check that opening a hint leaves the turn unchanged, playing from dummy returns to live hints and replay clears the revealed answer. Check suit colours, larger text and VoiceOver on both device sizes.

## Defence at the next milestone

- Open Card play → Defence trainer as West. Confirm dummy is hidden before the opening lead, including when using Show hint. Play a card and compare all four plays with the winner. Tap Next trick and check that North’s remaining cards appear.
- Try New defence deal and cancel. Then choose East against four hearts. West and North should have played first. Where possible, try an off-suit card while holding the led suit. It should be disabled.
- Review completed tricks and return to the same turn. Complete all 13 tricks and check the East–West score and result. Four tricks defeat four hearts or four spades. Five defeat 3NT.
- Replay with the same choices. Check the same tricks and suggestions, and one completed defence result in My Progress. Relaunch to verify persistence. Check opening leads and declarer totals are unchanged.
- Try four spades, both appearances, large text, VoiceOver and an offline session. Confirm an abandoned deal adds no result.

## Detailed review after trick 13

1. Finish 3NT as declarer. Compare the opening count with the planner and verify that winners by suit total 13. Check the result was secured at the first nine North–South or five East–West tricks.
2. Open all four starting hands. Expand hands before tricks 1, 7 and 13. Each player should have 13, 7 and 1 card respectively. Try Highlights only and compare a suggested fourth-seat alternative with the cards held at that point.
3. Defend four hearts or four spades. Before finishing, open the review and verify that unseen hands remain hidden. Finish and verify the first ten North–South or four East–West tricks secured the result. The running trump count must finish at zero.
4. Check personal examples refer to your defending seat. A hand may have no clear example. Replay and try a suggested alternative. Check that no previous full report is visible during play and My Progress counts the board once.
5. Check the summaries, individual holdings and trick cards on iPhone and iPad with light and dark appearance, large text and VoiceOver.
