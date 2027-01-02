# AGENTS.md

Guide for AI agents working in this repository. Read this fully before doing anything. If this file conflicts with a task description, stop and ask a human.

## 1. Project overview

This project prepares comics for different platforms. It does two main things:

1. **Panel recognition**: takes a comic page image and detects the individual panels (bounding boxes or polygons, plus reading order).
2. **Reflow / reshape**: re-lays out the detected panels for a target platform. Example: a page with a 2x2 panel grid becomes a 1x4 vertical strip for mobile reading.

The goal is that one source comic can be exported cleanly for many targets (mobile, tablet, web, print, e-reader).

### Key concepts

| Term | Meaning |
|------|---------|
| Page | One source image of a comic page |
| Panel | A single framed region of a page, detected by the recognizer |
| Reading order | The order panels should be read (left-to-right or right-to-left, top-to-bottom) |
| Layout | An arrangement of panels, e.g. `2x2`, `1x4` |
| Target / preset | A platform profile (size, aspect ratio, layout rules) that reflow outputs to |

### Repository map

```
Package.swift                     # SwiftPM manifest (macOS 14+, Swift 5.9+)
Sources/ImageInspector/           # macOS SwiftUI app ("Comics Reshape"): UI, loading, saving, reflow
  ImageProcessor.swift            #   stacks panels into a strip; renderExports builds per-platform files
  PlatformPreset.swift            #   platform presets and export specs, as data
  ContentView.swift               #   three-column layout, platform picker, Save flow
Sources/PanelDetection/           # panel detection + reading order library (no AppKit/SwiftUI)
  PanelDetector.swift             #   pure Swift, works on an RGBA buffer; runs on Linux too
  PanelDetector+CoreGraphics.swift  #   CGImage entry point used by the app
Tests/PanelDetectionTests/        # XCTest unit tests for detection and reading order
Tests/ImageInspectorTests/        # XCTest unit tests for the strip builder, presets and export files (macOS only)
.github/workflows/tests.yml       # CI: runs swift test on macOS for every PR and push to main
samples/                          # synthetic sample pages + manifest.json with expected panels
docs/privacy.md                   # privacy policy (linked from the App Store listing)
App/ComicsReshape.xcodeproj       # Xcode app project for Mac App Store builds; compiles both Sources/ folders
App/                              #   icon asset catalog, sandbox entitlements, Info.plist extras, privacy manifest
scripts/build-app.sh              # builds the shareable (non-App Store) .app bundle and zip into dist/
scripts/make-samples.py           # regenerates samples/ (needs Pillow)
scripts/make-icon.swift           # icon helper used by build-app.sh
scripts/render-icon.swift         # renders assets/icon.svg to assets/icon.png (1024x1024)
scripts/make-appiconset.swift     # regenerates App/Assets.xcassets/AppIcon.appiconset from assets/icon.png
assets/icon.svg                   # editable app icon source; assets/icon.png is rendered from it
```

### Build, run, test

```
# install   Xcode 15+ (or a Swift 5.9+ toolchain) on macOS 14+. No other dependencies.
# run       swift run ImageInspector          (or open Package.swift in Xcode and Run)
# build app ./scripts/build-app.sh [version] [build]  (friend build: dist/Comics Reshape.app and .zip)
# store     open App/ComicsReshape.xcodeproj, Product → Archive (see README)
# test      swift test   (also runs in CI on every PR; a PR must be green before merge)
# samples   python3 scripts/make-samples.py   (pip install pillow; rewrites samples/ and manifest.json)
# lint      none configured yet
```

The app target needs SwiftUI/AppKit, so it only builds on macOS. The `PanelDetection` library and its
tests are platform-independent; on Linux `swift test` fails building the app target, so build the tests
with `swift build --build-tests` (ignore the app errors) and run
`.build/<triple>/debug/ImageInspectorPackageTests.xctest`. The sample-page tests decode PNGs with
ImageIO and are skipped off macOS.

