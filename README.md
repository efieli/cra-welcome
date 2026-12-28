# Cra welcome: opening animation and setup

A new first launch for Cra, modelled on Arc's: a blob floats over the dimmed desktop and grows into the window,
Cra's C opens into a smiling face, winks and is a C again, the line comes in, and setup follows. Cra has no accounts, so where Arc asked to sign in
there is a "No account. Just a browser." page, where the C kicks a ball over its head, with a film of Cra beside it.

Based on `crabrowser/cra` main at `500c4a2` (27 Dec 2026). Native SwiftUI, no new dependencies, macOS 14+.

![The import page](screens/03-import.jpg)

| | |
|---|---|
| ![Favorites](screens/05-apps.jpg) | ![Theme](screens/06-theme.jpg) |
| ![Cra Card](screens/08-card.jpg) | ![First steps](screens/09-first-steps.jpg) |

[The opening with its sound](videos/opening.mp4) · [every page](screens) · [the demo app](../../releases/latest)

This is a proposal for [Cra](https://github.com/crabrowser/cra), not part of it.

## Add it

Download [`cra-welcome.patch`](cra-welcome.patch) into a checkout of Cra, then:

    git checkout -b welcome 500c4a2      # or your current main
    git apply --3way cra-welcome.patch
    scripts/build.sh debug

`source/` has the same files, at their paths in the repo, if you would rather copy them.
See it without building Cra: `Cra Welcome Demo.app` in the [latest release](../../releases/latest) (Apple silicon; ⌘R replays the
opening; its data is made up). It isn't notarized, so macOS blocks it at first: System Settings ▸ Privacy & Security ▸ Open Anyway.

## What changes

Two existing files:

- `Sources/Cra/UI/Onboarding/ImportFlow.swift`: `ImportWindowController` hands its window to `WelcomeWindow` on a first
  launch. Import from the menu is untouched.
- `Sources/Cra/UI/Settings/MemberCardView.swift`: `TiltingMemberCard`, `MemberCardColumn`, its `joined` and `save` are no
  longer `private`, so the welcome can show the same card. Nothing in Settings changes.

| New file | What it is |
|---|---|
| `CraCore/Welcome/WelcomeTimeline.swift` | Every beat of the opening and its easing, as pure functions |
| `CraCore/Welcome/CraWink.swift` | The C's motion: where the line, the colours and the eyes are at any second |
| `CraCore/Welcome/CraWinkPoses.swift` | The eight drawn lines it passes through, as numbers |
| `CraCore/Welcome/CraKick.swift` | The other motion: the C kicks a ball and takes it back |
| `CraCore/Welcome/CraMarkShape.swift` | A moment of the wink as outlines to fill, and the drops both share |
| `CraCoreTests/WelcomeTimelineTests.swift` | 11 tests for all of these |
| `UI/Welcome/CraWinkMark.swift` | The winking C: `.outline` (white lines) or `.colour` (the brand mark) |
| `UI/Welcome/CraKickMark.swift` | The kicking C, an outline in one colour |
| `UI/Welcome/WelcomeOpeningView.swift` | The blob, the line and the arrow button |
| `UI/Welcome/WelcomeMusic.swift` | The opening's music: starts with the first frame, fades when the opening is left |
| `UI/Welcome/WelcomeEffect.swift` | The sounds of the smile and the kick, timed to the C's motion |
| `UI/Welcome/WelcomeWindow.swift` | The clear overlay window, then the real one in its place |
| `UI/Welcome/WelcomeFlowView.swift`, `WelcomeSteps.swift` | The pages |
| `UI/Welcome/MiniBrowser.swift`, `WelcomeParts.swift` | Drawn Cra window, sizes, colours, controls |
| `UI/Welcome/WelcomeSites.swift` | The site icons, the favorite's tile and the folder, drawn by the sidebar's own numbers |
| `UI/Welcome/WelcomeHost.swift` | The protocol the pages talk to |
| `UI/Welcome/CraWelcomeHost.swift` | Its answers, from the existing `ImportFlowModel` |
| `resources/brand/welcome/` | The film, five pictures, nine site icons, the music and two sounds, 5.5 MB. `build.sh` already copies `resources/brand` |

## The pages

Opening → No account → Pick a browser → *Cra's own import steps* → Favorite apps → Theme → Ad blocking → Cra Card → First steps

The import itself is not rewritten. Safari export, the password prompt, spaces, extensions and progress are your
existing `ImportFlowView`, drawn inside the floating card, which is 928 × 544 for that reason.

On that page the first line says that Arc has shut down but can still be imported from, and Arc's row says "Import still
works". Both show only when Arc is offered, which is while its folder is on the Mac, even with the app deleted
(`ImportSource.isAvailable`). The line gives way to the Full Disk Access note.

**Favorite apps** and the small drawn window show favorites as Cra's sidebar does: 47 pt tiles with 12 pt continuous corners
8 pt apart, a 16 pt icon, and on a picked one the open favorite's fill, 2 pt rim in the icon's main colour and shadow. They
come from `FavoritesLayout`, `SidebarTones`, `FavoriteFill`, `FavoriteRim`, `FavoriteTileShadow` and `FolderTones`, so they
follow the sidebar if those change; the corner and icon size are written in `WelcomeFavoriteTile`. Icons from the imported
browser come first, then the ones in `sites/`, then the sidebar's globe.

**First steps** shows the small window in the theme just picked, light or dark, from that theme's own `SpacePalette`
(`MiniLook`). In "A space for each part of life" the first space has it and the others its neighbours, the same theme with
the hue turned 55° each. The film on "No account" comes before any theme and keeps its own colours.

The theme and the card are not redrawn either:

- **Theme** is `SpaceStyleEditor`, the editor Edit Theme Color… opens, inline as in the New Space sheet. What it makes is
  saved as it is with `ImportFlowModel.setTheme`. The welcome's own colours follow it.
- **Cra Card** is Settings ▸ Account's `TiltingMemberCard`. It has the Mac account's full name; the page asks if that
  is right and Change opens the field. The card changes when the typing is done (Return, Done, leaving the field, or 1.2 s
  without a letter: `WelcomeMetrics.Time.typed`), not on each letter, because `MemberCard` picks the nickname and the
  colours from the name. The name is saved in `settings.memberName`, so Settings has it afterwards. An empty field, or the
  Mac's own name, saves nothing.

## The wink

4.3 seconds, from a plain C to a plain C:

1. Blue is squeezed into a ball and pushes coral, green and yellow along, one after the other, without stopping.
2. The yellow end swings up and lets go of two drops, one just after the other. Each hangs on by a neck that stretches
   and snaps, turns from yellow to the mark's green, and lands as an eye on a small bounce.
3. The stroke opens into a smile. The right eye winks.
4. The eyes jump back. The C keeps still until the first one lands on the yellow end, squeezes it and knocks
   it home. The second drives it a little further in, and the colours open again, yellow to blue, until it is a C.

The C is one line that turns directions, so its stroke stays even, and at rest its divisions are the brand mark's. The
round ends follow the curve, which puts them up to 0.35 pt (of 64) from `brand/cra-segments.svg`.

- Opening: white outline on blue, once.
- "First steps" page: in colour, once.
- `videos/c-wink-outline.*` and `videos/c-wink-color.*` show each one alone.

## The kick

2.6 seconds, on the "No account" page, once every 5 seconds. It is a blue outline: the accent, as the button below it, and
the mark's lighter blue in dark mode, where the accent is hard to see.

Blue pushes the other colours along until yellow lets go of a ball. It flies over the C, which slides round to take it on
the blue end, and the landing opens the C again. It is the website's `<cra-kick look="outline">`, with the same values.

## Change things

| To change | Edit |
|---|---|
| Timing of the opening | `WelcomeOpening.Beat` |
| Speed, bounce, squeeze, how the drops hang on, where the eyes sit | `CraWink.Feel`, one named number each |
| The kick's speed, squeeze, bounce and the ball's flight | `CraKick.Feel` |
| The eyes' paths through the air | `out` and `back` in `CraWink.Motion` |
| The eyes' colour | `CraMarkShape.eyeHex` |
| How fast and how far the background's lights drift | `lights` in `WelcomeBackdrop` (`WelcomeParts.swift`), set to Arc's pace |
| The line "Someone had to bring it back." | `WelcomeOpeningView.line`. A longer one needs a later `Beat.button` |
| The first steps' words | `WelcomeLesson.text`. Two lines are always kept for them; longer text shrinks a little, then is cut |
| Sizes, corners, type | `WelcomeMetrics` |
| The music, its volume | Replace `intro.m4a`; `WelcomeMusic.volume`. How long it takes to fade: `WelcomeMetrics.Time.hush` |
| The smile's and the kick's sounds, their volume | Replace `smile-opening.m4a` (the opening), `smile.m4a` (a click on the last page's C), `kick.m4a` (0.4 s of lead before the C moves: `WelcomeEffect.lead`); `WelcomeEffect.Name.level`, -2 dB for the opening and -10 dB |
| The wavy divider of the setup's pages | `WavyEdge` in `WelcomeParts.swift`: a 14 pt wave, 3.2 pt tall, with a 1 pt line in the accent |
| A site's icon on the favorites page | An SVG in `resources/brand/welcome/sites`, and its host in `WelcomeSites.names` |
| The line about Arc | `lead` of the `.browser` page in `WelcomeFlowView`, and `BrowserRow` in `WelcomeSteps` |
| The film | Replace `cra-demo.mov` (1920 × 1190, 18 s loop, silent). `preview-tools/DemoScene.swift` draws it |

If `Feel` makes the wink longer, move `Beat.markOut` and what follows it; a test fails when they overlap.

All text goes through `L10n.tr`, and `scripts/l10n.py check` passes.

`pt-BR-translation.patch` has the opening line in Brazilian Portuguese: "Alguém tinha que trazer de volta." It is
apart because `CLAUDE.md` keeps `<lang>.lproj` out of feature PRs. It is the only line of pt-BR so far and is not in
`shipped.txt`, so people see English until pt-BR reaches 90 %. To see it now, run Cra with `CRA_L10N_LANGUAGE=pt-BR`.

## Behaviour

- The opening plays `intro.m4a` (18 s) once, at the Mac's own volume. It fades over 2.5 s when the arrow is pressed, and
  faster on Escape or when the window closes. With Reduce Motion there is no opening, so no music, and neither sound plays.
- The smile's sound plays with the C's wink in the opening, with a small double click as the eye shuts and opens. The kick's
  plays with the first kick on each visit to "No account"; the kicks after it are silent. Both fade
  when their page is left. The opening has its own mix of the smile's, louder and with that click, as it plays with the music.
- A click on the animated C on "No account" or on "Here are the basics" plays its motion again, with its sound
  (`WelcomeReplay`). While it is moving a click does nothing. With Reduce Motion there is nothing to play.
- Escape skips to the end of the opening. Reduce Motion skips it, stops the film, stills every loop and keeps the C a C.
- The blob is a rounded rectangle all the way and ends with the system window's own corner. The window is drawn once unseen
  before the clock starts, then fades in over the blob's last picture, so its shadow and buttons don't pop in.
- It plays once per Mac, using the existing `introPlayed` setting.
- The window shrinks to fit screens under 1280 × 800.
- The name on the Cra Card is the one typed, or the Mac account's full name. It never leaves the Mac.
- Sun and moon in the theme step set the space's theme only, as in the New Space sheet, not View ▸ Appearance.
- `CRA_CLASSIC_ONBOARDING=1` brings the current onboarding back.

## Before merging

Checked: all new files and `ImportFlow.swift` type-check against the whole Cra app target, the 11 tests pass (built on their own,
without `swift test`), and the patch applies cleanly to `500c4a2`. Every page was clicked through in an earlier build of
the demo app. The theme and card pages were then replaced and tested in a real window with scripted events: the pad, + and −,
sun, moon and Auto, swatches and their pages, the slider, the dial and its texture, and typing, clearing and saving the name.
The browser page's entrance and the first steps were photographed frame by frame: the rows come in with the card, and the
button under the steps stays in place through all four.
The kick was compared with the approved web version in all 160 frames: the outlines differ only by thin slivers along their edges.
The hex field and the card's Share, Save and Copy were not pressed.

The demo app compiles the real `SpaceStyleEditor` and member card, with small stand-ins for the parts of `Theme.swift` and
Settings that need the store.

The opening was timed in a real window on a 60 Hz, 2x screen: it holds 60 frames a second while the blob grows into the
window (12 before), and mostly 58 to 59, once 48, as the real window fades in over it. The move to "No account" runs at about 50.

Not checked, because it needs Xcode and the engine:

- [ ] A full `scripts/build.sh` and a real first launch with a real import
- [ ] The rest of `scripts/test.sh`, `scripts/coverage.py` and `scripts/lint.py`. Some view code has literal sizes and opacities, so expect `design-raw-*` findings
- [ ] Onboarding scenarios. Those that drive the first launch need `CRA_CLASSIC_ONBOARDING=1` or an update
- [ ] The new strings in the languages that ship; they show in English until then

To decide:

- [ ] The current intro (`FirstLaunchIntro`, #1877) stops playing. Delete it if the welcome replaces it for good
- [ ] The privacy step's "share usage stats" row and the "open at login" row are not in the welcome. Nothing is turned on, and `askedToShare` is left alone so the sidebar card can still ask
- [ ] `CONTRIBUTING.md` asks for a discussion before a change this size

## Assets

- No Arc code, artwork, video or music is included. Timing and layout were measured on Arc 1.124.0.
- `intro.m4a` is the music supplied for Cra's opening, converted from a 24-bit WAV to AAC at 256 kbps. So are the smile's and the kick's sounds.
- Flower and lake photos: Unsplash. Van Gogh, Hokusai and Monet: The Met, public domain. The pages come from screenshots of Cra on the community site `efieli.github.io/cra-site`.
- The site icons in `sites/` are vector redrawings of third-party logos (Gmail, Calendar, Slack, Notion, GitHub, Figma, YouTube, Spotify, Drive), used to
  show those sites. The marks belong to their owners; check that you are happy to ship them. The rest in `MiniBrowser` are drawn in code.
- `source/` and the patch contain files from Cra, which is under the MIT License ([its license](licenses/Cra-MIT.txt)).

## License

[MIT](LICENSE): take it, change it, use it, the music and the sounds included. The photos, the artworks, the third-party logos and
the Cra name and mark listed above keep their own terms, and what comes from Cra keeps [Cra's MIT license](licenses/Cra-MIT.txt).
