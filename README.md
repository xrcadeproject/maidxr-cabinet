# MaiDXR cabinet for XRCade

![MaiDXR cabinet](thumbnail.png)

A cabinet for two players for [XRCade](https://github.com/xrcadeproject/xrcade): two round screens with 34 touch areas and eight buttons each, their lights, a light box on top, a camera and card readers. The game is not included and runs as its own Windows program.

Based on [MaiDXR](https://github.com/xiaopeng12138/MaiDXR) by [xiaopeng12138](https://github.com/xiaopeng12138) and contributors, see [Credits](#credits).

## Install

1. Open XRCade and go to **Cabinets > Add from GitHub**.
2. Paste `https://github.com/xrcadeproject/maidxr-cabinet` and confirm.
3. Open the page **MaiDXR** on the settings panel. Press **Choose game…** and pick your game.

XRCade comes with this cabinet, so you need this only when you removed it. Under its id, XRCade takes the cabinet only from this repository. A `washer.xrcade` from another place is refused.

## Settings

| Tab | What is there |
|---|---|
| Play | **Start game** and **Stop game**, with whether the game is off, starting, running or stopping. Buttons that hold a key of the game: 1 to 4, Enter, select, Test, Service and Coin. The operator buttons can also go over the USB I/O board |
| Look | Picture, screen layout, the 3D effect and its depth, cabinet lights (on by default; dark while the game does not run), button brightness and body and screen brightness. Groups: fit of the play field, idle screen, reflections (Screen) |
| Touch | Height of the touch areas above the glass, whether hands stop at the cabinet and whether buttons move when pressed. Group: the vibration strength of the screen, the buttons, taps, holds, stars, breaks, touches and touch holds (Vibration) |
| Setup | Program, start file, custom resolution and camera. Groups: card file and card key (Card reader); all keys (Button keys); **Send operator buttons by**, **I/O board program**, **Emulate the I/O board** (I/O board); English number format, capture frame limit, serial port speed (Advanced) |

**3D effect (experimental)** is on the tab **Look**, off by default: one switch and one **Depth** slider (30 cm, 5 to 60 cm in steps of 5). The picture is taken apart into at most five fixed layers that go back behind the glass, the background farthest. It has not been tried in a headset.

**Screen layout** decides who sees what. *Mirrored* shows the whole window on both screens. *Split* shows the left half to player 1 and the right half to player 2. *Automatic* picks one by the shape of the window.

For two players, set up the game itself for two players and open its window twice as wide as for one, for example 1080 x 960 instead of 540 x 960. In a tall window the two pictures are cut off.

The values are saved in the section `washer` of XRCade's settings file.

## Serial ports

XRCade answers the game's ports inside the game. The PC needs no COM port and no driver.

| Port in the game | Device | Legacy COM port |
|---|---|---|
| `COM3` | Touch panel, player 1 | `COM5` |
| `COM4` | Touch panel, player 2 | `COM6` |
| `COM21` | Lights, player 1 | `COM51` |
| `COM23` | Lights, player 2 | `COM53` |

You can leave the game and its loader as they are. When the game starts after XRCade, it reads `DummyTouchPanel` and `DummyLED` as 0 whatever its file says, and XRCade gets the ports before a loader that emulates touch or lights. The files are not changed. While XRCade runs, the mouse is no touch panel. A game that was already running keeps what it started with: restart it. The legacy ports are only for a pair of virtual COM ports in place of the hook.

The light box on top is white. It follows the game when the game's profile names the function for it, with two LEDs, see [game-state.md](https://github.com/xrcadeproject/xrcade/blob/main/docs/game-state.md).

## Several players

- **At one cabinet:** players in the same XRCade room can stand at both sides while one PC runs the game.
- **At two cabinets (in-store connect):** two PCs with a game each play together as in one store. In the test menu, set the machine group to ON on both and make exactly one of them the standard machine. Start that one first.

Both are described in [playing-together.md](https://github.com/xrcadeproject/xrcade/blob/main/docs/playing-together.md).

## Develop

The repository is the folder `mods/washer` of an XRCade checkout. `get-cabinets.ps1` clones it there, together with the other cabinet:

```
git clone https://github.com/xrcadeproject/xrcade
cd xrcade
./tools/get-cabinets.ps1 -Source
dotnet build
godot --headless --xr-mode off --path . --import
```

Start XRCade from the Godot editor. The cabinet is in the list at once, and it is used in place of an installed one.

| Folder | What is there |
|---|---|
| `washer_cab.tscn` | The cabinet |
| `scripts` | `touch_*` touch panels, `light_*` and `button_lights` light boards, `glow` and `top_light` lights of the body, `button_motion` the caps that move, `screens`, `settings`, `visitors` players on other PCs |
| `materials`, `meshes`, `textures` | Look of the cabinet |
| `source`, `tools` | Blender source and the scripts that make the meshes. Not in the package |
| `tests` | Tests. Not in the package |

Everything is GDScript. What GDScript cannot do comes from XRCade's [API](https://github.com/xrcadeproject/xrcade/blob/main/docs/api.md). If something is missing there, add it to XRCade for all cabinets.

The tests need no game and no headset:

```
godot --headless --xr-mode off --path . --script res://mods/washer/tests/serial_test.gd
godot --headless --xr-mode off --path . --script res://mods/washer/tests/camera_light_test.gd
godot --headless --xr-mode off --path . --script res://mods/washer/tests/button_motion_test.gd
```

After a change of the look, make a new picture for the menus:

```
godot --xr-mode off --path . --script tools/render-thumbnails.gd -- --scene=res://mods/washer/washer_cab.tscn --out=mods/washer/thumbnail.png
```

## Release

The rules for commits and version numbers are in [CONTRIBUTING.md](CONTRIBUTING.md).

Every push to `dev` makes a preview, for players who chose the preview channel. When the preview is good, `dev` is merged into `main`. For a release:

1. Describe the changes below `## Unreleased` in `CHANGELOG.md`. Raise `min_api` in `manifest.json` when the cabinet uses something newer.
2. On GitHub, open **Actions**, **Release**, **Run workflow**, keep the branch `main`, choose **release** and type the version, such as `1.0.1`.

The workflow sets the version, makes the package and the release. Players get it as an update.

## Credits

The model and artwork come from the original [MaiDXR](https://github.com/xiaopeng12138/MaiDXR) (MIT). Logo and designs by [V17AMax](https://github.com/V17AMax). What was used and everybody who contributed: [CREDITS.md](CREDITS.md).

## License

[GPL-3.0](LICENSE). The parts from the original MaiDXR stay under the MIT License, see [CREDITS.md](CREDITS.md).