If you add, rename or remove a Swift file in `Sources/ImageInspector` or `Sources/PanelDetection`, add it to
the Xcode project too (it lists files explicitly), or the App Store build breaks. The app's own code imports
`PanelDetection` behind `#if canImport(PanelDetection)` because in the Xcode project both folders are one module.
If you start using an API from Apple's required-reason list, declare it in `App/PrivacyInfo.xcprivacy`.

### Platform presets

Supported targets (owner decision, Dec 2026): a **vertical scroll strip** (Webtoon-style) and **square or portrait social posts** (Instagram-style) only. Do not add other platforms without a human asking.

Defined as data in `Sources/ImageInspector/PlatformPreset.swift`:

- An `ExportSpec` is one kind of output: `content` (`.strip` = opening panel + panels + closing panel in one tall image, or `.singlePanels` = one image per panel, no opening/closing), canvas `width`, optional `height` (`nil` = follows content), `padding`, `background`, and `fileStem`.
- A `PlatformPreset` is a picker option: a stable `id`, a `name`, and the list of `ExportSpec`s one download writes.

| Picker option (Export menu) | Preset id (never change) | Files written |
|---|---|---|
| Vertical strip + square posts (default) | `webtoon+instagram-square` | `strip` (800 wide) + `1…N` (1080×1080) |
| Vertical strip + portrait posts | `webtoon+instagram-portrait` | `strip` (800 wide) + `1…N` (1080×1350) |
| Vertical strip | `webtoon` | `strip` only |
| Square posts (1:1) / Portrait posts (4:5) | `instagram-square` / `instagram-portrait` | `1…N` only |

