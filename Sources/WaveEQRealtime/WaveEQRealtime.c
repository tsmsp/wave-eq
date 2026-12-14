#include "WaveEQRealtime.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>

#define FFT_N 4096u
#define BAND_COUNT WAVEEQ_SPECTRUM_BANDS
#define FILTER_COUNT 20
#define SPACE_CONFIG_COUNT 11
#define ECHO_CONFIG_COUNT 5
#define PI 3.14159265358979323846

typedef struct { double b0,b1,b2,a1,a2,z1[2],z2[2]; } Filter;
typedef struct { float low, band1, band2, dc, output; } ExciterState;
struct WaveEQDSP {
    double rate;
    _Atomic double config[FILTER_COUNT*5];
    _Atomic float level;
    _Atomic uint32_t configVersion;
    uint32_t appliedVersion, fadeRemaining, fadeLength;
    float renderTarget;
    Filter oldFilter[FILTER_COUNT];
    _Atomic uint32_t frames;
    _Atomic int fault;
    float currentLevel;
    Filter filter[FILTER_COUNT];
    _Atomic float balance, peak, rms;
    float currentBalance, peakEnvelope, rmsPower;
    _Atomic float stereoWidth, stereoCrossfeed;
    float currentWidth, currentCrossfeed, lowSide, crossfeedAlpha, stereoStep;
    _Atomic uint32_t exciterVersion;
    _Atomic float exciterConfig[3];
    float exciterTarget[3], exciterCurrent[3], exciterStep;
    float exciterHP[2], exciterLP[2], exciterDC[2], exciterOutLP[2];
    ExciterState exciterState[2][2]; // channel, band
    _Atomic uint32_t compressorVersion;
    _Atomic float compressorConfig[6];
    _Atomic float compressorReductionDB;
    float compressorThreshold, compressorExponent, compressorAttack, compressorRelease;
    float compressorMakeup, compressorGain, compressorWet, currentMakeup, compressorStep, compressorEnvelope;
    int compressorEnabled;
    // Four feedback delay lines plus two pre-delay lines, allocated at creation.
    float *spaceBuffer;
    uint32_t spaceCapacity, spaceWrite, spaceAge, spaceDelay[4], spacePre;
    float spaceDamped[4], spaceFeedback[4], spaceAlpha, spaceWet, spaceStep;
    _Atomic uint32_t spaceVersion;
    _Atomic float spaceConfig[SPACE_CONFIG_COUNT];
    float spaceTarget[SPACE_CONFIG_COUNT];
    // Preallocated stereo echo rings; age invalidates stale samples in O(1).
    float *echoBuffer;
    uint32_t echoCapacity,echoWrite,echoAge,echoDelay;
    int echoPingPong;
    float echoWet,echoFeedback,echoAlpha,echoDamped[2];
    _Atomic uint32_t echoVersion;
    _Atomic float echoConfig[ECHO_CONFIG_COUNT];
    float echoTarget[ECHO_CONFIG_COUNT];
    _Atomic float loudnessTarget;
    float loudnessPower, loudnessGain, loudnessAlpha, loudnessDown, loudnessUp;
    _Atomic int limiterEnabled;
    _Atomic float limiterCeiling, reductionDB;
    float limiterGain, limiterRelease, reductionEnvelope;
    _Atomic float boosterTarget;
    float boosterGain, boosterStep;
    // The writer owns one block; the reader copies only a completed block.
    _Atomic uint32_t version[2];
    _Atomic int published, spectrumEnabled;
    _Atomic float samples[2][FFT_N];
    uint32_t writeIndex, writeBlock;
    float real[FFT_N], imag[FFT_N], window[FFT_N];
    float twiddleReal[FFT_N/2], twiddleImag[FFT_N/2];
    float cachedBands[BAND_COUNT];
    int cachedBlock;
    uint32_t cachedVersion;
};
static const float frequencies[10]={32,64,125,250,500,1000,2000,4000,8000,16000};
WaveEQDSP *WaveEQDSPCreate(double rate) {
    if (!isfinite(rate) || rate<8000 || rate>384000) return NULL;
    WaveEQDSP *d=calloc(1,sizeof(*d));
    if (!d) return NULL;
    d->rate=rate; d->currentLevel=1;
    d->spaceCapacity=(uint32_t)ceil(rate*.12)+2;
    d->spaceBuffer=calloc((size_t)d->spaceCapacity*6,sizeof(float));
    if(!d->spaceBuffer){free(d);return NULL;}
    d->echoCapacity=(uint32_t)ceil(rate)+2;
    d->echoBuffer=calloc((size_t)d->echoCapacity*2,sizeof(float));
    if(!d->echoBuffer){free(d->spaceBuffer);free(d);return NULL;}
    atomic_init(&d->echoVersion,0);
    for(int i=0;i<ECHO_CONFIG_COUNT;i++) atomic_init(&d->echoConfig[i],0);
    WaveEQDSPSetEcho(d,0,100,0,22,20,0);
    d->spaceStep=1/(float)(rate*.02);
    atomic_init(&d->spaceVersion,0);
    for(int i=0;i<SPACE_CONFIG_COUNT;i++) atomic_init(&d->spaceConfig[i],0);
    WaveEQDSPSetSpace(d,0,20,.4f,15,65,5);
    atomic_init(&d->level,1);
    atomic_init(&d->configVersion,0);
    d->appliedVersion=UINT32_MAX;
    d->fadeLength=(uint32_t)(rate*.01);
    d->renderTarget=1;
    atomic_init(&d->frames,0); atomic_init(&d->fault,0);
    atomic_init(&d->balance,0); atomic_init(&d->peak,0); atomic_init(&d->rms,0);
    atomic_init(&d->stereoWidth,1);
    atomic_init(&d->stereoCrossfeed,0);
    d->currentWidth=1;
    d->crossfeedAlpha=1-expf(-2*PI*700/(float)rate);
    d->stereoStep=1.5f/(float)(rate*.02);
    atomic_init(&d->published,-1);
    atomic_init(&d->spectrumEnabled,1);
    atomic_init(&d->exciterVersion,0);
    for(int i=0;i<3;i++){
        float initial=i==2?2:0;
        atomic_init(&d->exciterConfig[i],initial);
        d->exciterTarget[i]=d->exciterCurrent[i]=initial;
    }
    d->exciterStep=1/(float)(rate*.02);
    d->exciterHP[0]=1-expf(-2*PI*40/(float)rate);
    d->exciterLP[0]=1-expf(-2*PI*180/(float)rate);
    d->exciterDC[0]=1-expf(-2*PI*35/(float)rate);
    d->exciterOutLP[0]=1-expf(-2*PI*800/(float)rate);
    d->exciterHP[1]=1-expf(-2*PI*1800/(float)rate);
    d->exciterLP[1]=1-expf(-2*PI*fmin(5500,rate*.12)/rate);
    d->exciterDC[1]=1-expf(-2*PI*1800/(float)rate);
    d->exciterOutLP[1]=1-expf(-2*PI*fmin(12000,rate*.4)/rate);
    atomic_init(&d->compressorVersion,0);
    atomic_init(&d->compressorReductionDB,0);
    const float defaults[6]={0,0.12589254f,-.6666667f,0,0,1};
    for(int i=0;i<6;i++) atomic_init(&d->compressorConfig[i],defaults[i]);
    d->compressorThreshold=defaults[1];d->compressorExponent=defaults[2];
    d->compressorMakeup=1;d->currentMakeup=1;d->compressorGain=1;
    d->compressorStep=1/(float)(rate*.02);
    atomic_init(&d->loudnessTarget,0);
    d->loudnessGain=1;
    d->loudnessAlpha=1-expf(-1/(float)(rate*.4));
    d->loudnessDown=1-expf(-1/(float)(rate*.15));
    d->loudnessUp=1-expf(-1/(float)(rate*2));
    atomic_init(&d->limiterEnabled,1);
    atomic_init(&d->limiterCeiling,0.891250938f);
    atomic_init(&d->reductionDB,0);
    d->limiterGain=1;
    atomic_init(&d->boosterTarget,1);
    d->boosterGain=1;
    d->boosterStep=3.0f/(float)(rate*.02);
    d->limiterRelease=1-expf(-1/(float)(rate*.08));
    d->cachedBlock=-1;
    for(int b=0;b<2;b++){
        atomic_init(&d->version[b],b==0?1:0);
        for(uint32_t i=0;i<FFT_N;i++) atomic_init(&d->samples[b][i],0);
    }
    for(uint32_t i=0;i<FFT_N;i++) d->window[i]=.5f-.5f*cosf(2*PI*i/FFT_N);
    for(uint32_t i=0;i<FFT_N/2;i++){
        d->twiddleReal[i]=cosf(-2*PI*i/FFT_N);
        d->twiddleImag[i]=sinf(-2*PI*i/FFT_N);
    }
    for(int i=0;i<FILTER_COUNT;i++) {
        for(int j=0;j<5;j++) atomic_init(&d->config[i*5+j],j==0?1:0);
        d->filter[i].b0=1;
    }
    return d;
}
void WaveEQDSPDestroy(WaveEQDSP *d){if(d){free(d->echoBuffer);free(d->spaceBuffer);free(d);}}
void WaveEQDSPConfigureBiquads(WaveEQDSP *d,const double *coefficients,uint32_t count,float level){
    if(!d) return;
    if(count>FILTER_COUNT) count=FILTER_COUNT;
    // Single non-RT writer; atomic snapshot, with bounded reader retry (one attempt).
    atomic_fetch_add(&d->configVersion,1);
    for(uint32_t i=0;i<FILTER_COUNT;i++){
        double v[5]={1,0,0,0,0};
        if(coefficients && i<count){
            const double *p=coefficients+i*5;
            if(isfinite(p[0])&&isfinite(p[1])&&isfinite(p[2])&&isfinite(p[3])&&isfinite(p[4]) &&
               fabs(p[4])<1 && 1+p[3]+p[4]>0 && 1-p[3]+p[4]>0)
                memcpy(v,p,sizeof(v));
        }
        for(int j=0;j<5;j++) atomic_store(&d->config[i*5+j],v[j]);
    }
    atomic_store(&d->level,isfinite(level)?fmaxf(0,fminf(1,level)):0);
    atomic_fetch_add(&d->configVersion,1);
}
void WaveEQDSPConfigure(WaveEQDSP *d,const float *g,float level){
    if(!d || !g) return;
    double values[50]={0};
    for(int i=0;i<10;i++){
        double *p=values+i*5; p[0]=1;
        double gain=isfinite(g[i])?fmax(-12,fmin(12,g[i])):0;
        if(frequencies[i]>=d->rate*.45 || fabs(gain)<.001) continue;
        double w=2*PI*frequencies[i]/d->rate;
        double A=pow(10,gain/40), alpha=sin(w)/(2*1.41421356), a0=1+alpha/A;
        p[0]=(1+alpha*A)/a0; p[1]=-2*cos(w)/a0; p[2]=(1-alpha*A)/a0;
        p[3]=p[1]; p[4]=(1-alpha/A)/a0;
    }
    WaveEQDSPConfigureBiquads(d,values,10,level);
}
void WaveEQDSPSetBalance(WaveEQDSP *d,float balance){
    atomic_store_explicit(&d->balance,isfinite(balance)?fmaxf(-1,fminf(1,balance)):0,memory_order_relaxed);
}
void WaveEQDSPSetStereo(WaveEQDSP *d,float width,float crossfeed){
    if(!d) return;
    atomic_store_explicit(&d->stereoWidth,isfinite(width)?fmaxf(0,fminf(1.5f,width)):1,memory_order_relaxed);
    atomic_store_explicit(&d->stereoCrossfeed,isfinite(crossfeed)?fmaxf(0,fminf(.35f,crossfeed)):0,memory_order_relaxed);
}
static float boundCompressor(float x,float low,float high,float fallback){
    return isfinite(x)?fmaxf(low,fminf(high,x)):fallback;
}
void WaveEQDSPSetExciter(WaveEQDSP *d,int enabled,float bass,float air,float drive){
    if(!d) return;
    float v[3]={enabled?boundCompressor(bass,0,1,.25f):0,
                enabled&&d->rate>=24000?boundCompressor(air,0,1,.25f):0,
                boundCompressor(drive,1,4,2)};
    atomic_fetch_add(&d->exciterVersion,1);
    for(int i=0;i<3;i++) atomic_store(&d->exciterConfig[i],v[i]);
    atomic_fetch_add(&d->exciterVersion,1);
}
static void readExciter(WaveEQDSP *d){
    uint32_t version=atomic_load(&d->exciterVersion);
    if(version&1) return;
    float v[3];
    for(int i=0;i<3;i++) v[i]=atomic_load(&d->exciterConfig[i]);
    if(version==atomic_load(&d->exciterVersion)) memcpy(d->exciterTarget,v,sizeof(v));
}
static float exciterPole(float state,float input,float alpha){
    float next=state+alpha*(input-state);
    return fabsf(next)<1e-20f?0:next;
}
static float excite(WaveEQDSP *d,float sample,int channel){
    if(!isfinite(sample)) sample=0;
    // Bounded source for a parallel, asymmetric even-harmonic generator.
    float x=fmaxf(-1,fminf(1,sample)), added=0, budget=0;
    for(int band=0;band<2;band++){
        if(band==1 && d->rate<24000) continue;
        ExciterState *s=&d->exciterState[channel][band];
        s->low=exciterPole(s->low,x,d->exciterHP[band]);
        s->band1=exciterPole(s->band1,x-s->low,d->exciterLP[band]);
        s->band2=exciterPole(s->band2,s->band1,d->exciterLP[band]);
        float u=s->band2*d->exciterCurrent[2], square=u*u;
        float harmonic=square/(1+square);
        s->dc=exciterPole(s->dc,harmonic,d->exciterDC[band]);
        s->output=exciterPole(s->output,harmonic-s->dc,d->exciterOutLP[band]);
        float amount=d->exciterCurrent[band]*(band==0?.25f:.20f);
        added+=amount*s->output;
        budget+=amount;
    }
    // Both the bounded harmonic residual and the dry signal reserve headroom.
    // Exact dry path at zero mix, including signals above full scale before limiter.
    return budget>0?(sample+added)/(1+budget):sample;
}
void WaveEQDSPSetSpace(WaveEQDSP *d,int enabled,float size,float decay,float mix,float damping,float preDelay){
    if(!d) return;
    size=boundCompressor(size,0,100,20);
    decay=boundCompressor(decay,.2f,10,.4f);
    mix=boundCompressor(mix,0,100,15);
    damping=boundCompressor(damping,0,100,65);
    preDelay=boundCompressor(preDelay,0,100,5);
    const float times[4]={.0297f,.0371f,.0411f,.0531f};
    float scale=.45f+1.55f*size/100;
    float v[SPACE_CONFIG_COUNT]={0};
    v[0]=enabled?mix/100:0;
    v[1]=roundf(preDelay*.001f*(float)d->rate);
    for(int i=0;i<4;i++){
        uint32_t n=(uint32_t)fmaxf(1,roundf(times[i]*scale*(float)d->rate));
        // Avoid identical/even lengths at ordinary sample rates.
        if(!(n&1)) n++;
        if(n>=d->spaceCapacity) n=d->spaceCapacity-1;
        v[2+i]=(float)n;
        v[6+i]=fminf(.999f,powf(10,-3*(float)n/((float)d->rate*decay)));
    }
    float cutoff=fminf((float)d->rate*.45f,18000*powf(1.0f/18,damping/100));
    v[10]=1-expf(-2*PI*cutoff/(float)d->rate);
    atomic_fetch_add(&d->spaceVersion,1);
    for(int i=0;i<SPACE_CONFIG_COUNT;i++) atomic_store(&d->spaceConfig[i],v[i]);
    atomic_fetch_add(&d->spaceVersion,1);
}
static void readSpace(WaveEQDSP *d){
    uint32_t version=atomic_load(&d->spaceVersion);
    if(version&1) return;
    float v[SPACE_CONFIG_COUNT];
    for(int i=0;i<SPACE_CONFIG_COUNT;i++) v[i]=atomic_load(&d->spaceConfig[i]);
    if(version==atomic_load(&d->spaceVersion)) memcpy(d->spaceTarget,v,sizeof(v));
}
static void clearSpace(WaveEQDSP *d){
    // O(1) invalidation: never clear a large ring buffer on the audio thread.
    d->spaceAge=0;d->spaceWrite=0;
    for(int i=0;i<4;i++) d->spaceDamped[i]=0;
}
static float spaceRead(WaveEQDSP *d,int line,uint32_t delay){
    if(!delay || delay>d->spaceAge || delay>=d->spaceCapacity) return 0;
    uint32_t pos=(d->spaceWrite+d->spaceCapacity-delay)%d->spaceCapacity;
    return d->spaceBuffer[(size_t)line*d->spaceCapacity+pos];
}
static void spaceWrite(WaveEQDSP *d,int line,float value){
    d->spaceBuffer[(size_t)line*d->spaceCapacity+d->spaceWrite]=value;
}
static float spaceRamp(float value,float target,float step){
    return value+fmaxf(-step,fminf(step,target-value));
}
static void processSpace(WaveEQDSP *d,float *left,float *right,int mono,int muted){
    if(muted){clearSpace(d);d->spaceWet=0;return;}
    float *v=d->spaceTarget;
    int changed=d->spacePre!=(uint32_t)v[1];
    for(int i=0;i<4;i++) if(d->spaceDelay[i]!=(uint32_t)v[2+i]) changed=1;
    // Geometry changes fade wet to dry, invalidate old tails, then fade in.
    d->spaceWet=spaceRamp(d->spaceWet,changed?0:v[0],d->spaceStep);
    if(d->spaceWet==0){
        clearSpace(d);
        if(changed){
            d->spacePre=(uint32_t)v[1];
            for(int i=0;i<4;i++){d->spaceDelay[i]=(uint32_t)v[2+i];d->spaceFeedback[i]=v[6+i];}
            d->spaceAlpha=v[10];
        }
        return;
    }
    float inputL=fmaxf(-1,fminf(1,*left)),inputR=fmaxf(-1,fminf(1,*right));
    float pl=d->spacePre?spaceRead(d,4,d->spacePre):inputL;
    float pr=d->spacePre?spaceRead(d,5,d->spacePre):inputR;
    spaceWrite(d,4,inputL);spaceWrite(d,5,inputR);
    float y[4],f[4];
    d->spaceAlpha=spaceRamp(d->spaceAlpha,v[10],d->spaceStep);
    for(int i=0;i<4;i++){
        d->spaceFeedback[i]=spaceRamp(d->spaceFeedback[i],v[6+i],d->spaceStep);
        y[i]=spaceRead(d,i,d->spaceDelay[i]);
        d->spaceDamped[i]+=d->spaceAlpha*(y[i]-d->spaceDamped[i]);
        if(fabsf(d->spaceDamped[i])<1e-20f) d->spaceDamped[i]=0;
        f[i]=d->spaceDamped[i]*d->spaceFeedback[i];
    }
    // Orthogonal Hadamard feedback, bounded gains <1 and damped high end.
    float h[4]={.5f*(f[0]+f[1]+f[2]+f[3]),.5f*(f[0]-f[1]+f[2]-f[3]),
                .5f*(f[0]+f[1]-f[2]-f[3]),.5f*(f[0]-f[1]-f[2]+f[3])};
    float inject[4]={.25f*pl,.25f*pr,.25f*pl,.25f*pr};
    for(int i=0;i<4;i++){
        float next=h[i]+inject[i];
        spaceWrite(d,i,isfinite(next)?fmaxf(-8,fminf(8,next)):0);
    }
    float wetL=.5f*(y[0]+y[1]+y[2]-y[3]);
    float wetR=.5f*(y[0]-y[1]+y[2]+y[3]);
    if(mono) wetL=wetR=.5f*(wetL+wetR);
    float mix=d->spaceWet;
    *left=(1-mix)*(*left)+mix*wetL;
    *right=(1-mix)*(*right)+mix*wetR;
    if(++d->spaceWrite==d->spaceCapacity) d->spaceWrite=0;
    if(d->spaceAge<d->spaceCapacity) d->spaceAge++;
}
void WaveEQDSPSetEcho(WaveEQDSP *d,int enabled,float time,float feedback,float mix,float damping,int pingPong){
    if(!d) return;
    time=boundCompressor(time,20,1000,100);
    feedback=boundCompressor(feedback,0,80,0);
    mix=boundCompressor(mix,0,100,22);
    damping=boundCompressor(damping,0,100,20);
    float cutoff=fminf((float)d->rate*.45f,18000*powf(1.0f/24,damping/100));
    float alpha=damping==0?1:1-expf(-2*PI*cutoff/(float)d->rate);
    float v[ECHO_CONFIG_COUNT]={enabled?mix/100:0,roundf(time*.001f*(float)d->rate),feedback/100,alpha,pingPong?1:0};
    atomic_fetch_add(&d->echoVersion,1);
    for(int i=0;i<ECHO_CONFIG_COUNT;i++) atomic_store(&d->echoConfig[i],v[i]);
    atomic_fetch_add(&d->echoVersion,1);
}
static void readEcho(WaveEQDSP *d){
    uint32_t version=atomic_load(&d->echoVersion);
    if(version&1) return;
    float v[ECHO_CONFIG_COUNT];
    for(int i=0;i<ECHO_CONFIG_COUNT;i++) v[i]=atomic_load(&d->echoConfig[i]);
    if(version==atomic_load(&d->echoVersion)) memcpy(d->echoTarget,v,sizeof(v));
}
static void clearEcho(WaveEQDSP *d){
    d->echoAge=0;d->echoWrite=0;d->echoDamped[0]=d->echoDamped[1]=0;
}
static void processEcho(WaveEQDSP *d,float *left,float *right,int mono,int muted){
    if(muted){clearEcho(d);d->echoWet=0;return;}
    float *v=d->echoTarget;
    uint32_t delay=(uint32_t)v[1];
    int pingPong=!mono && v[4]!=0;
    int changed=d->echoDelay!=delay || d->echoPingPong!=pingPong;
    d->echoWet=spaceRamp(d->echoWet,changed?0:v[0],d->spaceStep);
    if(d->echoWet==0){
        clearEcho(d);
        d->echoDelay=delay;d->echoPingPong=pingPong;
        d->echoFeedback=v[2];d->echoAlpha=v[3];
        return;
    }
    d->echoFeedback=spaceRamp(d->echoFeedback,v[2],d->spaceStep);
    d->echoAlpha=spaceRamp(d->echoAlpha,v[3],d->spaceStep);
    float y[2]={0,0};
    if(d->echoDelay && d->echoDelay<=d->echoAge && d->echoDelay<d->echoCapacity){
        uint32_t p=(d->echoWrite+d->echoCapacity-d->echoDelay)%d->echoCapacity;
        y[0]=d->echoBuffer[p];y[1]=d->echoBuffer[d->echoCapacity+p];
    }
    for(int i=0;i<2;i++){
        d->echoDamped[i]+=d->echoAlpha*(y[i]-d->echoDamped[i]);
        if(fabsf(d->echoDamped[i])<1e-20f) d->echoDamped[i]=0;
    }
    float l=fmaxf(-1,fminf(1,*left)),r=fmaxf(-1,fminf(1,*right));
    float f=d->echoFeedback;
    // Centered injection into the left line makes repeats alternate even for mono music.
    float a=d->echoPingPong?.5f*(l+r)+f*d->echoDamped[1]:l+f*d->echoDamped[0];
    float b=d->echoPingPong?f*d->echoDamped[0]:r+f*d->echoDamped[1];
    d->echoBuffer[d->echoWrite]=isfinite(a)?fmaxf(-5,fminf(5,a)):0;
    d->echoBuffer[d->echoCapacity+d->echoWrite]=isfinite(b)?fmaxf(-5,fminf(5,b)):0;
    if(++d->echoWrite==d->echoCapacity) d->echoWrite=0;
    if(d->echoAge<d->echoCapacity) d->echoAge++;
    // Feedback-compensated wet path: reserve headroom for repeated echoes.
    float wet=d->echoWet, scale=wet*(1-f);
    *left=(1-wet)*(*left)+scale*y[0];
    *right=(1-wet)*(*right)+scale*y[1];
}
void WaveEQDSPSetCompressor(WaveEQDSP *d,int enabled,float threshold,float ratio,float attack,float release,float makeup){
    if(!d) return;
    threshold=boundCompressor(threshold,-60,0,-18);
    ratio=boundCompressor(ratio,1,20,3);
    attack=boundCompressor(attack,1,100,10);
    release=boundCompressor(release,20,1000,150);
    makeup=boundCompressor(makeup,0,6,0);
    float values[6]={enabled?1:0,powf(10,threshold/20),1/ratio-1,
        expf(-1/(float)(d->rate*attack*.001)),expf(-1/(float)(d->rate*release*.001)),powf(10,makeup/20)};
    atomic_fetch_add(&d->compressorVersion,1);
    for(int i=0;i<6;i++) atomic_store(&d->compressorConfig[i],values[i]);
    atomic_fetch_add(&d->compressorVersion,1);
}
float WaveEQDSPCompressorReductionDB(WaveEQDSP *d){
    return d?atomic_load_explicit(&d->compressorReductionDB,memory_order_relaxed):0;
}
static void readCompressor(WaveEQDSP *d){
    uint32_t version=atomic_load(&d->compressorVersion);
    if(version&1) return;
    float v[6];
    for(int i=0;i<6;i++) v[i]=atomic_load(&d->compressorConfig[i]);
    if(version!=atomic_load(&d->compressorVersion)) return;
    d->compressorEnabled=v[0]!=0;
    d->compressorThreshold=v[1];d->compressorExponent=v[2];
    d->compressorAttack=v[3];d->compressorRelease=v[4];d->compressorMakeup=v[5];
}
void WaveEQDSPSetLoudness(WaveEQDSP *d,int enabled,float targetDB){
    if(!d) return;
    float target=boundCompressor(targetDB,-30,-12,-20);
    atomic_store_explicit(&d->loudnessTarget,enabled?powf(10,target/10):0,memory_order_relaxed);
}
void WaveEQDSPSetLimiter(WaveEQDSP *d,int enabled,float ceiling){
    if(!d) return;
    atomic_store_explicit(&d->limiterCeiling,isfinite(ceiling)?fmaxf(0.251188643f,fminf(1,ceiling)):0.891250938f,memory_order_relaxed);
    atomic_store_explicit(&d->limiterEnabled,enabled!=0,memory_order_release);
}
void WaveEQDSPSetBoosterDB(WaveEQDSP *d,float db){
    if(!d) return;
    float clamped=isfinite(db)?fmaxf(0,fminf(12,db)):0;
    atomic_store_explicit(&d->boosterTarget,powf(10,clamped/20),memory_order_relaxed);
}
float WaveEQDSPGainReductionDB(WaveEQDSP *d){
    if(!d || !atomic_load_explicit(&d->limiterEnabled,memory_order_acquire)) return 0;
    return atomic_load_explicit(&d->reductionDB,memory_order_relaxed);
}
// Called on the same non-realtime thread as ReadMeter.
void WaveEQDSPSetSpectrumEnabled(WaveEQDSP *d,int enabled){
    if(!d) return;
    int next=enabled!=0;
    int previous=atomic_exchange_explicit(&d->spectrumEnabled,next,memory_order_acq_rel);
    if(previous!=next){
        memset(d->cachedBands,0,sizeof(d->cachedBands));
        d->cachedBlock=-1;
    }
}
static void capture(WaveEQDSP *d,float mono){
    uint32_t b=d->writeBlock;
    atomic_store_explicit(&d->samples[b][d->writeIndex++],mono,memory_order_relaxed);
    if(d->writeIndex==FFT_N){
        atomic_fetch_add_explicit(&d->version[b],1,memory_order_release);
        atomic_store_explicit(&d->published,(int)b,memory_order_release);
        d->writeBlock=1-b;
        atomic_fetch_add_explicit(&d->version[d->writeBlock],1,memory_order_acq_rel);
        d->writeIndex=0;
    }
}
// FFT runs on the UI polling thread, never inside render().
static void analyze(WaveEQDSP *d){
    for(uint32_t i=1,j=0;i<FFT_N;i++){
        uint32_t bit=FFT_N>>1;
        for(;j&bit;bit>>=1) j^=bit;
        j^=bit;
        if(i<j){float t=d->real[i];d->real[i]=d->real[j];d->real[j]=t;}
    }
    memset(d->imag,0,sizeof(d->imag));
    for(uint32_t len=2;len<=FFT_N;len<<=1){
        uint32_t half=len>>1,stride=FFT_N/len;
        for(uint32_t i=0;i<FFT_N;i+=len){
            for(uint32_t j=0;j<half;j++){
                uint32_t a=i+j,b=a+half,k=j*stride;
                float r=d->twiddleReal[k]*d->real[b]-d->twiddleImag[k]*d->imag[b];
                float m=d->twiddleReal[k]*d->imag[b]+d->twiddleImag[k]*d->real[b];
                d->real[b]=d->real[a]-r; d->imag[b]=d->imag[a]-m;
                d->real[a]+=r; d->imag[a]+=m;
            }
        }
    }
    memset(d->cachedBands,0,sizeof(d->cachedBands));
    const double low=25,high=20000;
    for(uint32_t k=1;k<FFT_N/2;k++){
        double hz=k*d->rate/FFT_N;
        if(hz<low || hz>=high) continue;
        int band=(int)(BAND_COUNT*log(hz/low)/log(high/low));
        if(band<0 || band>=BAND_COUNT) continue;
        float mag=4.0f/FFT_N*hypotf(d->real[k],d->imag[k]);
        d->cachedBands[band]=fmaxf(d->cachedBands[band],mag);
    }
}
int WaveEQDSPReadMeter(WaveEQDSP *d,float *peak,float *rms,float *bands){
    if(!d || !peak || !rms || !bands) return 0;
    *peak=atomic_load_explicit(&d->peak,memory_order_relaxed);
    *rms=atomic_load_explicit(&d->rms,memory_order_relaxed);
    if(!atomic_load_explicit(&d->spectrumEnabled,memory_order_acquire)){
        memset(bands,0,sizeof(d->cachedBands));
        return atomic_load_explicit(&d->frames,memory_order_relaxed)!=0;
    }
    int b=atomic_load_explicit(&d->published,memory_order_acquire);
    if(b>=0){
        uint32_t v=atomic_load_explicit(&d->version[b],memory_order_acquire);
        if(!(v&1) && (b!=d->cachedBlock || v!=d->cachedVersion)){
            for(uint32_t i=0;i<FFT_N;i++)
                d->real[i]=atomic_load_explicit(&d->samples[b][i],memory_order_relaxed)*d->window[i];
            // Discard a block if the audio thread started overwriting it.
            atomic_thread_fence(memory_order_acq_rel);
            if(v==atomic_load_explicit(&d->version[b],memory_order_acquire)){
                analyze(d);d->cachedBlock=b;d->cachedVersion=v;
            }
        }
    }
    memcpy(bands,d->cachedBands,sizeof(d->cachedBands));
    return atomic_load_explicit(&d->frames,memory_order_relaxed)!=0;
}
uint32_t WaveEQDSPFrames(WaveEQDSP *d){return atomic_load_explicit(&d->frames,memory_order_relaxed);}
int WaveEQDSPFault(WaveEQDSP *d){return atomic_load_explicit(&d->fault,memory_order_relaxed);}
static void coefficients(WaveEQDSP *d){
    if(d->fadeRemaining) return;
    uint32_t version=atomic_load(&d->configVersion);
    if((version&1)||version==d->appliedVersion) return;
    double v[FILTER_COUNT*5];
    for(int i=0;i<FILTER_COUNT*5;i++) v[i]=atomic_load(&d->config[i]);
    float level=atomic_load(&d->level);
    if(version!=atomic_load(&d->configVersion)) return;
    int changed=0;
    memcpy(d->oldFilter,d->filter,sizeof(d->filter));
    for(int i=0;i<FILTER_COUNT;i++){
        Filter *f=&d->filter[i]; double *p=v+i*5;
        if(f->b0==p[0] && f->b1==p[1] && f->b2==p[2] && f->a1==p[3] && f->a2==p[4]) continue;
        *f=(Filter){.b0=p[0],.b1=p[1],.b2=p[2],.a1=p[3],.a2=p[4]};
        changed=1;
    }
    if(changed && d->appliedVersion!=UINT32_MAX) d->fadeRemaining=d->fadeLength;
    d->renderTarget=level;
    d->appliedVersion=version;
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
static double runFilters(Filter *filters,double x,int ch){
    if(!isfinite(x)) x=0;
    for(int i=0;i<FILTER_COUNT;i++){
        Filter *f=&filters[i];
        if(f->b0==1 && f->b1==0 && f->b2==0 && f->a1==0 && f->a2==0) continue;
        double y=f->b0*x+f->z1[ch];
        f->z1[ch]=f->b1*x-f->a1*y+f->z2[ch];
        f->z2[ch]=f->b2*x-f->a2*y;
        if(!isfinite(y)||!isfinite(f->z1[ch])||!isfinite(f->z2[ch])){
            f->z1[ch]=f->z2[ch]=0; y=0;
        }
        x=y;
    }
    return x;
}
static float process(WaveEQDSP *d,float x,int ch){
    double y=runFilters(d->filter,x,ch);
    if(d->fadeRemaining){
        double t=1-(double)d->fadeRemaining/d->fadeLength;
        y=t*y+(1-t)*runFilters(d->oldFilter,x,ch);
    }
    return isfinite(y)?(float)fmax(-1e6,fmin(1e6,y)):0;
}
static float clip(float x){return fmaxf(-1,fminf(1,x));}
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
    readCompressor(d);
    readExciter(d);
    readSpace(d);
    readEcho(d);
    float target=d->renderTarget;
    float step=1.0f/(float)(d->rate*.008);
    float targetBalance=atomic_load_explicit(&d->balance,memory_order_relaxed);
    float width=atomic_load_explicit(&d->stereoWidth,memory_order_relaxed);
    float crossfeed=atomic_load_explicit(&d->stereoCrossfeed,memory_order_relaxed);
    if(ci!=2 || co!=2) d->lowSide=0;
    float peak=0; double sum=0;
    int limiter=atomic_load_explicit(&d->limiterEnabled,memory_order_acquire);
    float ceiling=atomic_load_explicit(&d->limiterCeiling,memory_order_relaxed);
    float minimumGain=1, minimumCompression=1;
    float loudnessTarget=atomic_load_explicit(&d->loudnessTarget,memory_order_relaxed);
    float boost=limiter?atomic_load_explicit(&d->boosterTarget,memory_order_relaxed):1;
    if(!limiter){d->limiterGain=1;d->reductionEnvelope=0;d->boosterGain=1;}
    int spectrum=atomic_load_explicit(&d->spectrumEnabled,memory_order_acquire);
    if(!spectrum){d->writeIndex=0; atomic_store_explicit(&d->published,-1,memory_order_release);}
    for(uint32_t f=0;f<ni;f++){
        float delta=target-d->currentLevel;
        d->currentLevel+=fmaxf(-step,fminf(step,delta));
        float l=readSample(in,f,0);
        float r=ci==2?readSample(in,f,1):l;
        // Track source power independently of master and per-app volume.
        if(loudnessTarget>0){
            float sl=isfinite(l)?fmaxf(-8,fminf(8,l)):0;
            float sr=isfinite(r)?fmaxf(-8,fminf(8,r)):0;
            float power=.5f*(sl*sl+sr*sr);
            d->loudnessPower+=d->loudnessAlpha*(power-d->loudnessPower);
            if(d->loudnessPower<1e-20f) d->loudnessPower=0;
        } else d->loudnessPower=0;
        float desired=1;
        if(loudnessTarget>0 && d->loudnessPower>loudnessTarget)
            desired=fmaxf(.12589254f,sqrtf(loudnessTarget/d->loudnessPower));
        float smooth=desired<d->loudnessGain?d->loudnessDown:(loudnessTarget>0?d->loudnessUp:d->loudnessDown);
        d->loudnessGain+=smooth*(desired-d->loudnessGain);
        if(fabsf(1-d->loudnessGain)<1e-6f && desired==1) d->loudnessGain=1;
        l*=d->loudnessGain;r*=d->loudnessGain;
        float bd=targetBalance-d->currentBalance;
        d->currentBalance+=fmaxf(-step,fminf(step,bd));
        d->currentWidth+=fmaxf(-d->stereoStep,fminf(d->stereoStep,width-d->currentWidth));
        d->currentCrossfeed+=fmaxf(-d->stereoStep,fminf(d->stereoStep,crossfeed-d->currentCrossfeed));
        for(int i=0;i<3;i++){
            float ramp=d->exciterStep*(i==2?3:1);
            float delta=d->exciterTarget[i]-d->exciterCurrent[i];
            d->exciterCurrent[i]+=fmaxf(-ramp,fminf(ramp,delta));
        }
        float left,right;
        if(co==1){
            left=right=excite(d,process(d,(l*.5f+r*.5f)*d->currentLevel,0),0);
        } else {
            left=process(d,l*d->currentLevel,0);
            right=process(d,r*d->currentLevel,1);
            if(!limiter){left=clip(left);right=clip(right);}
            if(ci==2){
                float mid=.5f*left+.5f*right, side=.5f*left-.5f*right;
                // Continuously track the low-frequency difference; subtract a bounded
                // portion for symmetric bass crossfeed without coloring centered audio.
                d->lowSide+=d->crossfeedAlpha*(side-d->lowSide);
                if(fabsf(d->lowSide)<1e-20f) d->lowSide=0;
                if(d->currentWidth!=1 || d->currentCrossfeed!=0){
                    float normalizer=1/fmaxf(1,d->currentWidth);
                    float widened=d->currentWidth*(side-d->currentCrossfeed*d->lowSide);
                    left=(mid+widened)*normalizer;
                    right=(mid-widened)*normalizer;
                }
            }
            left=excite(d,left,0);right=excite(d,right,1);
        }
        processSpace(d,&left,&right,co==1,d->currentLevel==0);
        processEcho(d,&left,&right,co==1,d->currentLevel==0);
        if(co==2){
            left*=1-fmaxf(0,d->currentBalance);
            right*=1+fminf(0,d->currentBalance);
        }
        if(d->currentLevel==0){
            memset(d->exciterState,0,sizeof(d->exciterState));
            left=right=0;
        }
        // Stereo-linked peak compressor. Hard knee, time-smoothed gain,
        // with a 20 ms wet/dry ramp for bypass. Makeup is before the limiter.
        float wetTarget=d->compressorEnabled?1:0;
        d->compressorWet+=fmaxf(-d->compressorStep,fminf(d->compressorStep,wetTarget-d->compressorWet));
        if(!limiter) d->currentMakeup=1;
        else {
            float makeup=d->compressorEnabled?d->compressorMakeup:1;
            d->currentMakeup+=fmaxf(-d->compressorStep,fminf(d->compressorStep,makeup-d->currentMakeup));
        }
        if(d->compressorWet>0){
            float p=fmaxf(fabsf(left),fabsf(right));
            float desired=p>d->compressorThreshold?powf(p/d->compressorThreshold,d->compressorExponent):1;
            float smooth=desired<d->compressorGain?d->compressorAttack:d->compressorRelease;
            d->compressorGain=desired+smooth*(d->compressorGain-desired);
            float reductionGain=1+d->compressorWet*(d->compressorGain-1);
            minimumCompression=fminf(minimumCompression,reductionGain);
            float gain=1+d->compressorWet*(d->compressorGain*d->currentMakeup-1);
            left*=gain;right*=gain;
        }else d->compressorGain=1;
        if(limiter){
            float bdGain=boost-d->boosterGain;
            d->boosterGain+=fmaxf(-d->boosterStep,fminf(d->boosterStep,bdGain));
            left*=d->boosterGain;right*=d->boosterGain;
            float p=fmaxf(fabsf(left),fabsf(right));
            float required=p>ceiling?ceiling/p:1;
            d->limiterGain=fminf(required,d->limiterGain+(1-d->limiterGain)*d->limiterRelease);
            minimumGain=fminf(minimumGain,d->limiterGain);
            left*=d->limiterGain;right*=d->limiterGain;
            left=fmaxf(-ceiling,fminf(ceiling,left));
            right=fmaxf(-ceiling,fminf(ceiling,right));
        }
        if(d->fadeRemaining) d->fadeRemaining--;
        left=clip(left);right=clip(right);
        writeSample(out,f,0,left);
        if(co==2) writeSample(out,f,1,right);
        peak=fmaxf(peak,fmaxf(fabsf(left),fabsf(right)));
        sum+=((double)left*left+(double)right*right)*.5;
        if(spectrum) capture(d,(left+right)*.5f);
    }
    float compression=-20*log10f(fmaxf(1e-12f,minimumCompression));
    d->compressorEnvelope=d->compressorEnabled?fmaxf(compression,d->compressorEnvelope*expf(-(float)ni/(float)(d->rate*.2))):0;
    atomic_store_explicit(&d->compressorReductionDB,d->compressorEnvelope,memory_order_relaxed);
    float reduction=limiter?-20*log10f(fmaxf(1e-12f,minimumGain)):0;
    d->reductionEnvelope=limiter?fmaxf(reduction,d->reductionEnvelope*expf(-(float)ni/(float)(d->rate*.2))):0;
    atomic_store_explicit(&d->reductionDB,d->reductionEnvelope,memory_order_relaxed);
    d->peakEnvelope=fmaxf(peak,d->peakEnvelope*expf(-(float)ni/(float)(d->rate*.25)));
    float alpha=1-expf(-(float)ni/(float)(d->rate*.15));
    d->rmsPower+=alpha*((float)(sum/ni)-d->rmsPower);
    atomic_store_explicit(&d->peak,d->peakEnvelope,memory_order_relaxed);
    atomic_store_explicit(&d->rms,sqrtf(fmaxf(0,d->rmsPower)),memory_order_relaxed);
    atomic_fetch_add_explicit(&d->frames,ni,memory_order_relaxed);
    return noErr;
}
OSStatus WaveEQInstallIO(AudioDeviceID dev,WaveEQDSP *d,AudioDeviceIOProcID *io){
    return AudioDeviceCreateIOProcID(dev,render,d,io);
}

OSStatus WaveEQDSPProcessStereo(WaveEQDSP *d,float *input,float *output,uint32_t frames){
    if(!d || !input || !output || input==output || !frames || frames>UINT32_MAX/(2*sizeof(float))) return -50;
    AudioBufferList in={.mNumberBuffers=1,.mBuffers={{.mNumberChannels=2,.mDataByteSize=frames*2*sizeof(float),.mData=input}}};
    AudioBufferList out={.mNumberBuffers=1,.mBuffers={{.mNumberChannels=2,.mDataByteSize=frames*2*sizeof(float),.mData=output}}};
    return render(0,NULL,&in,NULL,&out,NULL,d);
}
