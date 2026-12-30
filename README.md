# KeyGlow

A Mac app that controls the built-in keyboard backlight, and the per-key colours of a Kreo Hive 98 connected by cable.

It was made for a MacBook Pro 2018 (`MacBookPro15,1`) used without its own display, where macOS switches the keyboard light off after login.

| This Mac | Kreo Hive 98 |
|---|---|
| ![This Mac tab](docs/images/mac.png) | ![Kreo Hive 98 tab](docs/images/kreo.png) |

## Download

Get the DMG from [Releases](https://github.com/Hardik-Vaghani/KeyGlow/releases). It runs on Intel and Apple silicon, macOS 14 or later.

1. Open the DMG and drag KeyGlow to Applications.
2. The app is not notarized by Apple, so macOS blocks it the first time. Try to open it once, then go to System Settings > Privacy & Security and press Open Anyway.
3. Only for the Kreo: turn KeyGlow on under Privacy & Security > Input Monitoring, then quit and open KeyGlow. macOS asks for this again after every update; if the switch is On but the Kreo stays dark, remove KeyGlow from that list with the minus button and add it again.

## What it does

- Brightness from 0 to 100% in steps of 1%, in the window, the menu bar and the Touch Bar
- Brings the light back after login and after sleep, and turns it on again if macOS switches it off
- One effect while you are not typing, another while you type, switching by itself, at five speeds
- On the Mac: 10 effects while you are not typing and 10 while you type, all chosen to suit a keyboard with one light.
- On the Kreo: 15 effects while idle and 3 while typing, drawn key by key, in ten colours
- A live preview of the full keyboard for both

## Shortcuts

They work in any app.

| Keys | Action |
|---|---|
| Option + F5 / F6 | Dimmer / brighter by 1% |
| Control + Option + Command + Down / Up | Dimmer / brighter by 1% |
| Control + Option + Command + Left / Right | Dimmer / brighter by 25% |
| Control + Option + Command + I / T | Next effect, not typing / while typing |
| Control + Option + Command + Minus / Equals | Effects slower / faster |

Hold Shift too, with Left, Right, I, T, Minus or Equals, to control the Kreo instead.

## Tested on

| Mac | Status |
|---|---|
| MacBook Pro 2018 (`MacBookPro15,1`), macOS 15.8.3 | Tested on the real keyboard |
| Other Intel MacBooks | Not tested |
| Apple silicon MacBooks | Not tested |
| Macs without a backlit built-in keyboard | Shows "Keyboard backlight not found" |

The Kreo part is tested with one Kreo Hive 98 (V1) over USB.

## Privacy

KeyGlow makes no network connections and saves only its own settings. Mac effects read macOS's count of key presses, not which keys they were. The one exception is "Big keys", which checks those two keys. For the Kreo, pressed keys are kept in memory to place the light, and are never saved or sent.

## Known limits

- The Mac's keyboard has a single light, so its keys cannot be lit one by one.
- The backlight control and the Touch Bar button use interfaces Apple does not document, so a macOS update could break them.
- KeyGlow never writes the Kreo's saved light settings, key map or firmware. When it quits, the Kreo goes back to its own light.

[How it works](docs/how-it-works.md) has the details.

## Build

Needs Xcode with Swift 5.9 or later.

```bash
swift test
```

```bash
./scripts/build-dmg.sh
```

The second command creates `dist/KeyGlow.app` and `dist/KeyGlow.dmg`.

To also test the real keyboard (the light changes for about 8 seconds; quit KeyGlow first):

```bash
KEYGLOW_HARDWARE_TEST=1 swift test --filter HardwareTests
```

## Credits

Kreo Hive 98 key positions and USB protocol come from [hivectl](https://github.com/omsingh02/hivectl) by Om Singh (MIT). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). KeyGlow is not made or endorsed by Kreo or Apple.

## License

[MIT](LICENSE). The parts from hivectl keep their own MIT notice.
