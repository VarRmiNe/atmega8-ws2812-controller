# ATmega8 WS2812 Controller

A bare-metal AVR Assembly controller for eight WS2812 pixels on an ATmega8. A potentiometer sets the color update interval through the on-chip ADC, and Timer1 schedules updates. The firmware generates the WS2812 waveform directly on PB0 using cycle-counted instructions.

This academic project was verified in Proteus simulation. All eight pixels display the same color and cycle through red → green → blue.

## System Architecture

![ATmega8 signal and control flow from RV1 and ADC0 to Timer1 and the WS2812 chain](docs/diagrams/system-architecture.svg)

The ADC interrupt handler stores the latest sample in SRAM. The Timer1 compare interrupt stops the timer and sets a frame request flag. The main loop polls that flag, snapshots the sample, sets the next compare value, and sends the selected color. See the [firmware architecture](docs/firmware-architecture.md) for the reset sequence and register-level configuration.

## Technical Specifications

| Item | Configuration |
| --- | --- |
| Microcontroller and clock | ATmega8 at 8 MHz in Proteus |
| Firmware toolchain | AVRASM2 with `m8def.inc` |
| ADC | ADC0 / PC0, 10-bit, AVCC reference, 62.5 kHz ADC clock |
| Timer1 | 16-bit CTC, divide-by-256, 32 µs per tick |
| Calculated update interval | 200–2000 ms |
| WS2812 output | PB0, eight pixels, GRB, MSB first |
| Calculated bit rate | 800 kbit/s |
| Frame size and nominal duration | 192 bits, 240 µs |
| Assembled program data | 2,886 bytes of 8 KiB Flash (35.2%) |

## Hardware and Simulation

![Original Proteus schematic showing ATmega8, RV1 and the eight-pixel model](docs/images/proteus-schematic.png)

RV1 is a 1 kΩ potentiometer between the supply rail and ground. Its wiper feeds PC0 / ADC0. PB0 drives the input of the `WS2812_8` model and channel A of the virtual oscilloscope.

## WS2812 Signal Generation

```asm
.macro WS_BIT
    sbi PORTB, PB0
    sbrs @0, @1
    cbi PORTB, PB0
    sbrc @0, @1
    sbi PORTB, PB0
    cbi PORTB, PB0
    nop
.endmacro
```

At 8 MHz, one CPU cycle is 125 ns. `SBI` and `CBI` take two cycles each. `SBRS` and `SBRC` take one cycle without a skip and two when skipping a one-word instruction. The input bit selects the falling edge while both paths keep consecutive rising edges ten cycles apart. Interrupts are masked during transmission.

![Calculated PB0 waveform and instruction timing for logic 0 and logic 1](docs/diagrams/ws2812-bit-timing.svg)

| Calculated parameter | Logic 0 | Logic 1 |
| --- | ---: | ---: |
| HIGH cycles | 3 | 7 |
| LOW cycles | 7 | 3 |
| HIGH duration | 375 ns | 875 ns |
| LOW duration | 875 ns | 375 ns |
| Bit period | 1.25 µs | 1.25 µs |

The table gives instruction-derived values within the bit stream. The [timing analysis](docs/ws2812-timing.md) covers the last bit, frame length, and interrupt latency.

## Simulation Results

| RV1 | Nominal Timer1 interval | Observed frame spacing |
| --- | ---: | ---: |
| 0% | 200.0 ms | 200 ms |
| 25% | 650.4 ms | 650 ms |
| 50% | 1100.9 ms | 1.10 s |
| 75% | 1551.3 ms | 1.55 s |

The nominal values use representative ADC codes. The bit capture shows 1.25 µs between adjacent rising edges for both pulse types. See the [original interval captures and measurement method](docs/simulation-results.md).

![Original Proteus oscilloscope capture with 1.25 microseconds between rising edges](docs/images/bit-timing-simulation.png)

## Building the Firmware

On Windows, install AVRASM2 and its ATmega8 device include, `m8def.inc`. Run the build from the repository root in PowerShell.

```powershell
.\tools\build.ps1
```

The script looks for `avrasm2.exe` on `PATH` and then in the default Proteus 8 Professional installation. By default it expects the include file in `Appnotes` beside the assembler. Supply both paths for a different installation.

```powershell
.\tools\build.ps1 -AssemblerPath "C:\AVR Tools\avrasm2.exe" -IncludeDirectory "C:\AVR Tools\Appnotes"
```

The output is `build/ws2812-controller.hex`. The build was checked with AVRASM2 2.1.42 and produced the same addressed Flash bytes as the coursework firmware. See the [AVR Assembler command-line reference](https://onlinedocs.microchip.com/oxy/GUID-E06F3258-483F-4A7B-B1F8-69933E029363-en-US-2/GUID-EA460BF0-F9E7-4A8D-A624-047DFB8CC4AF.html).

## Running the Simulation

Recreate the virtual schematic in Proteus VSM using the [simulation setup](simulation/README.md). Set the ATmega8 clock to 8 MHz, select the generated HEX as its Program File, and monitor PB0 while changing RV1. The setup guide explains why the original simulator archive is excluded.

## Design Trade-offs

- **Instruction timing and Flash use.** Fully unrolled bit, byte, pixel, and frame emission keeps the same spacing across pixel boundaries. It repeats the waveform instructions in Flash for each bit.
- **Interrupt latency.** The firmware masks interrupts for about 241 µs while arming Timer1 and transmitting a frame.
- **Update scheduling.** Timer1 runs during transmission and sets the next update in motion through an interrupt. Foreground code busy-waits on software flags between updates.

## Limitations

Verification covers Proteus captures and assembly analysis. Physical hardware validation is undocumented. The firmware assumes an 8 MHz CPU, PB0, eight pixels, and a fixed three-color sequence.

## Documentation

- [Firmware Architecture](docs/firmware-architecture.md)
- [WS2812 Timing Analysis](docs/ws2812-timing.md)
- [Proteus Simulation Results](docs/simulation-results.md)
- [Proteus Simulation Setup](simulation/README.md)
- [Firmware Source Code](firmware/main.asm)
