# comics-reshape

Detects the panels on a square comic page and re-lays them out for other platforms.

## Output layouts

Pick a layout at the top of the output column:

- **Strip**: every panel stacked in one tall image (`comics.png`).
- **Carousel 4:5**: Instagram feed slides (`slide-1.png`, `slide-2.png`, …).
- **Carousel 9:16**: Stories, Reels and TikTok slides.

Carousel slides keep the panels in reading order and never split a panel across two slides. A panel too tall for one slide is scaled down to fit. The header (if set) opens the first slide and the footer closes the last one. Download also saves every panel on its own as `1.png`, `2.png`, ….

## Build and test (macOS 14+)

```
swift build
swift test
./scripts/build-app.sh   # shareable .app bundle in dist/
```
