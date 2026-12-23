// CNY_UART maps o5 to cny_icb. The input buffer is word aligned on RV32.
#define IP(offset) MY_PERIPH_REG(0x100u+(offset))
static int submit(unsigned block, const uint8_t *data) {
    if (IP(0)!=0x31594e43u) return 0;
    if (!block) IP(4)=1; // reset frame, clear stale status
    const uint32_t *words=(const uint32_t *)data;
    for (unsigned j=0; j<2048; j+=8) {
        uint32_t a=words[j], b=words[j+1], c=words[j+2], d=words[j+3];
        uint32_t e=words[j+4], f=words[j+5], g=words[j+6], h=words[j+7];
        IP(8)=a; IP(8)=b; IP(8)=c; IP(8)=d;
        IP(8)=e; IP(8)=f; IP(8)=g; IP(8)=h;
    }
    IP(4)=block==31 ? 3 : 2;
    uint32_t start=ticks();
    do {
        unsigned status=IP(12);
        if (status&2) return 0;
        if (status&1) return 1;
    } while (ticks()-start<25000000u);
    return 0;
}
static uint8_t result(unsigned i) {
    static uint32_t packed;
    if (!(i&3)) packed=IP(16);
    return packed>>(8*(i&3));
}
