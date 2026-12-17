/* Win64. A Lua C function may return zero results without touching lua_State.
   Small fixed exports avoid linking to a different Lua runtime from UE4SS.
   Only the game thread builds requests. No file or wave I/O on that thread. */
#define WIN32_LEAN_AND_MEAN
#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0601
#endif
#include <windows.h>
#include <mmsystem.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#define CAP 64
#define CACHE 32
#define LIMIT (32u<<20)
#define API(name) __declspec(dllexport) int name(void *unused)
typedef struct {unsigned seq, count, slot[CAP], gain; BOOL paused; ULONGLONG beat;} Request;
static Request current={.gain=1000}, draft;
static unsigned number;
static SRWLOCK lock=SRWLOCK_INIT;
static HANDLE wake;
static HMODULE module;
static wchar_t root[2048];
static DWORD WINAPI run(void *);
static void signal_worker(void){if(wake) SetEvent(wake);}
static Request snapshot(void){
    AcquireSRWLockShared(&lock);Request r=current;ReleaseSRWLockShared(&lock);return r;
}
API(pv_init){
    if(wake)return 0;
    if(!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS|GET_MODULE_HANDLE_EX_FLAG_PIN,(LPCWSTR)&pv_init,&module))return 0;
    DWORD n=GetModuleFileNameW(module,root,2000);
    if(!n||n>=2000)return 0;
    wchar_t *p=wcsrchr(root,L'\\');if(!p)return 0;p[1]=0;
    wake=CreateEventW(NULL,FALSE,FALSE,NULL);
    if(wake){
        HANDLE thread=CreateThread(NULL,0,run,NULL,0,NULL);
        if(thread)CloseHandle(thread);else {CloseHandle(wake);wake=NULL;}
    }
    return 0;
}
API(pv_begin){draft.count=0;number=0;return 0;}
#define DIGIT(i) API(pv_d##i){number=number*10+i;return 0;}
DIGIT(0) DIGIT(1) DIGIT(2) DIGIT(3) DIGIT(4) DIGIT(5) DIGIT(6) DIGIT(7) DIGIT(8) DIGIT(9)
API(pv_add){if(number>0 && number<=9999 && draft.count<CAP)draft.slot[draft.count++]=number;number=0;return 0;}
API(pv_volume){
    AcquireSRWLockExclusive(&lock);
    current.gain=number<=1000?number:1000;
    number=0;
    ReleaseSRWLockExclusive(&lock);signal_worker();return 0;
}
static void publish(unsigned count,BOOL paused){
    AcquireSRWLockExclusive(&lock);
    current.seq++;current.count=count;current.paused=paused;current.beat=GetTickCount64();
    if(count)memcpy(current.slot,draft.slot,count*sizeof(unsigned));
    ReleaseSRWLockExclusive(&lock);signal_worker();
}
API(pv_play){publish(draft.count,FALSE);return 0;}
API(pv_hold){publish(draft.count,TRUE);return 0;}
API(pv_stop){publish(0,FALSE);return 0;}
static void pause_set(BOOL pause){
    AcquireSRWLockExclusive(&lock);current.paused=pause;current.beat=GetTickCount64();
    ReleaseSRWLockExclusive(&lock);signal_worker();
}
API(pv_pause){pause_set(TRUE);return 0;}
API(pv_resume){pause_set(FALSE);return 0;}
API(pv_beat){AcquireSRWLockExclusive(&lock);current.beat=GetTickCount64();ReleaseSRWLockExclusive(&lock);return 0;}

