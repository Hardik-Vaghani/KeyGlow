# How KeyGlow works

## How the backlight is controlled

KeyGlow sends feature reports to the HID device named "Keyboard Backlight" (usage page `0xFF00`, usage `0x0F`):

| Report | Bytes |
|---|---|
| 1, level | `01`, level as u32 (32 to 512), fade in ms as u32 |
| 3, power | `03`, 0 or 1, fade in ms as u32 |

No root access, SIP change or T2 security change is needed. This layout is not documented by Apple; it was read from the device's own report descriptor, so a macOS update could change it.

Two ways that do **not** work on this Mac, although both report success:

- `IORegistryEntrySetCFProperty` with `KeyboardBacklightBrightness` (version 1.0). The value is only stored in `HIDEventServiceProperties`; the driver's own value stays 0.
- `KeyboardBrightnessClient` in the private CoreBrightness framework. The driver's value stays 0.

Tested on macOS 15.8.3: the driver value follows each write, and the keys were seen to light up.

### One light for the whole keyboard

The device accepts a single level for the whole keyboard, so a wave that starts at the pressed key is not possible. "Ripple" flashes the whole keyboard and adds two smaller echoes instead.

### Modes taken from the Kreo Hive 98

One-light versions of the Kreo's modes (Wave, Circle, Ripple and so on) exist in `LightEffect.swift`, but most are switched off on the Mac: their point is movement between keys, which one light cannot show. `IdleEffect.onMac` and `TypingEffect.onMac` list what is offered; add a case there to bring one back. A saved effect that is switched off falls back to Breathing or Reactive. The Kreo tab keeps every mode.

- Shortcuts: [V1 manual](https://kontrol.kreo-tech.com/downloads/hive-98-v1/manual), [V2 manual](https://kontrol.kreo-tech.com/downloads/hive-98-v2/manual)
- Mode list and USB protocol, not from Kreo: [hivectl](https://github.com/omsingh02/hivectl)

## Kreo Hive 98 light effects

When the keyboard is connected, the window gets a "Kreo Hive 98" tab with its own preview, which shows the exact colours being sent (or a sample while it is not running). It starts Off, and the Kreo then runs its own light. When On, KeyGlow streams a colour for each key, about 28 frames per second:

- While idle, 15 effects named after the Kreo's modes: Wave, Clouds, Wheel, Spectrum, Breathing, Static, Stars, Flowers, Swift, Hurricane, Cartoon, Digital, Visor, Surmount, Circle. KeyGlow draws them itself from the names, so they are not exact copies.
- While typing on the Kreo: Ripple (a ring from the pressed key), Reactive (the pressed key), Stream (the key's row).
- Ten colours, five speeds, light Off / 25 / 50 / 75 / 100%.
- Control+Option+Command+Shift with I, T, Left / Right, Minus / Equals does for the Kreo what the same shortcut without Shift does for the Mac.

It needs the Input Monitoring permission, because the light channel shares a USB interface with the keys, and because the ring has to know which key was pressed. Pressed keys are kept in memory for the light only; they are never saved or sent. The app has an ad-hoc signature, so macOS asks for this permission again after every new build.

Only the live-frame commands (`12`, `13`) are sent. KeyGlow has no code to write the Kreo's saved light settings, key map or firmware. Tested on the real keyboard: it accepted the frames, and its saved profiles read back unchanged. Key positions, light numbers and the packet layout come from [hivectl](https://github.com/omsingh02/hivectl) (MIT, Copyright (c) 2026 Om Singh).

## Background work

KeyGlow tells macOS not to nap it while it is in the background (`beginActivity`). Without that, the real light froze for up to 3.8 seconds at a time as soon as another app was in front, while the effect looked fine in KeyGlow's own window. The Mac can still go to sleep by itself.

## Icon

`scripts/keyglow-icon.svg` is the design, `scripts/icon.iconset` holds the PNG sizes. After changing the PNGs:

```bash
iconutil -c icns scripts/icon.iconset -o scripts/KeyGlow.icns
```
