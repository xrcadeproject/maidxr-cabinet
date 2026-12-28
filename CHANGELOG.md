# Changelog

## Unreleased

### Added

- Credits for the original [MaiDXR](https://github.com/xiaopeng12138/MaiDXR) and the people who made it, in `CREDITS.md`.
- Game notes reach the buttons and touch cells.
- Sticky hands, touch area and note haptics need XRCade API 5.
- The plate above the camera shows the MaiDXR artwork.
- New group **Vibration** on the tab **Touch**: a strength for taps, holds, stars, breaks, touches, touch holds, the screen and the buttons.
- **Start game** and **Stop game** on the tab **Play**, with whether the game is off, starting, running or stopping. **Setup** holds the program, the camera, the card reader, the button keys, the I/O board and the advanced rows.
- **Custom resolution** on the tab **Setup** sizes the game's window, from 10% to 400% of 2160 × 1920. Off keeps the game's own size.

### Changed

- The settings are on the tabs **Play**, **Look**, **Touch** and **Setup**. Rows that few players need sit in groups that open when pressed.
- **Cabinet lights** is on by default. The lights are dark while the game does not run and light up when it runs. The game picture stays on. Off also covers the small lamps that stayed lit.
- The floor mat is larger and lies in front of the cabinet, so none of it is hidden.

### Fixed

- The floor mat shows the whole artwork. A part was cut off.

## 1.0.0

First release as a package of its own. Before, MaiDXR was a part of XRCade.

- Same cabinet, settings and saved values as in XRCade 0.1.0.
- Needs an XRCade with API version 4.