static void note(const char *event,unsigned seq,unsigned id,unsigned code){
    wchar_t path[2100];swprintf(path,2100,L"%lsPalVoice.log",root);
    HANDLE f=CreateFileW(path,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE,NULL,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,NULL);
    if(f==INVALID_HANDLE_VALUE)return;
    char line[192];DWORD wrote;int n=snprintf(line,sizeof(line),"%llu %s seq=%u slot=%04u code=%u\r\n",GetTickCount64(),event,seq,id,code);
    if(n>0 && n<(int)sizeof(line))WriteFile(f,line,n,&wrote,NULL);
    CloseHandle(f);
}
typedef struct {unsigned id,len,age;BYTE *buf;} Clip;
static Clip cache[CACHE];static unsigned used,age;
static unsigned oldest(void){
    unsigned j=0;
    for(unsigned i=0;i<CACHE;i++){
        if(!cache[i].buf)return i;
        if(cache[i].age<cache[j].age)j=i;
    }
    return j;
}
static void drop(unsigned j){
    if(cache[j].buf){used-=cache[j].len;HeapFree(GetProcessHeap(),0,cache[j].buf);cache[j]=(Clip){0};}
}
static Clip *load(unsigned id,unsigned seq){
    for(unsigned i=0;i<CACHE;i++)if(cache[i].id==id && cache[i].buf){
        cache[i].age=++age;note("cache",seq,id,0);return &cache[i];
    }
    wchar_t path[2100];swprintf(path,2100,L"%lsAudio\\%04u.wav",root,id);
    HANDLE f=CreateFileW(path,GENERIC_READ,FILE_SHARE_READ,NULL,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL|FILE_FLAG_SEQUENTIAL_SCAN,NULL);
    if(f==INVALID_HANDLE_VALUE){note("missing",seq,id,GetLastError());return NULL;}
    DWORD size=GetFileSize(f,NULL),got=0;BYTE h[44];
    const BYTE format[]={1,0,1,0,0,125,0,0,0,250,0,0,2,0,16,0};
    DWORD length=0,riff=0;
    if(size<=44||size>(8u<<20)||size%2||!ReadFile(f,h,44,&got,NULL)||got!=44)goto invalid;
    memcpy(&length,h+40,4);memcpy(&riff,h+4,4);
    if(length!=size-44 || riff!=size-8 || memcmp(h,"RIFF",4)||memcmp(h+8,"WAVEfmt \020\0\0\0",12)||memcmp(h+20,format,16)||memcmp(h+36,"data",4))goto invalid;
    while(used+length>LIMIT){
        unsigned j=CACHE;
        for(unsigned i=0;i<CACHE;i++)if(cache[i].buf && (j==CACHE||cache[i].age<cache[j].age))j=i;
        if(j==CACHE)goto invalid;
        drop(j);
    }
    unsigned j=oldest();drop(j);
    BYTE *buf=HeapAlloc(GetProcessHeap(),0,length);
    if(!buf)goto invalid;
    if(!ReadFile(f,buf,length,&got,NULL)||got!=length){HeapFree(GetProcessHeap(),0,buf);goto invalid;}
    CloseHandle(f);used+=length;
    cache[j]=(Clip){id,length,++age,buf};return &cache[j];
invalid:
    CloseHandle(f);note("invalid",seq,id,0);return NULL;
}
/* Three 20ms blocks keep the device fed while limiting latency. The source
   cache always contains the original PCM. Never touch Windows mixer levels. */
