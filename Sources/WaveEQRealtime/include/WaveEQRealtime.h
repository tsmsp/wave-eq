#pragma once
#include <CoreAudio/CoreAudio.h>
#include <stdint.h>

typedef struct WaveEQDSP WaveEQDSP;
WaveEQDSP *WaveEQDSPCreate(double rate);
void WaveEQDSPDestroy(WaveEQDSP *dsp);
void WaveEQDSPConfigure(WaveEQDSP *dsp, const float *gains, float level);
#define WAVEEQ_SPECTRUM_BANDS 16
void WaveEQDSPSetSpectrumEnabled(WaveEQDSP *dsp, int enabled);
void WaveEQDSPSetBalance(WaveEQDSP *dsp, float balance);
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
