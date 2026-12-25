# Firmware Architecture

![Reset, main loop and the two interrupt handlers](diagrams/firmware-flowchart.svg)

## Execution Model

[The firmware](../firmware/main.asm) uses a foreground loop and two interrupt service routines (ISRs). The ADC ISR publishes a sample, and the Timer1 ISR requests a frame. The main loop actively polls the request and owns Timer1 rearming, color selection, and WS2812 transmission.

## Interrupt Vectors

AVRASM2 uses word addresses for `.org` within the code segment. The vector slots contain relative jumps.

| Source | Word address | Target |
| --- | ---: | --- |
| Reset | `0x0000` | `START` |
| Timer1 Compare Match A | `0x0006` (`OC1Aaddr`) | `TIMER_ISR` |
| ADC conversion complete | `0x000E` (`ADCCaddr`) | `ADC_ISR` |

The reset routine begins at `0x0010`. The firmware enables only these two interrupt sources. It provides no default handler for unused vectors.

## Hardware Initialization

`START` loads `SPH:SPL` with `RAMEND` (`0x045F`), clears the dedicated zero register, software flags, and color index, and clears the PB0 output latch before making PB0 an output. It configures the ADC and enables the Timer1 compare interrupt with Timer1 stopped. It then enables global interrupts and starts the first ADC conversion.

### Register Allocation

| Register | Symbol | Purpose |
| --- | --- | --- |
| `r1:r0` | | Temporary `MUL` product |
| `r16` | | Initialization, arithmetic, and I/O scratch. Each ISR preserves it |
| `r19:r18` | | ADC snapshot. After two left shifts, `r19` contains ⌊A / 64⌋ |
| `r20` | `green` | Green byte |
| `r21` | `flags` | Frame Request and ADC Ready |
| `r22` | `zero` | Dedicated zero. `MUL` can change `r1` |
| `r23` | `blue` | Blue byte |
| `r24` | | Color index, 0 to 2 |
| `r25` | `red` | Red byte |
| `r29:r28` | | Product accumulator and final `OCR1A` value |

### Hardware Registers

| Register | Relevant bits | Firmware use |
| --- | --- | --- |
| `SPH:SPL` | Stack pointer | Set to `RAMEND` before enabling interrupts |
| `DDRB`, `PORTB` | `DDB0`, `PB0` | Drive PB0 as a digital output, initially LOW |
| `ADMUX` | `REFS0`, `ADLAR`, `MUX3:0` | AVCC reference, right adjustment, ADC0 |
| `ADCSRA` | `ADEN`, `ADIE`, `ADSC` | Enable the ADC and its interrupt. Set `ADSC` to start a conversion |
| `ADCSRA` | `ADFR`, `ADPS2:0` | Free running disabled, divide by 128 |
| `ADCL`, `ADCH` | Result bytes | Read low byte first, then high byte |
| `TCCR1A` | `WGM11:0`, `COM1A1:0`, `COM1B1:0` | All zero. Compare units leave the output pins disconnected |
| `TCCR1B` | `WGM12`, `CS12:0` | Select CTC with divide-by-256, or write zero to stop |
| `TCNT1H:TCNT1L` | Counter | Write zero before starting Timer1 |
| `OCR1AH:OCR1AL` | Compare value | Set CTC TOP |
| `TIMSK` | `OCIE1A` | Enable Compare Match A interrupt |
| `TIFR` | `OCF1A` | Clear stale compare flag by writing a one |
| `SREG` | `I`, arithmetic flags | Control the global interrupt enable. Preserve interrupted condition codes |

## ADC Configuration and ISR

`ADMUX` selects PC0 / ADC0 with `REFS1:0 = 01` for AVCC. `ADLAR = 0` right-adjusts the 10-bit result. `ADFR = 0` selects single conversions, and `ADPS2:0 = 111` sets the clock to 8 MHz / 128 = 62.5 kHz. A normal conversion takes 13 ADC clocks (208 µs at this setting). The first conversion after enabling the ADC takes 25 ADC clocks (400 µs), and startup waits for its result.

