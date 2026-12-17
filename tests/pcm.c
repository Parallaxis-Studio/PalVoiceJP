#include "../src/audio.c"
__declspec(dllexport) void test_pcm(int16_t *dst,const int16_t *src,unsigned n,unsigned prev,unsigned gain){
    render_pcm(dst,src,n,prev,gain);
}