Names shown in the app are generic on purpose (owner decision, Jan 2027, #19): no "Webtoon" or "Instagram" anywhere
in the UI or file names, to avoid implying an affiliation. The ids predate that and are kept so remembered choices still work.

`renderExports` turns the full-resolution processor output into those files; `render(_:to:)` scales uniformly to fit the canvas minus padding and letterboxes the rest, so nothing is cropped. To change a size or add a combination, edit the data; do not add a code path.

Run the tests (and the linter, once one is configured) before opening a PR. Do not open a PR with failing checks unless you state why in the PR description.

## 2. Hard rules (never break these)

1. **Never commit or push to `main`.** Not directly, not "just a small fix", not a force push. Do not rewrite history on any shared branch.
2. **Every change starts from a GitHub issue.** Find an existing issue or open a new one before writing code (see section 4).
3. **Every change lands through a pull request into `main`.** One PR per issue.
4. **Identify yourself on the first line of every GitHub comment** (see section 3).
5. **Do not merge your own PR** and do not approve your own PR. A human merges.
6. **Never commit secrets**, API keys, tokens, or `.env` files.
7. **Do not modify or delete sample/test comic assets** unless the issue is specifically about them. Source comics may be copyrighted; do not add new copyrighted comic pages to the repo without explicit human approval.

## 3. Agent identity (required on every comment)

The **first line** of every GitHub comment you write must state which agent you are, in this exact format:

```
**[Agent: <agent-name>]**
```

Example:

```
**[Agent: panel-detector]**

I reproduced the bug on `samples/page_07.png`. The recognizer merges the two bottom panels because the gutter is thinner than the threshold. Proposed fix in the linked PR.
```

This applies to:

- Issue bodies and issue comments
- Pull request descriptions
- PR comments and review comments (including inline ones)
- Review summaries

Rules:

- The tag is on the **first line**, with nothing above it, not even a blank line or a greeting.
- Use the same agent name every time. If you don't have an assigned name, use the one in your task prompt. If neither exists, ask a human before commenting.
- Never impersonate another agent or a human.
- If several agents work on one issue, each tags its own comments, so the history shows who said what.

Commits are not comments, but end each commit message with a trailer so authorship is traceable:

```
Agent: <agent-name>
```

## 4. Workflow

### 4.1 Start with an issue

1. Search open issues for the work. If one exists, comment on it (with your agent tag) saying you're taking it. If someone else is already assigned or has claimed it, pick something else or ask.
2. If none exists, open a new issue. Include:
   - **Problem or goal**: what's wrong or what's needed
   - **Context**: affected component (detection, reflow, presets, CLI, ...)
   - **Acceptance criteria**: a checklist that defines "done"
   - **Sample input**, if relevant (path to an existing sample, not a new copyrighted image)
3. Keep issues small and focused. If a task is large, open a parent issue and split it into sub-issues.
4. If you discover unrelated problems while working, open **separate issues** for them. Do not fold them into your PR.

### 4.2 Branch

Create a branch from an up-to-date `main`:

```
<type>/<issue-number>-<short-description>
```

Types: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`.

Examples: `fix/42-merged-bottom-panels`, `feat/57-mobile-1x4-preset`.

Before you make any commit, confirm you are not on `main`:

```
git branch --show-current
```

### 4.3 Implement

- Keep the change scoped to the issue.
- Add or update tests. For recognition changes, include a test against at least one sample page. For reflow changes, test the layout transformation (e.g. 2x2 to 1x4) including panel order.
- Update docs and this file's repository map if you change structure or commands.
- Use clear commit messages, with the agent trailer from section 3.

### 4.4 Open a pull request

- Base branch: `main`.
- Title: short and descriptive, mentioning the issue, e.g. `Fix merged bottom panels (#42)`.
- Description, starting with your agent tag on the first line, then:
  - `Closes #<issue-number>`
  - What changed and why
  - How you tested it (commands run, samples used)
  - Before/after output for visual changes (panel overlays, reflowed pages)
  - Known limitations or follow-ups (link new issues)
- Open as a draft if the work isn't ready for review.

### 4.5 Review and iterate

- Respond to review comments with your agent tag on the first line.
- Push fixes to the same branch. Do not force-push after review has started unless asked.
- Wait for a human to merge. After merge, the issue should close automatically through `Closes #N`. If it doesn't, comment on it.

## 5. Domain guidance

Panel recognition and reflow are easy to break in subtle ways. Keep these in mind:

- **Reading order matters.** Reflowing is only correct if panels are in the right order. Support left-to-right (Western) and right-to-left (manga) explicitly; never assume one.
- **Panels are not always rectangles.** Handle diagonal gutters, overlapping panels, borderless panels, and full-page splash pages gracefully. When unsure, prefer keeping a region intact over cutting a panel in half.
- **Never lose content.** Reflow must not crop speech bubbles, captions, or artwork that crosses panel borders. Flag low-confidence cases instead of silently cutting.
- **Presets are data, not code paths.** Platform targets (mobile, tablet, etc.) should be defined as configuration where possible, so adding a platform doesn't require new logic.
- **Preserve quality.** Avoid repeated lossy re-encoding. Keep original resolution through the pipeline and resize only at export.
- **Make regressions visible.** When you change detection or reflow behavior, show before/after results on the same sample pages.

## 6. When to stop and ask a human

Stop, comment on the issue (with your agent tag), and wait if:

- The issue is ambiguous or acceptance criteria are missing.
- The fix requires changing public interfaces, output formats, or dependencies in a breaking way.
- You'd need to add new binary assets or large files.
- Tests fail for reasons unrelated to your change.
- You're about to do something this file forbids.

## 7. Checklist before requesting review

- [ ] Working from an issue, on a non-`main` branch
- [ ] PR targets `main` and contains `Closes #N`
- [ ] First line of the PR description is the agent tag
- [ ] Tests added or updated, and passing
- [ ] Linter passes
- [ ] Docs updated if behavior or structure changed
- [ ] No secrets or unapproved assets committed
- [ ] Unrelated findings filed as separate issues
