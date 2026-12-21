# BMP Pro for FrSky ETHOS

BMP Pro is a Lua widget for FrSky ETHOS that displays different bitmap images based on configurable rules. It is designed for radio setups where you want to show specific images depending on flight mode, switch position, or other rule-based conditions.

## What it does

The widget evaluates a list of rules from top to bottom. The first rule whose conditions are met determines which bitmap is shown. If none of the rules match, a fallback/default image is displayed.

## Features

- Rule-based bitmap selection
- Supports flight mode conditions
- Supports switch-based activation, including inversion and logical combinations
- Fallback image support
- Up to 20 rules, settings stored in a file per model
- Available in German and English

## Compatibility

- FrSky ETHOS only
- Not compatible with OpenTX or EdgeTX

## Installation

1. Copy the widget file to:
   - `/scripts/BmpPro/main.lua`
2. Copy the button mask images from the repository's [bitmaps](bitmaps/) folder to:
   - `/scripts/BmpPro/bitmaps/`
3. Copy the folder [BmpProModelle](BmpProModelle/) to:
   - `/scripts/BmpProModelle/`
4. Place your own bitmap files in:
   - `/bitmaps/BmpPro/`
5. Add the widget in ETHOS and configure your rules.

## Image format

- **BMP must be 16-bit RGB565** (BI_BITFIELDS, masks `F800`/`07E0`/`001F`). Other BMP variants such as 24-bit are not accepted by ETHOS.
- **PNG**: RGB, 8 bits per channel, no palette.
- BMP draws faster than PNG (measured on a Tandem XE: 40 ms vs. 50 ms for a full-screen image).
- Create images in the size the widget draws them. As long as no image is selected, the widget shows its size in pixels. A loaded image takes its full pixel count in memory, even when drawn smaller.

## Configuration

Each rule can be configured with:

- A bitmap image
- One or more flight modes
- An activation condition based on a switch

Rules are checked from top to bottom, and the first match wins.

Note: ETHOS only reports the currently active flight mode to the widget. To make all available flight modes appear in the configuration list, you must activate each flight mode once on the radio before opening the widget configuration.

## Where the settings are stored

Since version 1.1.0 the settings are stored in a file on the SD card, one per widget:

- `/scripts/BmpProModelle/<model>.lua`
- further BMP Pro widgets in the same model: `<model>_2.lua`, `<model>_3.lua`, ...
- `.bak.lua` is a second copy that is used if the file itself is damaged

The ETHOS widget storage, which only holds around 210 characters, now contains just the file name. Long image names and many rules are no longer a problem.

- **Backup:** copy `/scripts/BmpProModelle/` together with your models. The model file alone does not contain the settings. If the file is missing, the widget shows its name.
- **Copied or renamed models** get their own file automatically. Files of deleted or renamed models remain and can be deleted by hand.
- **Not writable:** if the file cannot be written, the widget information shows `!` and the settings go into the widget storage as before, with its size limit and at most 10 rules.
- A rule marked with `!` in its header has a stored switch that no longer exists. It stays inactive until you select the switch again.

### Updating from 1.0.x

Replace `/scripts/BmpPro/`. Each model's settings are moved to a file the first time the model is loaded. Version 1.0.x cannot read the new format, so back up your models first if you might want to go back.

## Repository

- GitHub: https://github.com/darkblue-ac/Ethos_Lua_BmpPro

## Development

`python3 test/bmppro_test.py` runs the widget in Lua 5.4 against a mock of the ETHOS API. It needs the Python package `lupa`.

## Author

Created by Stefan Tippl.

## License

[CC BY-NC 4.0](LICENSE) – sharing and adapting allowed with attribution, no commercial use.
