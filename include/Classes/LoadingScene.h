// Start-up: the loading screen, sound loading and saved data. Original: Classes/LoadingScene.m.
#pragma once
#include "cocos2d/cocos2d.h"

// Variable names, types and order are the original's (Objective-C metadata). Trailing comments: instance offsets.
@interface Loading : Layer
{
    int nFrames;  // +98
}
+ (id)scene;
- (void)NewOpenfeintData;
- (void)NewGameData;
- (void)NewOption;
- (void)LoadOpenfeintData;
- (void)LoadGameData;
- (void)LoadOptionData;
- (void)setUpAudioManager:(id)a1;
- (void)backgroundMusicFinished;
- (void)loadSoundBuffers:(id)a1;
- (void)GameSoundInit;
- (void)LoadingTimer:(float)a1;
@end