The ADC ISR saves `r16` and `SREG`, then reads `ADCL` to lock the result pair until it reads `ADCH`. The bytes are stored in `adc_low` and `adc_high` at SRAM addresses `0x0060` and `0x0061`. The ISR sets ADC Ready after both stores, restores context, and returns with `RETI`.

## Timer1 Configuration and ISR

Timer1 is armed just before each frame with `WGM13:0 = 0100` for CTC with `OCR1A` as TOP and `CS12:0 = 100` for divide-by-256. Its clock is 8 MHz / 256 = 31,250 Hz, so one tick is 1 / 31,250 Hz = 32 µs.

The Compare Match A ISR saves `r16` and `SREG`, writes zero to `TCCR1B` to stop Timer1, and sets Frame Request. It then restores context and returns with `RETI`. Foreground code sends a frame when it sees the request.

## Software Flags and Shared State

| Bit in `r21` | Flag | Lifecycle |
| --- | --- | --- |
| 0 | Frame Request | Seeded after the first conversion. Set by the Timer1 ISR and cleared when the main loop consumes it |
| 1 | ADC Ready | Set by the ADC ISR. Checked and cleared during startup. Set again by later conversions and left set |

Both handlers save and restore `SREG` because instructions such as `ORI` change condition flags. Their deliberate changes to `r21` remain visible to the foreground. `RETI` re-enables interrupts on return.

The main loop masks interrupts in two sections.

1. Clear Frame Request and read both ADC bytes with interrupts masked. This prevents a sample update between the two loads.
2. Reset and arm Timer1 and send the WS2812 data with interrupts masked. This keeps ISR latency out of the pulse train.

## ADC-to-Period Conversion

The firmware calculates a nominal count **N** from the ADC result **A** in the range 0–1023.

```text
N     = 6250 + 55 × A − floor(A / 64)
OCR1A = N − 1
T     = N × 32 µs
```

CTC counts from zero through `OCR1A`, so the nominal count includes `OCR1A + 1` tick positions. The first `MUL` computes 55 times the low ADC byte. The second computes 55 times the high ADC byte, whose product fits in one byte and is added to `r29`. Two `LSL` / `ROL` pairs shift the original ADC value left by two, placing ⌊A / 64⌋ in `r19`. The code subtracts it from the product and adds 6249 via `SUBI` / `SBCI` with the bytes of −6249.

| ADC result | N | `OCR1A` | Nominal interval |
| ---: | ---: | ---: | ---: |
| 0 | 6,250 | 6,249 | 200 ms |
| 1023 | 62,500 | 62,499 | 2000 ms |

The compare value increases by 55 ticks per ADC code, or by 54 when crossing a multiple of 64. The largest product is 56,265 and the largest compare value is 62,499. Both fit in 16 bits.

The frame-to-frame interval also depends on the phase of the free-running prescaler at timer start, interrupt entry, flag polling, and the foreground work before the next transmission. Timer1 already runs during the frame, so the 240 µs emission is part of the update interval.

## Main Loop and Color Selection

The startup ADC sample determines the first timer interval. When the main loop sees Frame Request, it copies the ADC sample, computes `OCR1A`, and clears all three channel bytes. Index 0 selects red, 1 selects green, and 2 selects blue by writing `0xFF` to that channel. Every pixel receives the same GRB triplet.

In `TRANSMIT` the main loop masks interrupts, clears `TCNT1`, writes `OCR1A`, clears `OCF1A`, and starts Timer1. It writes the timer registers high byte first and low byte second to commit each 16-bit value. Eight consecutive `WS_PIXEL` expansions send the frame. The main loop then re-enables interrupts, starts the next ADC conversion, advances the color index modulo three, and polls again. A new RV1 reading is used when the following frame rearms Timer1.

See the [ATmega8(L) datasheet](https://www.microchip.com/content/dam/mchp/documents/OTH/ProductDocuments/DataSheets/Atmel-2486-8-bit-AVR-microcontroller-ATmega8_L_datasheet.pdf) for the device register map, ADC result locking, and Timer1 CTC behavior.
