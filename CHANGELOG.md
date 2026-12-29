# Changelog

## Unreleased

### Added

- Credits for the original [MaiDXR](https://github.com/xiaopeng12138/MaiDXR) and the people who made it, in `CREDITS.md`.
- Game notes reach the buttons and touch cells.
- Sticky hands, touch area and note haptics need XRCade API 5.
- The sign above the camera is the MaiDXR logo, cut out along its edge.
- The red lamp on the camera glows while the game has the camera on. It goes dark with **Cabinet lights**.
- The ring buttons and the arrow buttons move when a hand, here or of another player, presses them. **Buttons move when pressed** on the tab **Touch** switches it off.
- New group **Vibration** on the tab **Touch**: a strength for taps, holds, stars, breaks, touches, touch holds, the screen and the buttons.
- **Start game** and **Stop game** on the tab **Play**, with whether the game is off, starting, running or stopping. **Setup** holds the program, the camera, the card reader, the button keys, the I/O board and the advanced rows.
- **Custom resolution** on the tab **Setup** sizes the game's window, from 10% to 400% of 2160 × 1920. Off keeps the game's own size.
- **3D effect (experimental)** on the tab **Look**, off by default: one switch and one **Depth** slider. The picture is taken apart into at most five fixed layers that go back behind the glass. Not tried in a headset.

### Changed

- The settings are on the tabs **Play**, **Look**, **Touch** and **Setup**. Rows that few players need sit in groups that open when pressed.
- **Cabinet lights** is on by default. The lights are dark while the game does not run and light up when it runs. The game picture stays on. Off also covers the small lamps that stayed lit.
- The floor mat is larger and lies in front of the cabinet, so none of it is hidden.

### Fixed

- Touch and lights work whatever the game's settings `DummyTouchPanel` and `DummyLED` say, and next to a loader that emulates the ports. The game's files stay as they are.
- The floor mat shows the whole artwork. A part was cut off.
- The player camera has its real shape and size: a closed box with a raised white ring around a black lens. Most of its housing was missing, and its bracket did not reach the cabinet.
- The buttons react at the cap you see. The arrow buttons reacted 4 cm in front of it, the ring buttons about 2 cm, and beside the cap as well.

## 1.0.0

First release as a package of its own. Before, MaiDXR was a part of XRCade.

- Same cabinet, settings and saved values as in XRCade 0.1.0.
- Needs an XRCade with API version 4.
