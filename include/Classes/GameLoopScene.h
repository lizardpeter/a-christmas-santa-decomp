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
    BOOL bBGM_ON;  // +e8
    int nRoketSound;  // +ec
    BOOL bControlHelp;  // +f0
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
    BOOL bControlImg[3];  // +288
    BOOL bControlLeft;  // +28b
    BOOL bControlRight;  // +28c
    BOOL bControlRoket;  // +28d
    int nControlBtn;  // +290
    float fControlPower;  // +294
    BOOL bSantaShot;  // +298
    BOOL bSantaFly;  // +299
    BOOL bSantaFlyImg;  // +29a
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
    BOOL bGameControlLife[5];  // +2e4
    CGPoint pGameControlPoint[5];  // +2ec
    int nGameControlCommand[5];  // +314
}
+ (id)scene;
- (void)SaveOpenfeint;
- (void)SaveGameData;
- (CGPoint)GetDistancePos2:(CGPoint)a1 Angle:(float)a2 Distance:(double)a3;
- (CGPoint)GetDistancePos:(CGPoint)a1 Angle:(float)a2 Distance:(double)a3;
- (double)GetMagnitude:(CGPoint)a1 Pos2:(CGPoint)a2;
- (float)GetInnerProduct:(CGPoint)a1 Pos2:(CGPoint)a2;
- (float)GetPointAngle:(CGPoint)a1 Pos:(CGPoint)a2;
- (BOOL)CrushCircleToCircle:(CGPoint)a1 Radius:(float)a2 Pos2:(CGPoint)a3 Radius2:(float)a4;
- (BOOL)CrushPointToCircle:(CGPoint)a1 Pos2:(CGPoint)a2 Radius:(float)a3;
- (BOOL)CrushBoxToBox:(CGPoint)a1 width:(int)a2 height:(int)a3 pos2:(CGPoint)a4 width2:(int)a5 height2:(int)a6;
- (BOOL)CrushPointToBox:(CGPoint)a1 boxpos:(CGPoint)a2 width:(int)a3 height:(int)a4;
- (void)alertView:(id)a1 clickedButtonAtIndex:(int)a2;
- (void)ControlAcceleration;
- (void)ShowInputWindow;
- (void)mTestRoket2btn:(id)a1;
- (void)mTestRoket1btn:(id)a1;
- (void)mTestWing2btn:(id)a1;
- (void)mTestWing1btn:(id)a1;
- (void)TestInput7Btn:(id)a1;
- (void)TestInput6Btn:(id)a1;
- (void)TestInput5Btn:(id)a1;
- (void)TestInput4Btn:(id)a1;
- (void)TestInput3Btn:(id)a1;
- (void)TestInput2Btn:(id)a1;
- (void)TestInput1Btn:(id)a1;
- (void)TestBoosterBtn:(id)a1;
- (void)TestRunBtn:(id)a1;
- (void)GameNextBtn:(id)a1;
- (void)LaunchBtn:(id)a1;
- (void)ControlBtn:(id)a1;
- (void)HelpBtn:(id)a1;
- (void)ccTouchesEnded:(id)a1 withEvent:(id)a2;
- (void)ccTouchesMoved:(id)a1 withEvent:(id)a2;
- (void)ccTouchesBegan:(id)a1 withEvent:(id)a2;
- (void)ImsiDropDelete;
- (void)GameDebugPrint;
- (void)InsertSonicboom:(CGPoint)a1 Angle:(float)a2;
- (void)GameResultsLoop;
- (void)SantaFlyLoop;
- (void)MapObjectLoop;
- (void)GameUILoop;
- (void)GameMainLoop;
- (void)TestImg;
- (void)InitGameSanta;
- (void)ResetGameMap;
- (void)InitGameMap;
- (void)InitGameUI;
- (void)InitGameData;
- (void)InitGameControl;
- (void)GameTimer:(float)a1;
@end
