#include "WaveEQRealtime.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>

typedef struct { float b0,b1,b2,a1,a2,z1[2],z2[2]; } Filter;
struct WaveEQDSP {
    double rate;
    _Atomic float gains[10], level;
    _Atomic uint32_t frames;
    _Atomic int fault;
    float previous[10], currentLevel;
    Filter filter[10];
};
static const float frequencies[10]={32,64,125,250,500,1000,2000,4000,8000,16000};
WaveEQDSP *WaveEQDSPCreate(double rate) {
    if (!isfinite(rate) || rate<8000 || rate>384000) return NULL;
    WaveEQDSP *d=calloc(1,sizeof(*d));
    if (!d) return NULL;
    d->rate=rate; d->currentLevel=1;
    atomic_init(&d->level,1);
    atomic_init(&d->frames,0); atomic_init(&d->fault,0);
    for(int i=0;i<10;i++) {
        atomic_init(&d->gains[i],0);
        d->previous[i]=NAN; d->filter[i].b0=1;
    }
    return d;
}
void WaveEQDSPDestroy(WaveEQDSP *d){free(d);}
void WaveEQDSPConfigure(WaveEQDSP *d,const float *g,float level){
    for(int i=0;i<10;i++) atomic_store_explicit(&d->gains[i],g[i],memory_order_relaxed);
    atomic_store_explicit(&d->level,level,memory_order_relaxed);
}
uint32_t WaveEQDSPFrames(WaveEQDSP *d){return atomic_load_explicit(&d->frames,memory_order_relaxed);}
int WaveEQDSPFault(WaveEQDSP *d){return atomic_load_explicit(&d->fault,memory_order_relaxed);}
static void coefficients(WaveEQDSP *d){
    for(int i=0;i<10;i++){
        float g=atomic_load_explicit(&d->gains[i],memory_order_relaxed);
        if(g==d->previous[i]) continue;
        d->previous[i]=g;
        Filter *f=&d->filter[i];
        if(frequencies[i]>=d->rate*.45 || fabsf(g)<.001f){
            *f=(Filter){.b0=1}; continue;
        }
        // RBJ peaking EQ, approximately one octave (Q = 1.414).
        float w=6.28318530718f*frequencies[i]/(float)d->rate;
        float A=powf(10,g/40), alpha=sinf(w)/(2*1.41421356f);
        float a0=1+alpha/A;
        f->b0=(1+alpha*A)/a0; f->b1=-2*cosf(w)/a0;
        f->b2=(1-alpha*A)/a0; f->a1=f->b1; f->a2=(1-alpha/A)/a0;
    }
}
// Support float32 mono/stereo interleaved or stereo planar only.
static int layout(const AudioBufferList *b, uint32_t *n){
    if(!b || b->mNumberBuffers<1 || b->mNumberBuffers>2) return 0;
    int channels=0; uint32_t frames=0;
    for(uint32_t i=0;i<b->mNumberBuffers;i++){
        const AudioBuffer *v=&b->mBuffers[i];
        if(!v->mData || !v->mNumberChannels || v->mNumberChannels>2 ||
           v->mDataByteSize%(sizeof(float)*v->mNumberChannels)) return 0;
        uint32_t f=v->mDataByteSize/(sizeof(float)*v->mNumberChannels);
        if(!i) frames=f; else if(f!=frames) return 0;
        channels+=v->mNumberChannels;
    }
    if(channels>2 || !frames) return 0;
    *n=frames; return channels;
}
static float readSample(const AudioBufferList *b,uint32_t f,int ch){
    const AudioBuffer *v=&b->mBuffers[b->mNumberBuffers==2?ch:0];
    return ((const float*)v->mData)[f*v->mNumberChannels+(b->mNumberBuffers==2?0:ch)];
}
static void writeSample(AudioBufferList *b,uint32_t f,int ch,float x){
    AudioBuffer *v=&b->mBuffers[b->mNumberBuffers==2?ch:0];
    ((float*)v->mData)[f*v->mNumberChannels+(b->mNumberBuffers==2?0:ch)]=x;
}
static float process(WaveEQDSP *d,float x,int ch){
    if(!isfinite(x)) x=0;
    for(int i=0;i<10;i++){
        Filter *f=&d->filter[i];
        float y=f->b0*x+f->z1[ch];
        f->z1[ch]=f->b1*x-f->a1*y+f->z2[ch];
        f->z2[ch]=f->b2*x-f->a2*y;
        x=y;
    }
    if(!isfinite(x)) return 0;
    return fmaxf(-1,fminf(1,x));
}
static OSStatus render(AudioObjectID dev,const AudioTimeStamp *now,
    const AudioBufferList *in,const AudioTimeStamp *it,
    AudioBufferList *out,const AudioTimeStamp *ot,void *ctx){
    WaveEQDSP *d=ctx;
    // Never emit uninitialized output.
    if(out) for(uint32_t i=0;i<out->mNumberBuffers;i++)
        if(out->mBuffers[i].mData) memset(out->mBuffers[i].mData,0,out->mBuffers[i].mDataByteSize);
    uint32_t ni=0,no=0;
    int ci=layout(in,&ni),co=layout(out,&no);
    if(!ci || !co || ni!=no){
        atomic_store_explicit(&d->fault,1,memory_order_relaxed); return noErr;
    }
    coefficients(d);
    float target=atomic_load_explicit(&d->level,memory_order_relaxed);
    float step=1.0f/(float)(d->rate*.008);
    for(uint32_t f=0;f<ni;f++){
        float delta=target-d->currentLevel;
        d->currentLevel+=fmaxf(-step,fminf(step,delta));
        float l=readSample(in,f,0);
        float r=ci==2?readSample(in,f,1):l;
        if(co==1) writeSample(out,f,0,process(d,(l+r)*.5f*d->currentLevel,0));
        else {
            writeSample(out,f,0,process(d,l*d->currentLevel,0));
            writeSample(out,f,1,process(d,r*d->currentLevel,1));
        }
    }
    atomic_fetch_add_explicit(&d->frames,ni,memory_order_relaxed);
    return noErr;
}
OSStatus WaveEQInstallIO(AudioDeviceID dev,WaveEQDSP *d,AudioDeviceIOProcID *io){
    return AudioDeviceCreateIOProcID(dev,render,d,io);
}
