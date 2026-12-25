# Proteus Simulation Results

## Setup and Measurement

The captures come from Proteus 8 Professional with an ATmega8 configured for 8 MHz, a 1 kΩ RV1 on ADC0, and a `WS2812_8` model. Channel A of the virtual oscilloscope monitors PB0 at the LED input. See the [virtual schematic and setup](../simulation/README.md).

For the four interval captures, the timebase is 200 ms/div and the cursors mark two consecutive frame bursts. Each burst appears narrow at this scale because the bit stream lasts about 240 µs. The bit detail uses a 1 µs/div timebase.

The ADC codes in the table are representative values from an ideal 10-bit transfer, using ⌊1024 × RV1 fraction⌋ for these settings. The screenshots display RV1 and the waveform, without an ADC register trace. The nominal column uses the [Timer1 count formula](firmware-architecture.md#adc-to-period-conversion). The frequency column is derived from the observed spacing.

| RV1 | Nominal ADC code | Nominal Timer1 interval | Observed frame spacing | Approx. update rate |
| --- | ---: | ---: | ---: | ---: |
| 0% | 0 | 200.0 ms | 200 ms | 5.0 Hz |
| 25% | 256 | 650.4 ms | 650 ms | 1.54 Hz |
| 50% | 512 | 1100.9 ms | 1.10 s | 0.91 Hz |
| 75% | 768 | 1551.3 ms | 1.55 s | 0.65 Hz |

The frame spacing agrees with the nominal Timer1 intervals at the displayed timebase. At 200 ms/div, the plot has roughly 5 ms per horizontal pixel. The cursor readout can show more digits than the placement supports.

### RV1 at 0%

Adjacent PB0 bursts are one division apart. The cursors indicate about 200 ms, or 5.0 Hz, consistent with the minimum nominal timer interval.

![Proteus PB0 frame spacing at RV1 set to 0 percent](images/period-00.png)

### RV1 at 25%

The bursts are about 650 ms apart (1.54 Hz), consistent with the nominal 650.4 ms at ADC code 256.

![Proteus PB0 frame spacing at RV1 set to 25 percent](images/period-25.png)

### RV1 at 50%

The second burst is at 1.10 s relative to the first, about 0.91 Hz. The nominal timer interval at ADC code 512 is 1100.9 ms.

![Proteus PB0 frame spacing at RV1 set to 50 percent](images/period-50.png)

### RV1 at 75%

The cursor spacing is 1.55 s, about 0.65 Hz. The nominal timer interval at ADC code 768 is 1551.3 ms.

![Proteus PB0 frame spacing at RV1 set to 75 percent](images/period-75.png)

### WS2812 Bit Timing Detail

With RV1 at 50%, the trace shows short and long HIGH pulses. Consecutive rising-edge cursors read −11.25 and −10.00 µs for short pulses and −2.50 and −1.25 µs for long pulses. Each difference is 1.25 µs, consistent with the [calculated bit period](ws2812-timing.md#rising-edge-to-rising-edge-timing).

![Proteus PB0 bit detail showing cursor pairs for short and long pulses](images/bit-timing-simulation.png)

## Verification Scope

The captures show frame recurrence, the two pulse shapes, and bit spacing in the virtual circuit. They provide no independent pulse-width measurements or sub-millisecond frame accuracy. Oscillator tolerance, electrical levels and edges, strip power, and operation with a specific physical WS2812 revision remain unverified on hardware.
