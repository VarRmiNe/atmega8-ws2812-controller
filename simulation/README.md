# Proteus Simulation Setup

The original captures use **Proteus 8 Professional**. To recreate the setup, use Proteus VSM with the ATmega8 model, an interactive potentiometer, the WS2812 model, and a virtual oscilloscope. For firmware builds, follow the [AVRASM2 setup](../README.md#building-the-firmware).

## Recreate the Virtual Circuit

Use the [original schematic](../docs/images/proteus-schematic.png) as the wiring reference.

1. Place an `ATMEGA8` and set its **Clock Frequency** to **8 MHz** in the component properties.
2. Connect a 1 kΩ interactive potentiometer between the nominal 5 V rail and ground. Connect its wiper to `PC0/ADC0`. Match the depicted AVCC and AREF rail connections in the virtual circuit.
3. Connect `PB0` to the `WS2812_8` data input and to channel A of the digital oscilloscope. The virtual LED model represents eight pixels. Keep the circuit on a common ground.
4. Build the firmware from the repository root. In the ATmega8 component properties, set **Program File** to `build/ws2812-controller.hex` from your local checkout.

## Run and Observe

1. Start the simulation and open the digital oscilloscope. After the first ADC conversion, the firmware sends a red frame and then cycles through green, blue, and back to red. All eight pixels receive the same color.
2. Adjust RV1 with its interactive controls and allow the next frames to use the new sample. Moving the wiper toward the supply rail increases the nominal update interval.
3. Use a frame-scale timebase such as 200 ms/div, as in the original captures. Measure between the starts of adjacent PB0 bursts.
4. Zoom in to about 1 µs/div and capture a burst to compare consecutive rising edges and the two HIGH pulse widths.

See the [original captures and expected intervals](../docs/simulation-results.md) for a reference.

## Portability

Reproduction starts from the schematic and the generated HEX. The coursework archive is excluded because its schematic records contain absolute VSM Studio build paths and its embedded debug object contains local source paths. Availability of `WS2812_8` depends on the installed Proteus libraries. For PB0 timing alone, use the ATmega8 and oscilloscope portion of the circuit.

The original captures establish the observed behavior in the coursework project. This reconstruction procedure has not been run against the packaged firmware.

See [Labcenter's HEX-loading instructions](https://www.labcenter.com/compilers/).
