# Bridge Coach checks

**Bridge Coach checks** runs three independent Ubuntu jobs on pull requests and pushes to main. A queued Mac does not delay them.

- **BridgeCore tests** runs the Swift package tests, including rules, deals and scoring.
- **Swift syntax and whitespace** parses tracked Swift sources without linking Apple frameworks. It checks final newlines, trailing whitespace and indentation tabs.
- **Privacy and Xcode settings** checks the shared scheme, device families, supported platforms, app resource entry and existing manifest declarations. Review any changed declarations against actual app behaviour. This check cannot detect undeclared data flows.

**Bridge Coach iOS** runs the native simulator build for changes under ios, excluding Markdown and standalone research, and for edits to its workflow. It verifies the built app contains a readable privacy manifest. It does not boot a simulator. Keep the native build as a review requirement for app changes. A path-filtered workflow can stay pending if required unconditionally on documentation-only PRs.

## If GitHub cannot allocate a Mac

Check the annotations and whether any steps started. For a runner allocation failure, rerun the failed job or choose **Actions → Bridge Coach iOS → Run workflow**, select the affected branch and tick the Apple silicon option to use the other runner pool. Verify the commit and branch before relying on a manual result. Manual runs build the selected branch and do not replace a required PR check. Compilation errors need investigation even when every Linux job passes.

## Before TestFlight

Run both workflows on the intended release revision. In **Bridge Coach iOS**, tick the Release option for macOS package tests and an unsigned device build alongside the simulator build. This leaves signing, archive validation, App Store submission and hands-on device testing separate.

## Local checks

From the repository root with Swift 6, Python 3.10+ and Git installed, run the following in a temporary virtual environment.

```sh
python3 -m pip install --only-binary=:all: --require-hashes -r .github/ci/requirements.txt
python3 .github/ci/check_project.py
python3 .github/ci/check_format.py
git ls-files -z 'ios/*.swift' | xargs -0 swiftc -frontend -parse
swift test --package-path ios/BridgeCore
```

The pinned Python parser is used only for development checks. It is not linked into the app. The simulator build instructions are in [the iOS guide](../../ios/README.md).
