# Super Spaceguy Shooter

> A political allegory wrapped in a love letter to 90s gaming, written entirely in QB64-PE (QBasic)

[![Build Linux](https://img.shields.io/github/actions/workflow/status/theraccoonbear/Super-Spaceguy-Shooter/build.yml?branch=master&label=Linux)](https://github.com/theraccoonbear/Super-Spaceguy-Shooter/actions/workflows/build.yml)
[![Build macOS](https://img.shields.io/github/actions/workflow/status/theraccoonbear/Super-Spaceguy-Shooter/build.yml?branch=master&label=macOS)](https://github.com/theraccoonbear/Super-Spaceguy-Shooter/actions/workflows/build.yml)
[![Build Windows](https://img.shields.io/github/actions/workflow/status/theraccoonbear/Super-Spaceguy-Shooter/build.yml?branch=master&label=Windows)](https://github.com/theraccoonbear/Super-Spaceguy-Shooter/actions/workflows/build.yml)

Built with [QB64-PE](https://github.com/QB64-Phoenix-Edition/QB64pe).

**[Play in your browser](https://theraccoonbear.github.io/Super-Spaceguy-Shooter/)**: the latest `master`, built with [QBooster](https://github.com/theraccoonbear/QBooster). Keyboard or gamepad. Dev flags go in the URL, e.g. `?args=--scene+playing4`.

---

## What it is

Super Spaceguy Shooter is a cinematic space shooter with a full narrative arc: intro crawl, cutscenes, six combat/asteroid stages (three with boss fights), and an outro sequence. The player flies a ship on a forward rail with free Y/Z movement; velocity-driven bank and pitch sell the illusion of full 3D maneuvering. Enemy waves are shot down while a story unfolds around them.

It runs natively on Linux, macOS, and Windows as a single compiled binary with no runtime dependencies. Network telemetry and leaderboards are optional and off by default unless configured; see [Telemetry and leaderboards](server/README.md).

## Current state

- Full intro-to-credits scene sequence: crawl → cutscene → title → six stages → outro, driven by a data-defined [scene sequencer](src/sys/README-sequence.md)
- Combat with projectiles, collision, hit effects, and wave-based enemy spawning, plus three boss fights
- Parallax starfield backdrop, with true 3D-modeled ships, asteroids, and pickups (planets are 2D sprites)
- Fully procedural audio: music, sound effects, and synthesized speech, with no audio files
- Persistent settings (music/SFX/speech/narration volumes, fullscreen, telemetry consent, player callsign, key and gamepad bindings)
- Optional anonymous gameplay and system telemetry (OS, screen, frame rate; no personal info) and an online leaderboard (opt-in, disabled unless a backend is configured)
- Cross-platform CI/CD building, testing, and releasing on all three platforms

## Download and run

Each [release](https://github.com/theraccoonbear/Super-Spaceguy-Shooter/releases) has three binaries: `sss-linux`, `sss-macos` and `sss-windows.exe`. Download the one for your system. On Linux and macOS make it executable first:

```bash
chmod +x sss-linux    # or sss-macos
./sss-linux
```

- **Linux:** glibc 2.34 or newer (Ubuntu 22.04, Debian 12, RHEL/Rocky/Alma 9, Fedora 35+), plus OpenGL, X11 and libcurl.
- **macOS:** macOS 12 (Monterey) or newer on Apple Silicon. macOS quarantines downloads: run `xattr -d com.apple.quarantine sss-macos`, or right-click the file in Finder, choose **Open**, and confirm.
- **Windows:** Windows 10 or newer (64-bit).

The full requirements and the library install commands are in [docs/install.md](docs/install.md). Settings are saved in a per-user folder (`~/.config/sss` on Linux, `%APPDATA%\sss` on Windows, `~/Library/Application Support/sss` on macOS).

## Controls

Open the pause dialog (ESC / Start) and press **C**, or pick CONTROLS in the title screen's command console, to see every binding in game. The essentials:

| Key | Gamepad | Action |
|---|---|---|
| Arrow keys / WASD | Left stick | Move ship |
| Space (hold) | A or B | Fire |
| ESC | Start | Pause; ESC on the title opens the command console |
| E / Q | X / Y | Evasive roll / nova pulse, once bought at the dock |
| F11 | none | Toggle fullscreen |

Every key and button, remapping and the dock controls are in [docs/controls.md](docs/controls.md).

The first New Game on a fresh install starts a short tutorial (the Orientation Unit walks you through flying, shooting, incoming fire, the HUD bars and pickups; nothing is recorded and you cannot fail). Skip a line with ENTER, a lesson with N, or hold ENTER for 2 seconds to leave. TUTORIAL in the command console replays it.


## Building from source

You need a container engine (Podman or Docker) for the usual route, which needs no QB64-PE install:

```bash
# from the repo root
tools/dev build           # builds builds/sss and runs the --version smoke test
tools/dev run --scene title   # play it, with display, audio and pads passed through
```

The binary lands in `builds/sss` (`builds/sss.exe` on Windows). To build natively instead, put [QB64-PE](https://github.com/QB64-Phoenix-Edition/QB64pe) on your `PATH` as `qb64pe` and run `tools/buildqb sss.bas`, then `builds/sss --version` as the smoke test. Nothing else is needed: the build and the tests need no Node, npm or Python. See [docs/building.md](docs/building.md) for what the script does and release builds, and [docs/container.md](docs/container.md) for the container workflow.

## Documentation

| Topic | Where |
|---|---|
| Install requirements for each OS | [docs/install.md](docs/install.md) |
| Build details and release builds | [docs/building.md](docs/building.md) |
| Container workflow (`tools/dev`), tab completion, recording video | [docs/container.md](docs/container.md) |
| Command-line options, scenes, scripted playtests | [docs/cli.md](docs/cli.md) |
| Running and writing tests, render goldens, playthrough | [docs/testing.md](docs/testing.md) |
| Controls, remapping, menus | [docs/controls.md](docs/controls.md) |
| Credits, upgrades, fuel and shields | [docs/upgrades-and-economy.md](docs/upgrades-and-economy.md) |
| Config files in `assets/config/` | [docs/config-files.md](docs/config-files.md) |
| Matte-painting effects on the title, emperor card and dock | [docs/backdrops.md](docs/backdrops.md) |
| How the engine works (overview) | [docs/internals.md](docs/internals.md) |
| Telemetry, leaderboard and deploying the backend | [server/README.md](server/README.md) |
| 3D engine | [src/engine3d.md](src/engine3d.md) |
| Scene sequencer | [src/sys/README-sequence.md](src/sys/README-sequence.md) |
| Speech synthesizer | [src/sys/README-speech.md](src/sys/README-speech.md) |
| HTTP client | [src/sys/README-http.md](src/sys/README-http.md) |
| Telemetry events | [src/sys/README-telemetry.md](src/sys/README-telemetry.md) |
| Codebase map, vocabulary and invariants | [CONTEXT.md](CONTEXT.md) |
| Design notes and decisions | [docs/DESIGN.md](docs/DESIGN.md), [docs/adr/](docs/adr/) |
| Contributor practices | [CLAUDE.md](CLAUDE.md) |

---

## Asset credits

| Asset | Author | License |
|---|---|---|
| Planet imagery | [Voidweaver.space](https://voidweaver.space) | CC0, public domain |
| Title and emperor art | OpenAI / ChatGPT (modified in GIMP by theraccoonbear) | See [OpenAI usage policy](https://openai.com/policies/usage-policies) |
| CMU Pronouncing Dictionary | Carnegie Mellon University | © 1993–2015 CMU, all rights reserved |
| QB64 Phoenix Edition | QB64 Team / QB64-PE Team | MIT |

---

## License

**Source code:** GNU General Public License v3.0. See [`LICENSE`](LICENSE).
You are free to use, modify, and redistribute this code, but any derivative work must also be released under the GPL v3. This license explicitly prevents the code from being incorporated into proprietary closed-source products.

**Original assets** (art, writing, and audio not listed above): [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Share-alike: derivatives must use the same license.

**Third-party assets** retain their own licenses as noted in the table above.
