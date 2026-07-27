#include <stdint.h>
#define F_CPU 1000000UL
#include <avr/io.h>
#include <util/delay.h>
#include <avr/interrupt.h>

volatile uint8_t prev_encoder = 0;
volatile uint8_t prev_readout = 0;

volatile uint8_t button_position = 0;
volatile uint8_t encoder_small_position = 0;
volatile uint8_t encoder_position = 0;

ISR(PCINT1_vect) {
    uint8_t readout = PINB;
    uint8_t changed = readout ^ prev_readout;

    if (changed & (1 << PB2)) {
        if (~readout & (1 << PB2)) {
            button_position = !button_position;
        }
    }
    if (changed & ((1 << PB1) | (1 << PB0))) {
        uint8_t current_encoder = readout & ((1 << PB1) | (1 << PB0));
        encoder_small_position = (encoder_small_position << 2) | current_encoder;
        if (encoder_small_position == 0b00011110) {
            encoder_position += 1;
        } else if (encoder_small_position == 0b10110100) {
            encoder_position -= 1;
        }
    }

    prev_readout = readout;
}

int main(void) {
    DDRB  &= ~((1 << DDB0) | (1 << DDB1) | (1 << DDB2));
    PORTB &= ~((1 << PB0) | (1 << PB1) | (1 << PB2));
    GIMSK |= (1 << PCIE1);
    PCMSK1 |= (1 << PCINT0) | (1 << PCINT1) | (1 << PCINT10);
    sei();

    DDRA |= (1 << DDA0) | (1 << DDA1) | (1 << DDA2) | (1 << DDA3);
    PORTA &= ~((1 << PA0) | (1 << PA1) | (1 << PA2) | (1 << PA3));

    while (1) {
        PORTA = ((button_position & 1) << PA3) | (encoder_position & 0b111);

        _delay_ms(50);  // ms
    }
}
