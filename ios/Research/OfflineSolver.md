# Offline double-dummy review

**Decision — keep DDS outside the shipping app for now.** A paid, offline build looks feasible under the identified licence. We ran the solver on Linux. We have yet to demonstrate an iOS build, safe resource use or acceptable performance on a phone. Continue with the app design independently.

## What a learner could see

After play, offer an optional “With all four hands visible” comparison. For example, if a finesse loses to a hidden king, a solver might find a winning line by knowing where the king sits. That alone cannot establish that the learner made a mistake. Explain the information available at the time separately. Keep the existing legal-play and duplicate scoring engines authoritative. Never use the solver to assess Acol bids or silently reveal hidden cards during a lesson.

## Evidence and reproducible checks

We inspected [DDS 3.1.0](https://github.com/dds-bridge/dds/releases/tag/v3.1.0) at commit `fe6a6581a13535779eda5d9141aa704b3f6c8965`. The [standalone probe](SolverProbe.cpp) uses original synthetic positions and the single-board C entry point. Neither the probe nor DDS is in an app or package target.

On Linux with GCC 14.2 and C++20, the six calls returned the expected future tricks for the partnership **next to play**.

| Position | No trumps | Hearts as trumps |
| --- | ---: | ---: |
| South leads the last trick with the spade ace, East holds a heart | 1 | 0 |
| Same trick after South leads, West to play | 0 | 1 |
| North leads, each seat holds a complete suit, East holds hearts | 13 | 0 |

A seventh call deliberately supplied an invalid strain. DDS returned `RETURN_TRUMP_WRONG` (−18) without creating `dump.txt` when error dumps were disabled. This checks one failure path. The extreme full board tests mapping, not typical solve time.

To reproduce on Linux, use a separate clean checkout of the pinned DDS commit. Set `DDS_ROOT` to its absolute path. From the Bridge Coach repository root run the following in a subshell. The build uses temporary storage and requires no change to the Xcode project.

```sh
(
set -eu
src="$DDS_ROOT/library/src"
probe="$PWD/ios/Research/SolverProbe.cpp"
work=$(mktemp -d)
find "$src" -name '*.cpp' -print0 | xargs -0 -P 4 -n 1 sh -c '
  g++ -std=c++20 -O2 -DDDS_NO_DUMP_ON_ERROR -DDDS_NO_STATIC_INIT \
      -I"$1" -c "$3" -o "$2/$(basename "$3").o"
' compile "$src" "$work"
cd "$work"
g++ -std=c++20 -I"$src" "$probe" ./*.o -pthread -o probe
./probe
test ! -e dump.txt
)
```

## Issues to resolve before integration

1. **Apple initialisation.** [dds.cpp](https://github.com/dds-bridge/dds/blob/fe6a6581a13535779eda5d9141aa704b3f6c8965/library/src/dds.cpp) can initialise at load time. [init.cpp](https://github.com/dds-bridge/dds/blob/fe6a6581a13535779eda5d9141aa704b3f6c8965/library/src/init.cpp) queries hardware even when limits are supplied. The [Apple branch](https://github.com/dds-bridge/dds/blob/fe6a6581a13535779eda5d9141aa704b3f6c8965/library/src/system/system.cpp#L226-L245) invokes a shell command via `popen`. Remove that path for iOS, use a conservative memory budget and verify exactly one initialisation and teardown. The Linux static-init flag in the experiment does not disable the Apple constructor.
2. **Swift boundary.** The [C ABI header](https://github.com/dds-bridge/dds/blob/fe6a6581a13535779eda5d9141aa704b3f6c8965/library/src/api/dds_c_api.h) itself needs C++. Build a small C++20 adapter exposing a plain C header to Swift. Use a single serial background worker owning one context. Validate before calling, check return codes, ignore stale results after changing deals and keep practice available after errors.
3. **Correct perspective.** Use explicit N/E/S/W and spades/hearts/diamonds/clubs indices 0–3, NT 4, and rank bits 2–14. Supply the trick leader, cards already played to that trick in order and only remaining holdings. If defenders are next, subtract their projected tricks from the number of unfinished tricks, including any partial trick. Add declarer’s completed tricks before calling `DuplicateScore.calculate`. Test both partnerships and all four positions in a trick against independently solved endings.
4. **Privacy.** Set `DDS_NO_DUMP_ON_ERROR` for the library itself. [DumpInput](https://github.com/dds-bridge/dds/blob/fe6a6581a13535779eda5d9141aa704b3f6c8965/library/src/dump.cpp#L269-L290) can otherwise write deal data. Disable debug logging, inspect the sandbox after malformed inputs, and check network activity and required-reason APIs in the archive. Keep hands transient and exclude photos and identifiers from solver inputs. This research changes no app data flows.
5. **Device evidence.** Build an isolated arm64 device and simulator target before linking the app. Compare cold and repeated solves on an older supported iPhone and iPad across at least 100 reproducible shuffled boards and difficult endings. Record median and 95th percentile latency, peak memory, thermal behaviour, launch cost and binary size. Test backgrounding, memory pressure and rapid navigation. Require correct answers, no UI blocking, no unexplained writes or traffic, and no crashes. If these checks fail, keep authored offline lessons available without the solver.

## Commercial distribution and rights

The pinned [licence](https://github.com/dds-bridge/dds/blob/fe6a6581a13535779eda5d9141aa704b3f6c8965/LICENSE) is [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0). It allows commercial object-code distribution subject to its terms and does not require publishing Bridge Coach source. No separate NOTICE file appeared in the reviewed tree. This is a technical assessment, not legal clearance of a future binary.

Before shipping, inventory the exact files and any linked dependencies, confirm their terms and record the source revision and patches. Include the complete licence with the app, preserve applicable attribution including Bo Haglund and Soren Hein, mark changed files prominently and carry forward required notices if present. Check any separate terms and patent issues. Avoid implying endorsement. Do not import upstream sample deals, books, club materials or artwork without separate rights checks.

Bundle reviewed code at build time. Verify the distribution archive against [Apple review guidelines 2.5 and 5](https://developer.apple.com/app-store/review/guidelines/) and review privacy disclosures again if the implementation changes. Escalate unresolved rights questions before distribution.
