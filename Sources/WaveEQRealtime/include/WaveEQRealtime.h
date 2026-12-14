#pragma once
#include <CoreAudio/CoreAudio.h>
#include <stdint.h>

typedef struct WaveEQDSP WaveEQDSP;
WaveEQDSP *WaveEQDSPCreate(double rate);
void WaveEQDSPDestroy(WaveEQDSP *dsp);
void WaveEQDSPConfigure(WaveEQDSP *dsp, const float *gains, float level);
// Up to twenty-three normalized biquads, five doubles each: b0,b1,b2,a1,a2. Single control writer.
void WaveEQDSPConfigureBiquads(WaveEQDSP *dsp, const double *coefficients, uint32_t count, float level);
#define WAVEEQ_SPECTRUM_BANDS 16
void WaveEQDSPSetSpectrumEnabled(WaveEQDSP *dsp, int enabled);
void WaveEQDSPSetBalance(WaveEQDSP *dsp, float balance);
// Width 0...1.5; low-frequency crossfeed 0...0.35. Unity/zero bypass.
void WaveEQDSPSetStereo(WaveEQDSP *dsp, float width, float crossfeed);
// Single control writer. Mixes 0...1, drive 1...4. Air bypassed below 24 kHz.
void WaveEQDSPSetExciter(WaveEQDSP *dsp,int enabled,float bass,float air,float drive);
// Single control writer. Times in milliseconds; threshold and makeup in dB.
void WaveEQDSPSetCompressor(WaveEQDSP *dsp,int enabled,float threshold,float ratio,float attack,float release,float makeup);
float WaveEQDSPCompressorReductionDB(WaveEQDSP *dsp);
// Algorithmic reverb: size, mix and damping in percent; decay seconds; pre-delay ms.
void WaveEQDSPSetSpace(WaveEQDSP *dsp,int enabled,float size,float decay,float mix,float damping,float preDelay);
// Echo: time in ms, feedback/mix/damping in percent, optional ping-pong.
void WaveEQDSPSetEcho(WaveEQDSP *dsp,int enabled,float time,float feedback,float mix,float damping,int pingPong);
// Attenuation-only source RMS leveling, target in dBFS.
void WaveEQDSPSetLoudness(WaveEQDSP *d,int enabled,float targetDB);
void WaveEQDSPSetLimiter(WaveEQDSP *dsp, int enabled, float ceiling);
float WaveEQDSPGainReductionDB(WaveEQDSP *dsp);
void WaveEQDSPSetBoosterDB(WaveEQDSP *dsp, float db);
// Call from one non-realtime thread only. Peak/RMS and spectrum are post-DSP.
int WaveEQDSPReadMeter(WaveEQDSP *dsp, float *peak, float *rms, float *bands);
// Offline test entry; never call concurrently with the device callback.
OSStatus WaveEQDSPProcessStereo(WaveEQDSP *dsp, float *input, float *output, uint32_t frames);
uint32_t WaveEQDSPFrames(WaveEQDSP *dsp);
int WaveEQDSPFault(WaveEQDSP *dsp);
OSStatus WaveEQInstallIO(AudioDeviceID device, WaveEQDSP *dsp, AudioDeviceIOProcID *io);
