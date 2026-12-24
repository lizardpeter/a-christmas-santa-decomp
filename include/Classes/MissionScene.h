// Mission goals and rewards between flights. Original: Classes/MissionScene.mm.
#pragma once
#include "cocos2d/cocos2d.h"

// Variable names, types and order are the original's (Objective-C metadata). Trailing comments: instance offsets.
@interface Mission : Layer
{
    BOOL bMissionClear;  // +96
    int nAddMoney;  // +98
    BOOL bFirstMoney;  // +9c
    int nFrames;  // +a0
    int nMissionGoal[5];  // +a4
    int nMissionMoney[5];  // +b8
}
+ (id)scene;
- (void)SaveGameData;
- (void)MissionNextBtn:(id)a1;
- (void)NowMoney;
- (void)PrintMoney:(int)a1 PosY:(int)a2 z:(int)a3;
- (void)MissionSetup2;
- (void)MissionSetup;
- (void)NextMission;
- (void)MissionCehk;
- (void)MissionTimer:(float)a1;
@end
