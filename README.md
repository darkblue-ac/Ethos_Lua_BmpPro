# BMP Pro for FrSky ETHOS

[English](#english) | [Deutsch](#deutsch)

## English

BMP Pro is a Lua widget for FrSky ETHOS that shows an image depending on flight mode and switches, for example a different picture for each flight mode.

### Features

- Up to 20 rules, checked from top to bottom. The first rule that applies determines the image.
- Each rule can depend on flight modes and on a switch, including inverted and logic switches
- Default image if no rule applies
- Settings are stored in a file per model
- Available in English and German

FrSky ETHOS only, not compatible with OpenTX or EdgeTX.

### Installation

1. Copy `main.lua` and the folder [bitmaps](bitmaps/) to `/scripts/BmpPro/` on the SD card.
2. Copy the folder [BmpProModelle](BmpProModelle/) to `/scripts/`.
3. Copy your images to `/bitmaps/BmpPro/`.
4. Restart the radio, add the widget "BMP Pro" to a screen and open its configuration.

### Images

- **BMP** must be 16-bit RGB565 (BI_BITFIELDS, masks `F800`/`07E0`/`001F`). ETHOS does not accept other variants such as 24-bit.
- **PNG** must be RGB with 8 bits per channel, no palette.
- BMP draws faster than PNG (measured on a Tandem XE: 40 ms instead of 50 ms for a full-screen image).
- Create images in the size of the widget. As long as no image is selected, the widget shows its size in pixels.

### Good to know

- ETHOS only reports the active flight mode. A flight mode appears in the settings once it has been active.
- A rule marked with `!` uses a switch that no longer exists. It stays inactive until you select a switch again.

### Settings files

Each widget has its own file `/scripts/BmpProModelle/<model>.lua`. Further BMP Pro widgets in the same model use `<model>_2.lua` and so on. `.bak.lua` is a backup copy that is used if the file is damaged.

- Copy this folder together with your models when you make a backup. The model file does not contain the settings.
- A copied or renamed model automatically gets its own file.
- If the file is missing, the widget shows its name. If it cannot be written, the widget information shows `!`.

## Deutsch

BMP Pro ist ein Lua-Widget für FrSky ETHOS, das je nach Flugphase und Schalter ein Bild anzeigt, zum Beispiel ein eigenes Bild für jede Flugphase.

### Funktionen

- Bis zu 20 Regeln, geprüft von oben nach unten. Die erste zutreffende Regel bestimmt das Bild.
- Jede Regel kann von Flugphasen und einem Schalter abhängen, auch invertiert und mit logischen Schaltern
- Standard-Bild, wenn keine Regel zutrifft
- Einstellungen liegen in einer Datei pro Modell
- Auf Deutsch und Englisch verfügbar

Nur für FrSky ETHOS, nicht kompatibel mit OpenTX oder EdgeTX.

### Installation auf der Funke

1. Kopiere `main.lua` und den Ordner [bitmaps](bitmaps/) nach `/scripts/BmpPro/` auf der SD-Karte.
2. Kopiere den Ordner [BmpProModelle](BmpProModelle/) nach `/scripts/`.
3. Kopiere deine Bilder nach `/bitmaps/BmpPro/`.
4. Starte die Funke neu, füge das Widget „BMP Pro“ auf einem Bildschirm ein und öffne seine Konfiguration.

### Bilder

- **BMP** muss 16 Bit RGB565 sein (BI_BITFIELDS, Masken `F800`/`07E0`/`001F`). Andere Varianten wie 24 Bit nimmt ETHOS nicht an.
- **PNG** muss RGB mit 8 Bit pro Kanal sein, ohne Palette.
- BMP wird schneller gezeichnet als PNG (gemessen auf einer Tandem XE: 40 ms statt 50 ms für ein bildschirmfüllendes Bild).
- Lege Bilder in der Größe des Widgets an. Solange kein Bild gewählt ist, zeigt das Widget seine Größe in Pixeln.

### Gut zu wissen

- ETHOS meldet nur die gerade aktive Flugphase. Eine Flugphase erscheint in den Einstellungen, sobald sie einmal aktiv war.
- Eine Regel mit `!` verwendet einen Schalter, den es nicht mehr gibt. Sie bleibt inaktiv, bis du wieder einen Schalter wählst.

### Dateien mit den Einstellungen

Jedes Widget hat eine eigene Datei `/scripts/BmpProModelle/<Modell>.lua`. Weitere BMP-Pro-Widgets im selben Modell verwenden `<Modell>_2.lua` und so weiter. `.bak.lua` ist eine Sicherheitskopie, die einspringt, wenn die Datei beschädigt ist.

- Kopiere diesen Ordner bei einer Sicherung zusammen mit deinen Modellen. Die Modelldatei enthält die Einstellungen nicht.
- Ein kopiertes oder umbenanntes Modell bekommt automatisch eine eigene Datei.
- Fehlt die Datei, zeigt das Widget ihren Namen an. Lässt sie sich nicht schreiben, steht in den Widget-Informationen ein `!`.

## Development

`python3 test/bmppro_test.py` runs the widget in Lua 5.4 against a mock of the ETHOS API. It needs the Python package `lupa`.

## Author

Created by Stefan Tippl.

## License

[CC BY-NC 4.0](LICENSE) – sharing and adapting allowed with attribution, no commercial use.
