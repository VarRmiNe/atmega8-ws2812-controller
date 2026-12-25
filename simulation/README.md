# Proteus Simulation Setup

Open [ws2812-controller.pdsprj](ws2812-controller.pdsprj) in Proteus VSM and press **Run**. Keep the bundled [ws2812-controller.hex](ws2812-controller.hex) in the same folder. The ATmega8 already points to it by relative filename and runs at 8 MHz.

The project was opened and simulated in Proteus 8.13 Professional from a different folder after packaging. The bundled HEX runs the original firmware. A compiler is only needed to rebuild it.

## Build the Firmware

On Windows, install AVRASM2 and its ATmega8 device include, `m8def.inc`. Run the build from the repository root in PowerShell.

```powershell
.\tools\build.ps1
```

The script looks for `avrasm2.exe` on `PATH` and then in the default Proteus 8 Professional installation. By default it expects the include file in `Appnotes` beside the assembler. Supply both paths for a different installation.

```powershell
.\tools\build.ps1 -AssemblerPath "C:\AVR Tools\avrasm2.exe" -IncludeDirectory "C:\AVR Tools\Appnotes"
```

To test a rebuild, copy `build/ws2812-controller.hex` over the matching file next to the Proteus project in your local checkout. See the [AVR Assembler command-line reference](https://onlinedocs.microchip.com/oxy/GUID-E06F3258-483F-4A7B-B1F8-69933E029363-en-US-2/GUID-EA460BF0-F9E7-4A8D-A624-047DFB8CC4AF.html).

## Circuit Reference

The [original schematic](../docs/images/proteus-schematic.png) shows the ATmega8, 1 kΩ RV1 on PC0/ADC0, and the eight-pixel WS2812 model. PB0 drives the LED input and channel A of the oscilloscope.

## Run and Observe

1. Start the simulation and open the digital oscilloscope. After the first ADC conversion, the firmware sends a red frame and then cycles through green, blue, and back to red. All eight pixels receive the same color.
2. Adjust RV1 with its interactive controls and allow the next frames to use the new sample. Moving the wiper toward the supply rail increases the nominal update interval.
3. Use a frame-scale timebase such as 200 ms/div, as in the original captures. Measure between the starts of adjacent PB0 bursts.
4. Zoom in to about 1 µs/div and capture a burst to compare consecutive rising edges and the two HIGH pulse widths.

See the [original captures and expected intervals](../docs/simulation-results.md) for a reference.

## Portability

The packaged project uses the HEX directly. The original VSM Studio source attachment and debug object were removed from the copy. A Proteus edition with VSM and the required device models is needed to run it. Other Proteus versions were not tested.

See [Labcenter's HEX-loading instructions](https://www.labcenter.com/compilers/).
