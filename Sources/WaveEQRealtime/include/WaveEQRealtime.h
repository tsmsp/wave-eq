#pragma once
#include <CoreAudio/CoreAudio.h>
#include <stdint.h>

typedef struct WaveEQDSP WaveEQDSP;
WaveEQDSP *WaveEQDSPCreate(double rate);
void WaveEQDSPDestroy(WaveEQDSP *dsp);
void WaveEQDSPConfigure(WaveEQDSP *dsp, const float *gains, float level);
uint32_t WaveEQDSPFrames(WaveEQDSP *dsp);
int WaveEQDSPFault(WaveEQDSP *dsp);
OSStatus WaveEQInstallIO(AudioDeviceID device, WaveEQDSP *dsp, AudioDeviceIOProcID *io);
