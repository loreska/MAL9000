# MAL 9000 - Monitoring Active Leavening

[Italiano](README.it.md) · [English PDF manual](docs/MAL9000_Manual_EN.pdf) · [Manuale PDF italiano](docs/Manuale_MAL9000_IT.pdf)

A Wi-Fi sourdough starter height monitor using **ESP32-C3 + VL53L0X**. Firmware **5.8.1** includes a dark MAL 9000 dashboard, a softly pulsing red eye, Telegram notifications, LittleFS history and diagnostic export.

In Italian, MAL stands for **Misura Altezza Lievito**. In English, **Monitoring Active Leavening**.

## Start here

- [Try the English interactive preview](demo/MAL9000-EN.html) by downloading the repository and opening the HTML file locally. Its data and commands are simulated.
- [Italian interactive preview](demo/MAL9000-IT.html).
- Choose one firmware folder: `firmware/MAL9000_EN/` for English or `firmware/MAL9000/` for Italian.
- Copy `secrets.example.h` to `secrets.h` **inside the selected firmware folder**, enter your credentials locally, verify in Arduino IDE and upload.
- To find the device on Windows, run `apps/windows/Launch_MAL9000.cmd`, choose the local network and click **SEARCH NETWORK**. Italian users can run `Avvia_MAL9000.cmd`.

![MAL 9000 Windows launcher - simulated data](docs/launcher-en.png)

## Hardware

| ESP32-C3 | VL53L0X breakout |
|---|---|
| 3V3 | VIN / supply input compatible with 3.3 V |
| GND | GND |
| GPIO4 | SDA |
| GPIO5 | SCL |

Use a breakout compatible with 3.3 V power and I2C logic. The wiring reference is the Adafruit breakout; other boards need their own pinout checked. Disconnect USB while wiring. GPIO numbers are signal names, not header positions. The firmware uses one sensor at `0x29`. See the [Adafruit pinout](https://learn.adafruit.com/adafruit-vl53l0x-micro-lidar-distance-sensor-breakout/pinouts).

Mount the sensor rigidly above the jar, aimed downward with a clear optical path. Calibrate with the empty jar in its final position. Height is the empty-jar distance minus the measured surface distance. Keep the geometry fixed throughout the session. Construction details and diagrams are in the PDFs.

## Build and configuration

1. Use Arduino IDE with **esp32 by Espressif, core 3.x**, plus **Adafruit VL53L0X** and requested dependencies.
2. Open **only one** firmware variant, keeping its `.ino` in the matching folder.
3. Configure `WIFI_SSID`, `WIFI_PASS`, `BOT_TOKEN` and `CHAT_ID` in the local `secrets.h`, with double quotes around all four values.
4. Select the matching ESP32-C3 board and port. The reference target is **ESP32C3 Dev Module**. Enable **USB CDC On Boot** for native USB; retain the working configuration for USB-UART boards. [Espressif USB CDC guide](https://docs.espressif.com/projects/arduino-esp32/en/latest/tutorials/cdc_dfu_flash.html)
5. Run **Verify**, check application partition space, then upload and reset. The serial monitor at **115200 baud** prints the dashboard IP after Wi-Fi connects.

Compilation deliberately fails if `secrets.h` is missing. Placeholder values use the `CHANGE_ME_` prefix. Both languages preserve the same API field names and storage format. Language is selected by the uploaded firmware, rather than a runtime language switch.

### New device versus update

For a new device, choose a partition scheme with a filesystem area. If LittleFS needs initialization, the separate `tools/PreparaLittleFS/PreparaLittleFS.ino` tool requires explicit source-code opt-in and a serial confirmation. It is for a **new board with no data to retain**. Read the manual before running it.

For an update, first export diagnostics or `/storico` and `/stato`, and stop a completed session. Keep **exactly the existing partition scheme** and **Erase All Flash Before Sketch Upload = Disabled**. Upload only the monitor firmware. If the application does not fit, retain the partition layout and review the firmware before uploading.

The monitor mounts LittleFS with `begin(false)`. Existing v1, v56 and v57 formats are retained; v58 adds its own signed state. JSON exports are for inspection and cannot be reimported through the monitor interface.

## Windows device finder

The launcher has Italian and English interfaces and uses built-in Windows PowerShell 5.1 / .NET components. It asks for no credentials and stores no device history. It reads `/stato` on HTTP port 80 and validates the monitor's JSON before listing a device.

It checks private IPv4 addresses on the selected network, at most a /24 segment. On larger networks it checks only the /24 segment near the PC and says so. It supports the existing 5.7/5.8 firmware as well as MAL 9000 5.8.1, so a firmware update is not needed just to discover the device.

If nothing is found, check the selected network, device power, VPN and guest Wi-Fi isolation. Use the router or serial monitor when the device is on another segment. See `apps/windows/README_EN.txt` for launch restrictions and troubleshooting.

## Telegram and daily use

Create a dedicated bot using [BotFather](https://t.me/BotFather), send `/start` in its private chat, and use your token and chat ID in `secrets.h`. With Python 3, `python tools/get_chat_id.py --language en` reads the chat ID locally without printing the token. Wi-Fi and NTP time must be available for Telegram TLS.

Start a session after calibration and parameter entry. The monitor locks a stabilized initial minimum after confirmed growth; doubling and +100% use that same baseline. The plateau is local and can be followed by renewed growth. Forecasts are experimental and may remain unavailable.

The red eye pulses while the starter rises, brightens at the detected plateau/peak, and dims on standby. The bread reflection is static. Browser animations respect reduced-motion preferences. No external fonts or graphics are fetched. The page is embedded as gzip in flash; edit `interfaccia.html`, run `python rebuild_ui.py` in the selected firmware folder, then recompile to update it.

## Diagnostics and verification

Export diagnostics before starting a new session. History retains up to 1440 samples, 160 sensor events and 96 diagnostic records; omitted entries are counted. The export contains times and session parameters, so review it before publishing.

Algorithm simulations, interface checks and launcher self-tests passed. Windows launcher checks ran on PowerShell 5.1 and 7; its demonstration was rendered in both languages. Discovery of a physical ESP32 on the user's network remains to be tested. ESP32 compilation/linking and final flash/RAM sizes could not be verified in the preparation environment. **Run Verify in Arduino IDE before uploading either language variant.**

The dashboard uses unauthenticated local HTTP. Use a trusted local network without forwarding its HTTP port to the Internet.

## Repository contents and publication

```text
firmware/MAL9000/       Italian firmware, UI source and secrets template
firmware/MAL9000_EN/    English firmware, UI source and secrets template
apps/windows/          Bilingual MAL 9000 launcher and source
demo/                  Standalone previews with synthetic data
docs/                  Italian/English PDF manuals and diagrams
tools/                 Chat ID helper and manual new-board filesystem tool
```

Upload only this clean folder. Real `secrets.h`, session exports and private backups belong outside the public upload. `.gitignore` does not remove previously tracked files and does not apply to manual browser uploads. No real credentials or session data are included in this package. The project owner still needs to choose a distribution licence.
