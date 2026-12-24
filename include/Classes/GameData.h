// Saved state shared by every scene. Original: globals of Classes/LoadingScene.m, written to disk as raw bytes.
// Field names are ours, from how the scenes use them; the original names of the fields are not recorded.
#pragma once
#include "platform/ios.h"

// bluewind_santa2_game.sav, 0x58 bytes
typedef struct GameSaveData {
    int nMoney;
    int nDay;            // 1 for the first flight, one more after each
    int bEnding;         // 0 until an ending has been shown
    int nMission[5];     // next goal of each mission: distance, height, speed, time, sliding distance
    int nUpgrade[7];     // bought levels, in the order of the upgrade screen; [4] wings, [5] rocket, [6] fuel
    float fBestSpeed;
    float fBestTime;
    float fBestDistance;
    float fBestHeight;
    float fBestSkid;
    int nSentDistance;   // best distance last sent to the leaderboard
    int nMark;           // set to 99 when it is 0 at start-up; nothing else in the game uses it
} GameSaveData;

// bluewind_santa_openfeint.sav, 0x10 bytes. The symbol says "new game", but it holds the achievement progress. Each
// counter is the number of the next achievement in its series, so a series unlocks strictly in order.
typedef struct OpenfeintSaveData {
    int nDistance;
    int nHeight;
    int nTime;
    int nAchievement;    // the ones for special flights
} OpenfeintSaveData;

// bluewind_santa2_option.sav, 8 bytes
typedef struct OptionSave {
    int bBGM;
    int bSFX;
} OptionSave;

@class CDAudioManager, CDSoundEngine;

#ifdef __cplusplus
extern "C" {
#endif
extern int _appState;  // sound start-up: 0 waiting for the audio manager, 1 loading buffers, 2 ready
extern CDAudioManager *am;
extern CDSoundEngine *soundEngine;
extern GameSaveData gGameSaveData;
extern OpenfeintSaveData gNewGameSaveData;
extern OptionSave gOptionSave;
extern int gbBestScore;
#ifdef __cplusplus
}
#endif
