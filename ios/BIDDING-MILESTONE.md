# Bridge Coach bidding milestone

Test the current milestone branch or the merged main branch. Use the same revision on iPhone and iPad. The course has a fixed answer key, so a short sample is enough for this walkthrough.

## Start in Xcode

1. Open the project in the ios folder and choose the BridgeCoach scheme.
2. Select an iPhone simulator and press Command-R. Repeat the layout checks on an iPad simulator in portrait and landscape.
3. Start a fresh app session. Use the Acol course button near the top of the home screen. The three starter questions have their own progress counter.

## Check a learner’s journey

| Action | Expected result |
| --- | --- |
| Open lesson 1 and choose 10 on question 1. | Feedback explains 3 + 0 + 5 + 0 = 8. Other choices lock. |
| Return to the course list and reopen lesson 1. | One answered and one to review. The lesson opens on question 2. |
| Go back and select Review missed questions. Choose 8. | On returning to the list, one answered, one correct and none to review. |
| Close and reopen the course without quitting. | Progress remains. The three starter questions are unchanged. |
| Use the numbered question menu to visit the examples below. | The hand, question and explanation change together. Try again clears the selection and keeps the same hand. |
| Reset course progress. Cancel first, then confirm. | Cancelling keeps answers. Confirming clears only course answers. |

## Spot-check the teaching

| Lesson and question | Expected answer | Reason |
| --- | --- | --- |
| 3.9 | 2♥ | Weak two with six hearts |
| 4.4 | 2♣ | Stayman with both four-card majors |
| 4.6 | 2♠ | Natural weak takeout without transfers |
| 5.6 | 2♥ | Five hearts and ten points over one spade |
| 6.6 | 2♦ | Deny a four-card major after Stayman |
| 7.7 | Pass | Vulnerable with seven points |
| 8.8 | Double | Too strong for a direct 1NT overcall |
| 9.1 | 1♠ | Even with zero points, respond to the double |
| 10.2 | West | South named spades first |
| 11.2 | Six of hearts | Fourth highest |
| 12.3 | Queen of spades | Finesse against West |

## Random trainers and full auctions

- Open each of the five individual bidding trainers. Answer once, retry and deal again. Retry must keep the hand, auction and vulnerability. A new deal must remove the old answer.
- In Full auctions, choose Guided South. Follow the coach until three passes finish the auction. Check the final contract, declarer, opening leader and target tricks. Review South’s calls and restart the same board.
- Choose a different legal call from the coach’s recommendation and take over all seats. Confirm your call appears in the same auction and the next player acts unless your pass ended the auction.
- In All four seats, pass four times. Expect a passed-out board. Restart, bid 1NT, double, redouble and pass three times. Expect 1NT redoubled by the dealer, seven tricks required, with the player to the dealer’s left leading.

## Device and accessibility checks

- Try light, dark and system appearance. Check hearts and diamonds in the hand and answer buttons. Rotate the iPad and try a narrow window.
- Increase text size and use VoiceOver. Check that 2♥ is spoken as a bid in lesson 3 and 6♥ as a card in lesson 11. Verify the feedback and next question are reachable.
- On a physical device, try the course and a random deal in Airplane Mode. Quit and relaunch. Learning progress and appearance should remain. The active deal should clear.

Record the device, iOS version, lesson number or auction, expected result and actual result for any problem. For a random deal, capture the hand and auction before dealing again.
