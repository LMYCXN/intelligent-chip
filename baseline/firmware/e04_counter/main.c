#include <stdint.h>
#include "encoding.h"
#include "platform.h"

#define KEY_ADD (1u << 0)
#define KEY_SUB (1u << 1)
#define COUNTER_KEYS (KEY_ADD | KEY_SUB)
#define COUNTER_MAX 9999u

// The board top divides the 50 MHz oscillator to a 25 MHz SoC clock.
#ifndef E04_DEBOUNCE_CYCLES
#define E04_DEBOUNCE_CYCLES 125000u
#endif
#ifndef E04_SCAN_CYCLES
#define E04_SCAN_CYCLES 62500u
#endif

static void show_count(uint32_t value)
{
    uint32_t offset;
    for (offset = E04_DIGIT0; offset <= E04_DIGIT3; offset += 4u) {
        MY_PERIPH_REG(offset) = value % 10u;
        value /= 10u;
    }
}

int main(void)
{
    uint32_t count = 0;
    uint32_t stable = 0;
    uint32_t candidate = 0;
    uint32_t candidate_since = (uint32_t)read_csr(mcycle);

    GPIO_REG(GPIO_IOF_EN) &= ~COUNTER_KEYS;
    GPIO_REG(GPIO_OUTPUT_EN) &= ~COUNTER_KEYS;
    GPIO_REG(GPIO_INPUT_EN) |= COUNTER_KEYS;
    MY_PERIPH_REG(E04_SCAN_PRESCALER) = E04_SCAN_CYCLES;
    show_count(count);

    for (;;) {
        uint32_t pressed = ~GPIO_REG(GPIO_INPUT_VAL) & COUNTER_KEYS;
        uint32_t now = (uint32_t)read_csr(mcycle);

        if (pressed != candidate) {
            candidate = pressed;
            candidate_since = now;
            continue;
        }
        if (candidate == stable || (uint32_t)(now - candidate_since) < E04_DEBOUNCE_CYCLES)
            continue;

        uint32_t new_press = candidate & ~stable;
        stable = candidate;
        if (new_press == KEY_ADD) {
            count = count == COUNTER_MAX ? 0u : count + 1u;
            show_count(count);
        } else if (new_press == KEY_SUB) {
            count = count == 0u ? COUNTER_MAX : count - 1u;
            show_count(count);
        }
    }
}
