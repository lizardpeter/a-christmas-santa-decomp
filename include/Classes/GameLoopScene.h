// The flight itself: launching, flying, landing and the results. Original: Classes/GameLoopScene.mm.
#pragma once
#include "cocos2d/cocos2d.h"

// Variable names, types and order are the original's (Objective-C metadata). Trailing comments: instance offsets.
@interface GameLoop : Layer
{
    UITextField *infoField;  // +98
    int nInputType;  // +9c
    float fStartHeight;  // +a0
    Label *laGameInfo[15];  // +a4
    int nTextPrint;  // +e0
    int nGameInfotextCnt;  // +e4
    char bBGM_ON;  // +e8
    int nRoketSound;  // +ec
    char bControlHelp;  // +f0
    float fGameWaitTime;  // +f4
    Label *laGameInfo2[4];  // +f8
    float fGameFlyTime;  // +108
    CGPoint GameInfoPos[2];  // +10c
    CGPoint GameBgmap[2];  // +11c
    int nGameMode;  // +12c
    int nGameAniFrames;  // +130
    int nGameResultsFrames;  // +134
    CGPoint GameResultsPos;  // +138
    int nGameDropType;  // +140
    int nDecelerateSpeed;  // +144
    int nGameDropSlideNow;  // +148
    int nGameDropSlideCnt;  // +14c
    int nLauncherFrames;  // +150
    int nStartingFrames;  // +154
    CGPoint LauncherPos;  // +158
    double LauncherMag;  // +160
    float LauncherAngle;  // +168
    CGPoint LauncherBtnPos;  // +16c
    CGPoint SantaStartingPos;  // +174
    CGPoint GameuiBoardPos;  // +17c
    CGPoint GameuiSpeedPos;  // +184
    CGPoint GameuiHeightPos;  // +18c
    CGPoint pSantaView;  // +194
    CGPoint pSantaWorld;  // +19c
    CGPoint pWorldXY;  // +1a4
    int nWingLev;  // +1ac
    int nRoketLev;  // +1b0
    int nRoketFrames;  // +1b4
    char SantaPartsBe[8];  // +1b8
    CGPoint SantaPartsPos[8];  // +1c0
    double SantaPartsMag[8];  // +200
    float SantaPartsAngle[8];  // +240
    CGSize cgsControl;  // +260
    CGSize cgsRoket;  // +268
    CGPoint cgpControl[3];  // +270
    char bControlImg[3];  // +288
    char bControlLeft;  // +28b
    char bControlRight;  // +28c
    char bControlRoket;  // +28d
    int nControlBtn;  // +290
    float fControlPower;  // +294
    char bSantaShot;  // +298
    char bSantaFly;  // +299
    char bSantaFlyImg;  // +29a
    float fGameSpeed;  // +29c
    float fGameBestSpeed;  // +2a0
    float fGameStartSpeed;  // +2a4
    float fGameSpeedLimit;  // +2a8
    float fGameAngle;  // +2ac
    float fGameAcceleratedBasis;  // +2b0
    float fGameAcceleration;  // +2b4
    float fGameGravity;  // +2b8
    float fGameAir;  // +2bc
    float fRoketPower;  // +2c0
    float fCrashAcceleration;  // +2c4
    float fRoketOilLimit;  // +2c8
    float fRoketRemainingOil;  // +2cc
    float fGameDistance;  // +2d0
    float fGameHeight;  // +2d4
    float fGameBestHeight;  // +2d8
    float fGameSkiddedDistance;  // +2dc
    int nGameControlCnt;  // +2e0
    char bGameControlLife[5];  // +2e4
    CGPoint pGameControlPoint[5];  // +2ec
    int nGameControlCommand[5];  // +314
}
- (void)SantaFlyLoop;
- (void)ControlAcceleration;
- (BOOL)CrushPointToBox:(CGPoint)pos boxpos:(CGPoint)boxpos width:(int)width height:(int)height;
- (BOOL)CrushBoxToBox:(CGPoint)pos width:(int)width height:(int)height pos2:(CGPoint)pos2 width2:(int)width2 height2:(int)height2;
- (BOOL)CrushPointToCircle:(CGPoint)pos Pos2:(CGPoint)pos2 Radius:(float)radius;
- (BOOL)CrushCircleToCircle:(CGPoint)pos Radius:(float)radius Pos2:(CGPoint)pos2 Radius2:(float)radius2;
- (float)GetPointAngle:(CGPoint)from Pos:(CGPoint)to;
- (float)GetInnerProduct:(CGPoint)a Pos2:(CGPoint)b;
- (double)GetMagnitude:(CGPoint)a Pos2:(CGPoint)b;
- (CGPoint)GetDistancePos:(CGPoint)pos Angle:(float)angle Distance:(double)distance;
- (CGPoint)GetDistancePos2:(CGPoint)pos Angle:(float)angle Distance:(double)distance;
- (void)SaveGameData;
- (void)SaveOpenfeint;
@end