#define NBUF 3
#define BLOCK 640
typedef struct {WAVEHDR hdr; int16_t pcm[BLOCK]; BOOL queued;} Buffer;
typedef struct {
    Buffer buffers[NBUF];
    unsigned next, inflight, sent, start, gain;
    Clip *clip;
} Stream;
static void render_pcm(int16_t *dst,const int16_t *src,unsigned n,unsigned prev,unsigned target){
    if(prev==target && target==1000){memcpy(dst,src,2*n);return;}
    if(!target && !prev){memset(dst,0,2*n);return;}
    for(unsigned i=0;i<n;i++){
        int64_t gain=(int64_t)target*160;
        if(i<160 && target!=prev)gain=(int64_t)prev*(159-i)+(int64_t)target*(i+1);
        int64_t sample=(int64_t)src[i]*gain;
        dst[i]=(int16_t)((sample+(sample<0?-80000:80000))/160000);
    }
}
static MMRESULT reclaim(HWAVEOUT dev,Stream *s){
    for(int i=0;i<NBUF;i++){
        Buffer *b=&s->buffers[i];
        if(b->queued && (b->hdr.dwFlags&WHDR_DONE)){
            MMRESULT err=waveOutUnprepareHeader(dev,&b->hdr,sizeof(b->hdr));
            if(err)return err;
            b->queued=FALSE; s->inflight--;
        }
    }
    return 0;
}
static MMRESULT flush(HWAVEOUT dev,Stream *s){
    MMRESULT err=waveOutReset(dev);
    if(!err)err=reclaim(dev,s);
    return err?err:(s->inflight?WAVERR_STILLPLAYING:0);
}
static MMRESULT fill(HWAVEOUT dev,Stream *s,unsigned seq){
    const unsigned total=s->clip->len/2;
    while(s->inflight<NBUF && s->sent<total){
        Buffer *b=&s->buffers[s->next];
        if(b->queued)break;
        Request r=snapshot();
        if(r.seq!=seq || r.paused || GetTickCount64()-r.beat>3500)break;
        unsigned n=total-s->sent;
        if(n>BLOCK)n=BLOCK;
        render_pcm(b->pcm,(const int16_t*)s->clip->buf+s->sent,n,s->gain,r.gain);
        b->hdr=(WAVEHDR){0}; b->hdr.lpData=(LPSTR)b->pcm;b->hdr.dwBufferLength=n*2;
        MMRESULT err=waveOutPrepareHeader(dev,&b->hdr,sizeof(b->hdr));
        if(err)return err;
        err=waveOutWrite(dev,&b->hdr,sizeof(b->hdr));
        if(err){waveOutUnprepareHeader(dev,&b->hdr,sizeof(b->hdr));return err;}
        s->gain=r.gain;s->inflight++;s->sent+=n;b->queued=TRUE;s->next=(s->next+1)%NBUF;
    }
    return 0;
}
static DWORD WINAPI run(void *arg){
    unsigned seq=0,index=0,id=0,noted=1001;
    HWAVEOUT dev=NULL;
    WAVEFORMATEX fmt={WAVE_FORMAT_PCM,1,32000,64000,2,16,0};
    /* Static storage also protects the driver buffers on a rare reset failure. */
    static Stream s;
    BOOL paused=FALSE;
    note("ready",0,0,0);
    for(;;){
        Request r=snapshot();
        if(r.gain!=noted){noted=r.gain;note("npc_permille",r.seq,0,noted);}
        if(r.seq!=seq){
            if(s.clip){
                MMRESULT err=flush(dev,&s);
                if(err){note("reset_failed",seq,id,err);return 1;}
                if(paused)waveOutRestart(dev);
                note("stop",seq,id,0);s.clip=NULL;
            }
            seq=r.seq;index=0;paused=FALSE;
        }
        if((s.clip||index<r.count) && GetTickCount64()-r.beat>3500){
            AcquireSRWLockExclusive(&lock);
            if(current.seq==seq && current.beat==r.beat){current.count=0;current.seq++;}
            ReleaseSRWLockExclusive(&lock);note("watchdog",seq,id,0);continue;
        }
        if(s.clip){
            MMRESULT err=reclaim(dev,&s);
            if(err){note("release_failed",seq,id,err);return 1;}
            if(!s.inflight && s.sent==s.clip->len/2){
                note("done",seq,id,0);s.clip=NULL;
                waveOutClose(dev);dev=NULL;paused=FALSE;
            }
        }
        if(s.clip && paused && s.gain!=r.gain){
            /* Discard pre-pause audio rendered at the old level. Prefer the
               device sample cursor, otherwise rewind at most the queued blocks. */
            MMTIME pos={0};pos.wType=TIME_SAMPLES;
            unsigned cursor=s.sent;
            for(int i=0;i<NBUF;i++)if(s.buffers[i].queued)cursor-=s.buffers[i].hdr.dwBufferLength/2;
            if(!waveOutGetPosition(dev,&pos,sizeof(pos)) && pos.wType==TIME_SAMPLES){
                unsigned sample=s.start+pos.u.sample;
                if(sample>=cursor && sample<=s.sent)cursor=sample;
            }
            MMRESULT err=flush(dev,&s);
            if(err){note("reset_failed",seq,id,err);return 1;}
            s.next=0;s.start=s.sent=cursor;s.gain=r.gain;
        }
        if(s.clip && paused!=r.paused){
            MMRESULT err=r.paused?waveOutPause(dev):waveOutRestart(dev);
            note(r.paused?"pause":"resume",seq,id,err);
            if(err){
                if(flush(dev,&s))return 1;
                s.clip=NULL;index=r.count;
            }else paused=r.paused;
        }
        if(!s.clip && index<r.count && !r.paused){
            id=r.slot[index];Clip *c=load(id,seq);
            if(!c){index++;continue;}
            MMRESULT err=0;
            if(!dev)err=waveOutOpen(&dev,WAVE_MAPPER,&fmt,0,0,CALLBACK_NULL);
            if(err){note("device_failed",seq,id,err);dev=NULL;index=r.count;continue;}
            Request latest=snapshot();
            if(latest.seq!=seq||latest.paused||GetTickCount64()-latest.beat>3500)continue;
            index++;s=(Stream){0};s.clip=c;s.gain=latest.gain;paused=FALSE;
        }
        if(s.clip && !paused){
            BOOL first=s.sent==0;
            MMRESULT err=fill(dev,&s,seq);
            if(err){
                note("play_failed",seq,id,err);
                if(flush(dev,&s))return 1;
                s.clip=NULL;index=r.count;
            }else if(first && s.sent)note("play",seq,id,0);
        }
        if(!s.clip && index>=r.count && dev){waveOutClose(dev);dev=NULL;}
        WaitForSingleObject(wake,s.clip?6:(index<r.count?150:INFINITE));
    }
}
