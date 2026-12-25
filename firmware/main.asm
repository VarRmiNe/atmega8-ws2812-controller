; ATmega8 WS2812 Controller
; Eight pixels share one color. ADC0 controls the update interval; Timer1
; schedules updates. The PB0 waveform assumes an 8 MHz CPU clock.

; Device definitions
.include "m8def.inc"

; Register allocation
; flags: bit 0 requests a frame; bit 1 marks a completed ADC conversion.
; zero stays zero across MUL, which clobbers r1:r0.
; r24 holds the RGB index. r19:r18 holds the ADC snapshot, r29:r28 the
; compare value, and r16 serves as scratch (saved by both ISRs).
.def flags = r21
.def zero = r22
.def red = r25
.def green = r20
.def blue = r23

; WS2812 transmission macros
; SBI and CBI take two cycles on this AVR core. SBRS/SBRC take one
; cycle without a skip, or two when they skip a one-word instruction.
; Use the completion of the first SBI as the rising-edge reference.
; A zero falls at the first CBI (cycle 3). A one skips that CBI, keeps
; PB0 high through the second SBI, and falls at the final CBI (cycle 7).
; Both paths take 10 cycles. For adjacent bits the LOW part includes
; the next bit's initial SBI, which completes at the next rising edge.
.macro WS_BIT
    sbi PORTB, PB0
    sbrs @0, @1
    cbi PORTB, PB0
    sbrc @0, @1
    sbi PORTB, PB0
    cbi PORTB, PB0
    nop
.endmacro

; Expand all eight bits to avoid shifts or branches between them.
.macro WS_BYTE
    WS_BIT @0, 7
    WS_BIT @0, 6
    WS_BIT @0, 5
    WS_BIT @0, 4
    WS_BIT @0, 3
    WS_BIT @0, 2
    WS_BIT @0, 1
    WS_BIT @0, 0
.endmacro

; GRB wire order. Each channel is sent most significant bit first.
.macro WS_PIXEL
    WS_BYTE green
    WS_BYTE red
    WS_BYTE blue
.endmacro

; Interrupt vectors (word addresses from the device include)
.cseg
.org 0
    rjmp START
.org OC1Aaddr
    rjmp TIMER_ISR
.org ADCCaddr
    rjmp ADC_ISR
.org ADCCaddr+2

; Hardware initialization
START:
    ldi r16, high(RAMEND)
    out SPH, r16
    ldi r16, low(RAMEND)
    out SPL, r16
    clr zero
    clr flags
    clr r24
    cbi PORTB, PB0
    sbi DDRB, PB0

    ; ADC0, AVCC reference, right-adjusted result. Single conversions
    ; use the ADC interrupt and a divide-by-128 clock (62.5 kHz).
    ldi r16, (1<<REFS0)
    out ADMUX, r16
    ldi r16, (1<<ADEN)|(1<<ADIE)|(1<<ADPS2)|(1<<ADPS1)|(1<<ADPS0)
    out ADCSRA, r16
    out TCCR1A, zero
    out TCCR1B, zero
    ldi r16, (1<<OCIE1A)
    out TIMSK, r16
    sei
    sbi ADCSRA, ADSC

; Wait for a complete ADC sample before seeding the first frame.
; Timer1 is stopped here, so assigning flags also clears ADC Ready.
WAIT_FIRST:
    sbrs flags, 1
    rjmp WAIT_FIRST
    ldi flags, 1

; Main loop
; Poll Frame Request. Mask interrupts while clearing it and copying both
; SRAM bytes so the ADC ISR cannot publish a sample during the copy.
MAIN:
    sbrs flags, 0
    rjmp MAIN
    cli
    andi flags, 0xFE
    lds r18, adc_low
    lds r19, adc_high
    sei

    ; ADC-to-period conversion
    ; N = 6250 + 55*A - floor(A/64), where A is the 10-bit ADC result.
    ; Combine the low-byte product with the shifted high-byte product.
    ; After two 16-bit left shifts, r19 holds floor(A/64).
    ; Add 6249 to form OCR1A = N - 1: the CTC count includes zero.
    ldi r16, 55
    mul r18, r16
    mov r28, r0
    mov r29, r1
    mul r19, r16
    add r29, r0
    lsl r18
    rol r19
    lsl r18
    rol r19
    sub r28, r19
    sbc r29, zero
    subi r28, low(-6249)
    sbci r29, high(-6249)

    ; Select one full-intensity channel for every pixel in the frame.
    clr red
    clr green
    clr blue
    tst r24
    breq SET_RED
    cpi r24, 1
    breq SET_GREEN
    ldi blue, 0xFF
    rjmp TRANSMIT
SET_RED:
    ldi red, 0xFF
    rjmp TRANSMIT
SET_GREEN:
    ldi green, 0xFF

; Frame transmission
; Mask interrupts across Timer1 setup and all 192 bits to preserve edge
; timing. Timer1 was stopped by initialization or the compare ISR.
; Write 16-bit timer registers high byte first and clear the pending
; compare flag by writing a one before starting CTC at divide-by-256.
TRANSMIT:
    cli
    out TCNT1H, zero
    out TCNT1L, zero
    out OCR1AH, r29
    out OCR1AL, r28
    ldi r16, (1<<OCF1A)
    out TIFR, r16
    ldi r16, (1<<WGM12)|(1<<CS12)
    out TCCR1B, r16
    ; Eight expanded pixels keep the bit spacing constant at boundaries.
    WS_PIXEL
    WS_PIXEL
    WS_PIXEL
    WS_PIXEL
    WS_PIXEL
    WS_PIXEL
    WS_PIXEL
    WS_PIXEL
    sei

    ; The final CBI leaves PB0 low until the first rising edge of the
    ; next frame. That idle time provides the WS2812 reset interval.
    ; Sample RV1 now for the interval that will be armed next frame.
    sbi ADCSRA, ADSC
    inc r24
    cpi r24, 3
    brlo NEXT_FRAME
    clr r24
NEXT_FRAME:
    rjmp MAIN

; Interrupt service routines
; Preserve r16 and SREG. Changes to flags are the ISR outputs.
; Stop Timer1 at the first compare and let the main loop send the frame.
TIMER_ISR:
    push r16
    in r16, SREG
    push r16
    out TCCR1B, zero
    ori flags, 1
    pop r16
    out SREG, r16
    pop r16
    reti

ADC_ISR:
    push r16
    in r16, SREG
    push r16
    ; Read ADCL first to lock the result pair until ADCH is read.
    ; Store both bytes before publishing ADC Ready.
    in r16, ADCL
    sts adc_low, r16
    in r16, ADCH
    sts adc_high, r16
    ori flags, 2
    pop r16
    out SREG, r16
    pop r16
    reti

; SRAM allocation (two bytes for the latest ADC result)
.dseg
adc_low: .byte 1
adc_high: .byte 1
