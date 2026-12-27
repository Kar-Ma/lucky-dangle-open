# Lucky Dangle 🧿

**A lucky charm that hangs from the top of your screen.** It sways on a
physically simulated cord while you work, stays out of every click until you
reach for it, and does a small ritual when you tug it. Mac and Windows.

![Lucky Dangle hanging from the top of a Mac screen](site/public/press/lucky-dangle.gif)

This is the full source of a product I conceived, designed, built, shipped,
sold and support on my own: the Mac app, the Windows app, the website and
store, the release pipeline and the delivery backend.

- **Just want the app?** Buy it at [luckydangle.app](https://luckydangle.app)
  or on the Mac App Store. One click, signed, self-updating.
- **Want the mechanism?** Take it. The code is MIT. Jump to
  [Take just the part you need](#take-just-the-part-you-need).
- **Here to see how I work?** Read on. This README is the technical case
  study; the design case study is on [my portfolio](https://karthikmahadevan.com).

## At a glance

| | |
|---|---|
| First commit | August 1, 2026 |
| Store open | August 8 (day 7) |
| Public launch, Mac 1.0 | August 12 (day 11) |
| Windows 1.0.0 | August 26 (port started August 15) |
| Mac App Store | live September 23 |
| Releases so far | 11 Mac versions and 6 public Windows versions, up to Mac 1.8 / Windows 1.3.0 |
| Charms | 15, including a photo print and a locket for your own pictures, plus any emoji |
| Team | one person, working with AI coding agents |
| Platforms | macOS 14+ (Swift, SwiftUI, AppKit), Windows 10/11 (Tauri v2, Rust + JS), web (Astro) |

## Take just the part you need

The repo is one product, but each part is written up so it can be lifted on
its own. Every folder below has a README that says what it depends on and
exactly what to copy.

| You want | Go to | Depends on |
|---|---|---|
| **The rope physics** (Verlet cord you can grab, flick and hang things from) | [`site/src/lib/rope.mjs`](site/src/lib/rope.mjs) (JS, 280 lines, no DOM, no npm) or [`Sources/LuckyDangle/RopeModel.swift`](Sources/LuckyDangle/RopeModel.swift) | Almost nothing. [How to lift it](docs/ARCHITECTURE.md#lifting-the-rope) |
| **A transparent, always-on-top, click-through overlay window on macOS** | [`Sources/`](Sources/README.md) (`AppDelegate.swift`, `HangDisplay.swift`) | AppKit only |
| **The same overlay on Windows** | [`windows/`](windows/README.md) (`src-tauri/src/lib.rs`, `hang.rs`) | Tauri v2 |
| **A charm catalog drawn once, used by web and desktop** | [`site/src/lib/charms.mjs`](site/src/lib/charms.mjs) | Shared by `site/` and `windows/` |
| **Offline signed tokens** (Ed25519, issued in Node, verified in Swift and Rust) | [`Sources/LicensingCore/`](Sources/LicensingCore), `windows/src-tauri/src/stamp.rs`, `site/server/licensing.mjs` | CryptoKit / ed25519-dalek |
| **Stripe checkout → ledger → welcome email → personalised download page** | [`site/api/`](site/api), [`site/server/`](site/server), [`site/sql/`](site/sql) | Vercel functions, Postgres, Resend. [How it works](docs/SELLING.md) |
| **Company orders**: seats, invite dashboard, magic-link admin | `site/server/enterprise-service.mjs`, `site/src/pages/enterprise/kmbv/` | Same backend |
| **Gifting** | `site/server/gifts.mjs`, `site/src/pages/gift/` | Same backend |
| **A release pipeline for an SPM Mac app without an Xcode project** (sign, notarise, DMG, Sparkle, Mac App Store) | [`scripts/`](scripts/README.md) | Your own Apple certificates |
| **Signed Windows builds from GitHub Actions** (Azure Artifact Signing + Tauri updater) | [`.github/workflows/windows-build.yml`](.github/workflows/windows-build.yml) | Your own Azure account |

Deeper reading:
[Architecture](docs/ARCHITECTURE.md) ·
[Shipping](docs/SHIPPING.md) ·
[Selling and delivery](docs/SELLING.md) ·
[Working with AI agents](docs/WORKING-WITH-AGENTS.md)

## The case study

### 1. Idea

In many homes a charm hangs at the door: a nazar, a string of lemon and
chillies, a bell. They hang at thresholds. The top edge of a screen is the
threshold of modern work, so that is where this one hangs.

The cord came first. My portfolio site has a pull-cord that switches the
theme, and people kept playing with it. I ported that rope to the desktop
and hung a nazar from it on day one. The goal I wrote down was "virality
and craft, not revenue": the demo GIF is the product.

### 2. Design

The rules that shaped it:

- **It must never be in the way.** The window ignores every click until the
  pointer is actually near the charm.
- **The feel of the cord is the product.** Fixed 120 Hz physics, tuned by
  hand, and then left alone. Every later feature had to work around it.
- **Each charm earns its place.** Each has an origin, a short lore line and
  one ritual: the bell rings, the daruma gets an eye, the garland dries over
  seven days and wants replacing.
- **Painted, not flat.** The charms should look like objects someone
  made by hand, not icons.

Getting there took longer than the code, and none of it was one prompt.
The first charms were drawn in SwiftUI code, generated with AI and steered
one prompt at a time. The drishti bommai, a South Indian scare-face that
wards off the evil eye, took thirteen rounds: a comical first draft, then
horns, tusks, a moustache, a headband, sharper paint. Each round was a
specific note on the one before.

<p>
  <img src="docs/images/drishti-evolution.gif" height="340" alt="Thirteen iterations of the drishti bommai charm, each prompted from the last">
  &nbsp;&nbsp;
  <img src="Sources/LuckyDangle/Resources/drishti-bommai-master.png" height="340" alt="The final painted drishti bommai used in the app">
</p>

*Left: thirteen rounds of incremental prompting. Right: the painted charm that ships.*

It kept improving and kept looking like vector art. So I changed medium. The
final charms are painted masters made with image models, by the same
method. Each one starts from a written spec and good reference
images, and goes through many rounds of prompting until it is right: this
one has lost the wobble that hand-painted stripes have, on that one the
dark dots on the lemon read as rot. Every prompt, input and
processing step is logged so a result can be reproduced or traced back.

A master that passes is then measured for where the cord attaches, keyed to
transparency, and split into layers so code can move the parts: a waving
paw, a locket lid, a bell, a garland that dries out over seven days. The
ring of the bell is generated too, with ElevenLabs.

### 3. Build

Three codebases, two physics implementations, one catalog.

- **Mac** is Swift, SwiftUI and AppKit, built with Swift Package Manager
  and shell scripts. There is no Xcode project.
- **Windows** is Tauri v2. I chose it by asking one question: how many
  times must each new charm be drawn? With Tauri the answer is once, because
  the Windows app imports the website's own rope and catalog modules. Rust
  owns the window, cursor polling, tray, hotkeys and updates; JavaScript
  draws.
- **The website** is Astro. Its hero is the real rope and the real charms,
  not a video.

Some of the problems worth reading about:

- **Battery.** Idle wind forced a redraw every frame, at 26–30% of a core.
  Keeping the 120 Hz physics but redrawing every fifth frame while motion is
  sub-pixel brought it to about 9%, and a fully retracted charm parks.
- **Untouchable at 150% scaling.** On Windows, Tauri and the webview
  disagreed about the scale factor (1.25 against 1.5), so the charm could
  not be grabbed. The fix was a contract: physical pixels cross the bridge,
  and the page divides by its own `devicePixelRatio`.
- **A wrong diagnosis.** Windows startup crashes were blamed on a missing
  WebView2 runtime until a customer's screenshot disproved it. I shipped a
  panic hook that writes a crash log; the first log showed that an already
  taken global hotkey was fatal. The fix shipped the next day.

### 4. Distribution

Three channels: a notarised DMG with Sparkle updates, the Mac App Store,
and a signed Windows installer with its own updater. One script,
`scripts/ship.sh <version>`, runs the pre-flight and builds, signs,
notarises and uploads all of them. A short list is left for hands: release
notes, a clean-machine test, the App Store Connect submission, and the
push. [Shipping](docs/SHIPPING.md) has the detail.

Most of that pipeline exists because something went wrong first:

- **The same crash shipped twice in one evening.** SwiftPM's
  `Bundle.module` quietly falls back to an absolute build path that exists
  only on the machine that built it. 0.9 crashed at launch on the first Mac
  that was not mine. 0.9.1 had the same trap inside a vendored library and
  crashed on opening Settings. Both were pulled before launch. Simulating a
  clean machine is now part of every release.
- **A stale binary, packaged silently.** A toolchain update moved the
  build output folder and the scripts packaged an old binary. They now ask
  the compiler where the output is.
- **Antivirus false positives.** I do not own a Windows PC, so a GitHub
  runner runs Defender for me. The early "clean" results were worthless:
  the runner excludes the very drives it scanned. An EICAR control file
  exposed that. Later, a paying customer was blocked by McAfee although the
  installer scored 0/70 on VirusTotal. The detection name contained the
  installer's own hash: reputation, not malware. A clean scan does not
  predict what happens at download time.
- **Never release to one Mac channel alone.** A pre-push hook refuses to
  publish a new version in the update feed unless the same version has been
  delivered to the Mac App Store.

### 5. Revenue

I sell it direct through Stripe (as merchant of record, so tax is
handled) at "lucky prices": $7.77, or $11.11 for Extra Lucky, which is the
same app and a little more support. India pays ₹201 or ₹501 through
separate INR links so UPI works. The Mac App Store version is $11.00.

**There is no activation and no DRM.** I built it: offline signed
licences, seats, recovery. It passed its checklist, and I parked it the next
day. A blocked pirate copy mostly becomes a lost screen, not a sale. The
charm always hangs. The signing work became something friendlier: an
optional "Make it yours" stamp that writes your name inside your copy.

What happens after someone pays, the company order flow and gifting are in
[Selling and delivery](docs/SELLING.md).

#### The numbers

![Successful payments per week, August to December 2026](docs/images/weekly-sales.svg)

Direct sales through Stripe, launch to December 27, 2026. Mac App Store
sales are separate and not included.

| | |
|---|---|
| Successful payments | 1,912 |
| Gross, by currency (before fees and tax) | ₹377,956 · $2,064 · €510 · £122 |
| Share of payments from India | 84% |
| Refunds | 17, including video-discount paybacks |
| Largest single order | 101 seats, to a company |
| Sales on launch evening | 0 |
| Sales the next day, after one Instagram Reel | 15 |

#### What drove it

Reels. The first evening brought visitors and no sales. The next day I
posted a Reel and sold 15.

Then other people started posting. Two things helped. The product is easy
to film: a charm swinging on a desktop is a complete video in five seconds,
and people like showing off their setup. And I gave them a reason, a
**video discount**: post a video of your Lucky Dangle, and at 2,000 views I
refund half the price, at 20,000 all of it. It cost me a handful of refunds.

The peak in the chart lines up with creators' Reels going viral. The week
of September 7 alone brought 542 payments, more than a quarter of the total.

#### What it did not do

It did not last. 88% of all payments came in the first six weeks; the last
eight weeks brought 48. New charms, the Mac App Store, a winter collection
and gifting did not bring a second wave.

So this was one hype cycle, earned by a product that films well and a
programme that rewarded filming it. The open problem, and the one I find
most interesting, is making that cycle repeatable: a reason to post again
that does not depend on the novelty of the first time.

### 6. Support

Support is one inbox. A scheduled agent reads it every morning, works out
which threads need an answer, checks them against the docs and the current
release, and drafts replies. It cannot send or refund. I approve, decline
or change each one, and a refund needs its own approval.

Two things showed up that I had not planned for. Copycat listings appeared
on two app stores within three weeks, one with a subtitle close to my
site's copy; commit history and a web archive capture gave me the timeline
for the disputes. And with no Windows machine, customers are my hardware
testers, which is why the crash log exists.

### 7. How I worked

I built this with AI coding agents (Claude Code and Codex) doing most of
the typing, and I spent my time on direction, taste and verification. What
made that work is in [Working with AI agents](docs/WORKING-WITH-AGENTS.md):
a small set of documents every agent reads first, a rule that nothing is
"done" until it has been checked the way a user would meet it, and scripts
that refuse to proceed rather than trust anyone's memory, mine included.

## Build it

```sh
swift run                      # the Mac app (macOS 14+, Xcode command line tools)
npm install --prefix site && npm run dev --prefix site     # the website, port 4321
npm test --prefix site         # physics, catalog and backend tests
```

Windows: see [`windows/README.md`](windows/README.md).

If you fork this to ship your own app, replace the update feed URLs, the
embedded public keys and the Stripe links first, or your build will follow
my updates and your site will sell through my checkout. The list is in
[Architecture](docs/ARCHITECTURE.md#if-you-fork).

## About this repository

This is a curated, generated copy of my private working repository, which
is where development and releases happen. It leaves out private notes,
customer details, art studies and shipped binaries. History here starts
fresh, and updates arrive as snapshots. Issues are welcome; I may not be
able to take pull requests directly.

## Licence

- **Code:** [MIT](LICENSE).
- **Artwork, sounds, and the name "Lucky Dangle":** all rights reserved.
  They are here so the project builds and runs. Build your own dangles with
  your own art and your own name. Details in [LICENSE-ART.md](LICENSE-ART.md).

Made by [Karthik Mahadevan](https://karthikmahadevan.com).
