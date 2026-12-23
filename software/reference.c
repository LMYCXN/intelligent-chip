// Native model only. Storage here is host RAM, never linked into E203 firmware.
#include <stdint.h>
#include <string.h>
enum { W=512, N=W*W };
static uint8_t gray[N], blur[N], direction[N], marked[N], edges[N/8];
static int magnitude[N], queue[N];

static void detect(void)
{
    memset(marked, 0, sizeof marked);
    memset(edges, 0, sizeof edges);
    for (int y=1; y<W-1; y++)
        for (int x=1; x<W-1; x++) {
            int i=y*W+x, sum=0;
            for (int j=-W; j<=W; j+=W)
                sum += (j ? 1 : 2)*(gray[i+j-1]+2*gray[i+j]+gray[i+j+1]);
            blur[i]=(sum+8)>>4;
        }
    for (int y=2; y<W-2; y++)
        for (int x=2; x<W-2; x++) {
            int i=y*W+x;
            uint8_t *p=blur+i;
            int gx=p[-W+1]+2*p[1]+p[W+1]-p[-W-1]-2*p[-1]-p[W-1];
            int gy=p[W-1]+2*p[W]+p[W+1]-p[-W-1]-2*p[-W]-p[-W+1];
            int a=gx<0 ? -gx : gx, b=gy<0 ? -gy : gy;
            magnitude[i]=a+b;
            direction[i]=b*256<=106*a ? 0 : a*256<=106*b ? 1 : gx*gy>0 ? 2 : 3;
        }
    int head=0, tail=0;
    const int step[]={1,W,W+1,W-1};
    for (int y=3; y<W-3; y++)
        for (int x=3; x<W-3; x++) {
            int i=y*W+x, d=step[direction[i]], m=magnitude[i];
            if (m<60 || m<=magnitude[i-d] || m<magnitude[i+d]) continue;
            marked[i]=1;
            if (m>=140) {
                marked[i]=2;
                queue[tail++]=i;
            }
        }
    while (head<tail) {
        int i=queue[head++];
        edges[i/8] |= 128u>>(i%8);
        for (int dy=-1; dy<=1; dy++)
            for (int dx=-1; dx<=1; dx++) {
                int k=i+dy*W+dx;
                if (marked[k]==1) {
                    marked[k]=2;
                    queue[tail++]=k;
                }
            }
    }
}

int submit(unsigned block, const uint8_t *data)
{
    memcpy(gray+8192*block, data, 8192);
    if (block==31) detect();
    return 1;
}

uint8_t result(unsigned i) { return edges[i]; }
