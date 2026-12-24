// Saved state shared by every scene. Original: globals of Classes/LoadingScene.m, written to disk as raw bytes.
#pragma once

// bluewind_santa2_game.sav, 0x58 bytes. Fields are named as the code that uses them is reconstructed.
typedef struct GameSaveData {
    int unknown0[2];
    int bEnding;       // 0 until the good ending has been shown (SantaFlyLoop, 777 distance)
    int unknownC[19];
} GameSaveData;

// bluewind_santa_openfeint.sav, 0x10 bytes. The symbol is "new game" data; it holds the OpenFeint progress.
typedef struct OpenfeintSaveData {
    int unknown0[3];
    int nAchievement;  // achievements are unlocked strictly in order: the number of the next one
} OpenfeintSaveData;

#ifdef __cplusplus
extern "C" {
#endif
extern GameSaveData gGameSaveData;
extern OpenfeintSaveData gNewGameSaveData;
#ifdef __cplusplus
}
#endif
