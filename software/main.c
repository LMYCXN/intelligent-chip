#include <stdint.h>
#ifdef HOST
#include <stdio.h>
#include <stdlib.h>
int submit(unsigned block, const uint8_t *data);
uint8_t result(unsigned i);
static void init(void) { setbuf(stdout, NULL); }
static int rx(void) {
    int c=getchar();
    if (c==EOF) exit(0);
    return c;
}
static void tx(uint8_t c) { putchar(c); }
static uint32_t ticks(void) { return 0; }
#else
#include "platform.h"
#include "encoding.h"
static uint32_t ticks(void) { return read_csr(mcycle); }
static void init(void) {
#ifndef UART_DIVISOR
#define UART_DIVISOR 216
#endif
    UART0_REG(UART_REG_DIV)=UART_DIVISOR;
    UART0_REG(UART_REG_TXCTRL)=UART_TXEN;
    UART0_REG(UART_REG_RXCTRL)=UART_RXEN;
}
static int rx(void) {
    uint32_t start=ticks();
    do {
        // RX watermark is zero. Avoid sampling undefined data on an empty FIFO.
        if (UART0_REG(UART_REG_IP) & UART_IP_RXWM)
            return UART0_REG(UART_REG_RXFIFO)&255;
    } while (ticks()-start<50000000u);
    return -1;
}
static void tx(uint8_t c) {
    while (UART0_REG(UART_REG_TXFIFO)>>31) {}
    UART0_REG(UART_REG_TXFIFO)=c;
}
#include "device.h"
#endif

static uint32_t input_words[2048];
#define buf ((uint8_t *)input_words)
static uint32_t crc(uint32_t state, uint8_t b) {
    static const uint32_t table[16]={
        0x00000000,0x1db71064,0x3b6e20c8,0x26d930ac,
        0x76dc4190,0x6b6b51f4,0x4db26158,0x5005713c,
        0xedb88320,0xf00f9344,0xd6d6a3e8,0xcb61b38c,
        0x9b64c2b0,0x86d3d2d4,0xa00ae278,0xbdbdf21c
    };
    state ^= b;
    state=(state>>4)^table[state&15];
    return (state>>4)^table[state&15];
}
static void word(uint32_t n) {
    for (int j=0; j<4; j++,n>>=8) tx(n);
}
static void frame(void) {
    uint32_t elapsed=0;
    tx('R');
    for (unsigned i=0; i<32; i++) {
        uint32_t check=~0u;
        if (rx()!=(int)i) { tx('N'); return; }
        check=crc(check,i);
        for (unsigned j=0; j<sizeof input_words; j++) {
            int b=rx();
            if (b<0) { tx('N'); return; }
            buf[j]=b;
            check=crc(check,b);
        }
        uint32_t received=0;
        for (int j=0; j<4; j++) {
            int b=rx();
            if (b<0) { tx('N'); return; }
            received |= (uint32_t)b<<(8*j);
        }
        if (received!=~check) { tx('N'); return; }
        uint32_t start=ticks();
        if (!submit(i,buf)) { tx('E'); return; }
        elapsed+=ticks()-start;
        tx('A');
        tx(i);
    }
    word(elapsed);
    uint32_t check=~0u;
    for (int j=0; j<4; j++) check=crc(check,elapsed>>(8*j));
    for (unsigned i=0; i<32768; i++) {
        uint8_t b=result(i);
        check=crc(check,b);
        tx(b);
    }
    word(~check);
}
int main(void) {
    init();
    unsigned pos=0;
    for (;;) {
        int c=rx();
        if (c=="CNY1"[pos]) {
            if (++pos==4) { frame(); pos=0; }
        } else pos=(c=='C');
    }
}
