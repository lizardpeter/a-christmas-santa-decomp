// Faithful reconstruction of Classes/GameLoopScene.mm (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameLoopScene.h"
#include "Classes/GameData.h"
#include "Classes/EndingScene.h"
#include "Classes/MissionScene.h"
#include "OpenFeint/OpenFeint.h"
#include "Drawing.h"

extern "C" float cpvlengthsq(CGPoint v);  // Chipmunk/src/cpVect.c

static const double kDegToRad = M_PI / 180.0;

static const int CLOUDS = 70, GROUNDS = 8, MOUNTAINS = 3, TREES = 14, SONICBOOMS = 10, DROPSNOWS = 12, TOUCHES = 5;
typedef struct MapObject { float fSpeed; CGPoint pos; } MapObject;
typedef struct MapDropsnow { int nTag; CGPoint pos; } MapDropsnow;
typedef struct MapSonicboom { BOOL bLife; float fAngle; int nFrames; CGPoint pos; } MapSonicboom;

MapSonicboom gMapSonicboom[SONICBOOMS];
MapDropsnow gMapDropsnow[DROPSNOWS];
MapObject gMapTree[TREES];
MapObject gMapMountain[MOUNTAINS];
MapObject gMapGround[GROUNDS];
MapObject gMapCloud[98];  // 70 are used

static NSString *const kSonicboom[3][4] = {
    { @"fire_lev1_cloud_2.png", @"fire_lev1_cloud_3.png", @"fire_lev1_cloud_4.png", @"fire_lev1_cloud_5.png" },
    { @"fire_lev2_cloud_2.png", @"fire_lev2_cloud_3.png", @"fire_lev2_cloud_4.png", @"fire_lev2_cloud_5.png" },
    { @"fire_lev3_cloud_2.png", @"fire_lev3_cloud_3.png", @"fire_lev3_cloud_4.png", @"fire_lev3_cloud_5.png" },
};

typedef struct Achievement { float fGoal; NSString *achievementId; } Achievement;
static const Achievement kDistanceAchievements[3] = { { 1000, @"97883" }, { 1500, @"97893" }, { 2000, @"97903" } };
static const Achievement kHeightAchievements[3] = { { 100, @"97913" }, { 150, @"97923" }, { 200, @"97933" } };
static const Achievement kTimeAchievements[3] = { { 100, @"97943" }, { 150, @"97953" }, { 200, @"97963" } };

@implementation GameLoop

// ---- Helpers for blocks the original repeats in place

// Where part n of Santa goes: its offset from the body, kept as distance and angle so that it turns with him
static void SetPartAt(GameLoop *self, int n, CGPoint pos)
{
    self->SantaPartsPos[n] = pos;
    self->SantaPartsMag[n] = [self GetMagnitude:self->pSantaView Pos2:self->SantaPartsPos[n]];
    self->SantaPartsAngle[n] = [self GetPointAngle:self->pSantaView Pos:self->SantaPartsPos[n]];
}

static void SetPart(GameLoop *self, int n, float dx, float dy)
{
    SetPartAt(self, n, CGPointMake(self->pSantaView.x + dx, self->pSantaView.y + dy));
}

static Sprite *AddPart(GameLoop *self, int n, NSString *file, float dx, float dy, int tag)
{
    SetPart(self, n, dx, dy);
    CGPoint pos = [self GetDistancePos:self->pSantaView Angle:self->SantaPartsAngle[n] Distance:self->SantaPartsMag[n]];
    Sprite *sprite = [Sprite spriteWithFile:file];
    [sprite setPosition:pos];
    [self addChild:sprite z:6 tag:tag];
    return sprite;
}

static void AddWings(GameLoop *self)
{
    static const CGPoint kOffset[6] = { { -15, -6 }, { -12, -34 }, { -29, -45 }, { -13, -28 }, { -7, -32 }, { -17, -36 } };
    static NSString *const kFile[6] = { @"side_char_0_arm.png", @"side_char_1_arm.png", @"side_char_2_arm.png",
                                        @"side_char_3_arm.png", @"side_char_4_arm.png", @"side_char_5_arm.png" };
    int n = self->nWingLev;
    if (n >= 0 && n <= 5)
        AddPart(self, 1, kFile[n], kOffset[n].x, kOffset[n].y, 120);
}

static const CGPoint kFlameOffset[5] = { { -20, 14 }, { -20, 12 }, { -20, 13 }, { -20, 14 }, { -18, 16 } };

static void AddRoket(GameLoop *self)
{
    static const CGPoint kOffset[5] = { { -18, 14 }, { -18, 12 }, { -18, 12 }, { -21, 14 }, { -18, 16 } };
    static NSString *const kFile[5] = { @"side_char_1_roket.png", @"side_char_2_roket.png", @"side_char_3_roket.png",
                                        @"side_char_4_roket.png", @"side_char_5_roket.png" };
    static NSString *const kEnergy[5] = { @"side_char_1_roket_energy.png", @"side_char_2_roket_energy.png",
        @"side_char_3_roket_energy.png", @"side_char_4_roket_energy.png", @"side_char_5_roket_energy.png" };
    int n = self->nRoketLev - 1;
    if (n < 0 || n > 4)
        return;
    AddPart(self, 2, kFile[n], kOffset[n].x, kOffset[n].y, 130);
    AddPart(self, 3, kEnergy[n], kFlameOffset[n].x, kFlameOffset[n].y, 140);
}

static void SetFlame(GameLoop *self)
{
    int n = self->nRoketLev - 1;
    if (n >= 0 && n <= 4) {
        SetPart(self, 4, kFlameOffset[n].x, kFlameOffset[n].y);
    } else {
        self->SantaPartsMag[4] = [self GetMagnitude:self->pSantaView Pos2:self->SantaPartsPos[4]];
        self->SantaPartsAngle[4] = [self GetPointAngle:self->pSantaView Pos:self->SantaPartsPos[4]];
    }
}

// Turns a part with Santa. The parts hang 40 above pSantaView, his feet.
static void TurnPart(GameLoop *self, int n, int tag)
{
    CocosNode *node = [self getChildByTag:tag];
    CGPoint pos = [self GetDistancePos:CGPointMake(self->pSantaView.x, self->pSantaView.y + 40.0f)
                                 Angle:self->SantaPartsAngle[n] Distance:self->SantaPartsMag[n]];
    [node setRotation:self->fGameAngle];
    [node setPosition:pos];
}

static Sprite *ReplaceFace(GameLoop *self, NSString *file)
{
    [self removeChild:[self getChildByTag:110] cleanup:YES];
    CGPoint pos = [self GetDistancePos:self->pSantaView Angle:self->SantaPartsAngle[0] Distance:self->SantaPartsMag[0]];
    Sprite *sprite = [Sprite spriteWithFile:file];
    [sprite setPosition:pos];
    [self addChild:sprite z:6 tag:110];
    return sprite;
}

static void MoveSled(GameLoop *self, CocosNode *sled, double distance)
{
    CGPoint pos = [self GetDistancePos2:self->LauncherPos Angle:self->LauncherAngle Distance:distance];
    [sled setPosition:pos];
    self->LauncherPos = pos;
}

static void AddLauncherFire(GameLoop *self, NSString *fire, NSString *effect)
{
    Sprite *sprite = [Sprite spriteWithFile:fire];
    [sprite setPosition:CGPointMake(self->LauncherPos.x - 157, self->LauncherPos.y - 90)];
    [self addChild:sprite z:8 tag:2102];
    sprite = [Sprite spriteWithFile:effect];
    [sprite setPosition:CGPointMake(self->LauncherPos.x - 104, self->LauncherPos.y - 53)];
    [self addChild:sprite z:8 tag:2104];
}

static void RemoveLauncherFire(GameLoop *self)
{
    [self removeChild:[self getChildByTag:2102] cleanup:YES];
    [self removeChild:[self getChildByTag:2104] cleanup:YES];
}

// How far right on the screen Santa is pushed by his speed, 0 to 60
static int SpeedOffset(float fSpeed)
{
    int n = fSpeed / 5.0f;
    return n < 0 ? 0 : n > 60 ? 60 : n;
}

static NSString *const kFire[3][6] = {
    { @"fire_lev1_1.png", @"fire_lev1_2.png", @"fire_lev1_3.png", @"fire_lev1_4.png", @"fire_lev1_5.png", @"fire_lev1_6.png" },
    { @"fire_lev2_1.png", @"fire_lev2_2.png", @"fire_lev2_3.png", @"fire_lev2_4.png", @"fire_lev2_5.png", @"fire_lev2_6.png" },
    { @"fire_lev3_1.png", @"fire_lev3_2.png", @"fire_lev3_3.png", @"fire_lev3_4.png", @"fire_lev3_5.png", @"fire_lev3_6.png" },
};
static const CGPoint kFireOffset[3] = { { -87, 15 }, { -90, 13 }, { -135, 14 } };

// Image 1 to 6 of the rocket's fire
static Sprite *AddFire(GameLoop *self, int nImage)
{
    int n = self->nRoketLev < 3 ? self->nRoketLev - 1 : 2;
    [self removeChild:[self getChildByTag:150] cleanup:YES];
    return AddPart(self, 5, kFire[n][nImage - 1], kFireOffset[n].x, kFireOffset[n].y, 150);
}

static void BurnRoket(GameLoop *self)
{
    static NSString *const kEffect[4] = { @"fire_lev1_effect_1.png", @"fire_lev1_effect_2.png", @"fire_lev1_effect_3.png",
                                          @"fire_lev1_effect_4.png" };
    int nFrame = self->nRoketFrames;
    if (nFrame >= 0 && nFrame <= 4)
        [self removeChild:[self getChildByTag:151] cleanup:YES];
    if (nFrame >= 0 && nFrame <= 3) {
        SetPart(self, 6, -55, 9);
        CGPoint pos = [self GetDistancePos:self->pSantaView Angle:self->SantaPartsAngle[6] Distance:self->SantaPartsMag[6]];
        Sprite *sprite = [Sprite spriteWithFile:kEffect[nFrame]];
        [sprite setPosition:pos];
        [sprite setOpacity:150];
        [self addChild:sprite z:6 tag:151];
    }
    if (nFrame == 3 || nFrame == 4)
        self->nRoketFrames++;

    if (self->nRoketLev < 1 || self->nRoketLev > 5 || nFrame < 0 || nFrame > 2)
        return;
    int n = self->nRoketLev < 3 ? self->nRoketLev - 1 : 2;
    Sprite *fire = AddFire(self, nFrame + 1);
    if (nFrame == 0) {
        // the sonic boom starts nearer to Santa than the fire
        static const CGPoint kBoom[3] = { { 11, 15 }, { 4, 13 }, { 36, 12 } };
        SetPartAt(self, 7, CGPointMake(self->pSantaView.x + kFireOffset[n].x + kBoom[n].x, self->pSantaView.y + kBoom[n].y));
        CGPoint pos = [self GetDistancePos:self->pSantaView Angle:self->SantaPartsAngle[7] Distance:self->SantaPartsMag[7]];
        [self InsertSonicboom:pos Angle:self->fGameAngle];
    } else if (nFrame == 2) {
        [fire runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:
            [Animation animationWithName:@"Roket Ani" delay:0.1f images:kFire[n][2], kFire[n][3], kFire[n][4], kFire[n][3], nil]]]];
    }
    self->nRoketFrames++;
}

static void ShakeCamera(GameLoop *self, float y, float fHeight)
{
    [[self camera] setEyeX:160.0f eyeY:y eyeZ:fHeight / 1.1566f];
    [[self camera] setCenterX:160.0f centerY:y centerZ:0.0f];
    [[self camera] setUpX:0.0f upY:1.0f upZ:0.0f];
}

static NSString *const kSnowEffect[6] = { @"map_dorpsnow_effect_01.png", @"map_dorpsnow_effect_02.png", @"map_dorpsnow_effect_03.png",
                                          @"map_dorpsnow_effect_04.png", @"map_dorpsnow_effect_05.png", @"map_dorpsnow_effect_06.png" };

static void AddSnow(GameLoop *self, NSString *file, float y, int tag)
{
    Sprite *sprite = [Sprite spriteWithFile:file];
    [sprite setPosition:CGPointMake(self->pSantaView.x, y)];
    [self addChild:sprite z:9 tag:tag];
}

static void AddDropsnow(GameLoop *self, NSString *file, int i)
{
    Sprite *sprite = [Sprite spriteWithFile:file];
    [sprite setPosition:CGPointMake(gMapDropsnow[i].pos.x - self->pWorldXY.x, gMapDropsnow[i].pos.y)];
    [self addChild:sprite z:9 tag:gMapDropsnow[i].nTag];
}

// Touch commands: 1 left, 2 right, 3 rocket, 0 none
static int CommandAt(GameLoop *self, CGPoint pos)
{
    if ([self CrushBoxToBox:pos width:2 height:2 pos2:self->cgpControl[0] width2:self->cgsControl.width height2:self->cgsControl.height])
        return 1;
    if ([self CrushBoxToBox:pos width:2 height:2 pos2:self->cgpControl[1] width2:self->cgsControl.width height2:self->cgsControl.height])
        return 2;
    if ([self CrushBoxToBox:pos width:2 height:2 pos2:self->cgpControl[2] width2:self->cgsRoket.width height2:self->cgsRoket.height])
        return 3;
    return 0;
}

static BOOL *CommandFlag(GameLoop *self, int nCommand)
{
    return nCommand == 1 ? &self->bControlLeft : nCommand == 2 ? &self->bControlRight : &self->bControlRoket;
}

static void Press(GameLoop *self, int nCommand)
{
    static NSString *const kFile[3] = { @"game_control_left_o.png", @"game_control_right_o.png", @"game_control_roket_o.png" };
    if (nCommand < 1 || nCommand > 3)
        return;
    int n = nCommand - 1;
    *CommandFlag(self, nCommand) = YES;
    if (!self->bControlImg[n]) {
        Sprite *sprite = [Sprite spriteWithFile:kFile[n]];
        [sprite setPosition:self->cgpControl[n]];
        [self addChild:sprite z:10 tag:1010 + n];
        self->bControlImg[n] = YES;
    }
    if (nCommand != 3)
        self->fControlPower = 0.0f;
}

static void Release(GameLoop *self, int nCommand)
{
    if (nCommand < 1 || nCommand > 3 || !*CommandFlag(self, nCommand))
        return;
    int n = nCommand - 1;
    if (self->bControlImg[n]) {
        [self removeChild:[self getChildByTag:1010 + n] cleanup:YES];
        self->bControlImg[n] = NO;
    }
    *CommandFlag(self, nCommand) = NO;
}

// The remembered touch closest to pos, or a number above TOUCHES when none is closer than *nNearest
static int NearestTouch(GameLoop *self, CGPoint pos, int *nNearest)
{
    int nSlot = 10;
    for (int i = 0; i < TOUCHES; i++) {
        if (!self->bGameControlLife[i])
            continue;
        float f = fabsf(pos.x - self->pGameControlPoint[i].x) + fabsf(pos.y - self->pGameControlPoint[i].y);
        if (f < *nNearest) {
            *nNearest = f;
            nSlot = i;
        }
    }
    return nSlot;
}

static void AddResult(GameLoop *self, NSString *format, int value, int y)
{
    AddDigits(self, format, value < 100000 ? value : 99999, 340, 11, y, 10);
}

static void UnlockNext(GameLoop *self, int *nNext, float fBest, const Achievement *achievements)
{
    if (*nNext >= 1 && *nNext <= 3 && fBest >= achievements[*nNext - 1].fGoal) {
        [OFAchievementService unlockAchievement:achievements[*nNext - 1].achievementId];
        (*nNext)++;
        [self SaveOpenfeint];
    }
}

// 00004474
+ (id)scene
{
    Scene *scene = [Scene node];
    [scene addChild:[GameLoop node]];
    return scene;
}

// 000044D0
- (void)dealloc
{
    [am pauseBackgroundMusic];
    [super dealloc];
}

// 00004530
- (void)GameTimer:(float)dt
{
    if (_appState == 2 && bBGM_ON) {
        am = [CDAudioManager sharedManager];
        soundEngine = [am soundEngine];
        if (![am isBackgroundMusicPlaying]) {
            if (gOptionSave.bBGM) {
                [[am backgroundMusic] setVolume:0.8f];
                [am playBackgroundMusic:@"BGM_GAME2.mp3" loop:YES];
            }
        } else if (!gOptionSave.bBGM) {
            [am pauseBackgroundMusic];
        }
    }

    if (bSantaFly)
        [self SantaFlyLoop];
    [self MapObjectLoop];
    [self GameUILoop];
    [self GameMainLoop];
    if (!bSantaFly)
        return;

    // steering: the longer a button is held, the faster Santa turns
    if (bControlLeft) {
        if (fGameAngle > -90.0f)
            fGameAngle -= fControlPower;
        if (fGameAngle < -90.0f)
            fGameAngle = -90.0f;
        [self ControlAcceleration];
    } else if (bControlRight) {
        if (fGameAngle < 90.0f)
            fGameAngle += fControlPower;
        if (fGameAngle > 90.0f)
            fGameAngle = 90.0f;
        [self ControlAcceleration];
    }
    if (bControlRoket && fRoketRemainingOil > 0.0f) {
        fRoketRemainingOil -= 1.0f;
        fGameSpeed = fGameSpeed + fRoketPower < fGameSpeedLimit ? fGameSpeed + fRoketPower : fGameSpeedLimit;
    }
}

// 000048F4
- (void)ResetGameMap
{
    for (int i = 0; i < CLOUDS; i++) {
        CocosNode *node = [self getChildByTag:3000 + i];
        gMapCloud[i].pos.x = pWorldXY.x + rand() % 600;
        gMapCloud[i].pos.y = rand() % 9000 + 100;
        [node setPosition:gMapCloud[i].pos];
    }
    for (int i = 0; i < GROUNDS; i++) {
        CocosNode *node = [self getChildByTag:3500 + i];
        gMapGround[i].pos = CGPointMake(121 + 240 * i, 18);
        [node setPosition:gMapGround[i].pos];
    }
}

// 00004A8C
- (void)TestImg
{
}

// 00004A90
- (void)SantaFlyLoop
{
    float fAngle = fabsf(fGameAngle);

    fGameSpeed -= fGameAir;
    if (fGameSpeed > fGameBestSpeed)
        fGameBestSpeed = fGameSpeed;
    if (fGameHeight > fGameBestHeight)
        fGameBestHeight = fGameHeight;

    // diving gains speed, climbing loses it unless the rocket is burning
    float fChange = fAngle / 14.0f * fGameAcceleratedBasis;
    if (fGameAngle >= 0.0f)
        fGameSpeed += fChange * (fGameAcceleration + 2.5);
    else if (bControlRoket && fRoketRemainingOil > 0.0f)
        fGameSpeed += fChange * -2.0f;
    else
        fGameSpeed -= fChange * (5.0 - fGameAcceleration);

    // gravity weakens with speed, in five steps
    float fRest = 300.0f - fGameSpeed;
    double dDrop;
    if (fGameSpeed > 200.0f)
        dDrop = (fRest + fRest / -1.2) / 300.0;
    else if (fGameSpeed > 100.0f)
        dDrop = (fRest + fRest / -1.35) / 300.0;
    else if (fGameSpeed > 30.0f)
        dDrop = (fRest + fRest / -1.3) / 300.0;
    else if (fGameSpeed > 10.0f)
        dDrop = (fRest + fRest / -1.4) / 300.0;
    else
        dDrop = (fRest + fRest / -1.8) / 300.0;
    if (fGameSpeed < 0.0f)
        fGameSpeed = 0.0f;
    float fGravity = dDrop * fGameGravity;

    if (fGameSpeed > fGameSpeedLimit)
        fGameSpeed = fGameSpeedLimit;

    float fStep = fGameSpeed / 1200.0f / 100.0f;
    float fVertical = fStep * (fAngle * 1.1);
    float fHorizontal = fStep * ((90.0f - fAngle) * 1.1);
    fGameDistance += fHorizontal;

    if (gNewGameSaveData.nAchievement == 5 && fGameDistance >= 777.0f) {
        [OFAchievementService unlockAchievement:@"98013"];
        gNewGameSaveData.nAchievement++;
        [self SaveOpenfeint];
    }
    if (gGameSaveData.bEnding == 0 && fGameDistance >= 777.0f) {
        Scene *scene = [Scene node];
        [scene addChild:[Ending node]];
        [[Director sharedDirector] replaceScene:scene];
    }

    fGameFlyTime += 0.065;

    if (fGameAngle >= 0.0f)
        fGameHeight += fVertical * -5.0f;
    else
        fGameHeight += fVertical * 5.0f;

    // stalled while pointing almost straight up: fall faster and faster
    if (fGameAngle < -80.0f && fGameSpeed <= 0.0f) {
        fCrashAcceleration += fGravity / 60.0f;
        if (fCrashAcceleration > fGravity)
            fCrashAcceleration = fGravity;
    } else {
        fCrashAcceleration = 0.0f;
    }

    if (bControlRoket && fGameAngle < 0.0f && fRoketRemainingOil > 0.0f) {
        if (fGameAngle < -15.0f)
            fGameHeight += fGravity / -5.0f;
        else
            fGameHeight += fGravity / -3.0f;
    } else {
        fGameHeight -= fGravity;
        fGameHeight -= fCrashAcceleration;
    }

    if (fGameHeight < -0.04)
        fGameHeight = -0.04f;
    if (fGameHeight < 0.0f) {
        if (gNewGameSaveData.nAchievement == 3 && bControlRoket && fGameSpeed > fGameSpeedLimit - 5.0f) {
            [OFAchievementService unlockAchievement:@"97993"];
            gNewGameSaveData.nAchievement++;
            [self SaveOpenfeint];
        }
        if (gNewGameSaveData.nAchievement == 4 && fGameAngle > 34.0f && fGameAngle < 36.0f
            && fGameSpeed > fGameSpeedLimit - 5.0f && fGameSpeed > 220.0f) {
            [OFAchievementService unlockAchievement:@"98003"];
            gNewGameSaveData.nAchievement++;
            [self SaveOpenfeint];
        }

        bSantaFly = NO;
        bControlRoket = NO;
        nGameMode = 4;
        nGameAniFrames = 0;
        if (fGameSpeed < 50.0f) {
            nGameDropType = 1;
        } else if (fGameAngle >= -60.0f && fGameAngle <= 60.0f) {
            nDecelerateSpeed = fGameSpeed / 10.0f;
            nGameDropSlideNow = 0;
            nGameDropSlideCnt = fGameSpeed / 20.0f;
            if (nGameDropSlideCnt > 10)
                nGameDropSlideCnt = 10;
            nGameDropType = 3;
        } else {
            nGameDropType = 2;
        }

        [[self getChildByTag:1000] setVisible:NO];
        [[self getChildByTag:1010] setVisible:NO];
        [[self getChildByTag:1001] setVisible:NO];
        [[self getChildByTag:1011] setVisible:NO];
        [[self getChildByTag:1002] setVisible:NO];
        [[self getChildByTag:1012] setVisible:NO];
        bBGM_ON = NO;
        [am pauseBackgroundMusic];

        if (gNewGameSaveData.nAchievement == 1 && fGameDistance < 2.0f) {
            [OFAchievementService unlockAchievement:@"97973"];
            gNewGameSaveData.nAchievement++;
            [self SaveOpenfeint];
        }
    }
}

// 00005784
- (void)GameDebugPrint
{
    // developer read-out, in Korean; never called
    if (nTextPrint >= 0) {
        nTextPrint--;
        return;
    }
    [laGameInfo[0] setString:[NSString stringWithFormat:@"최대속력 : %.2f", fGameSpeedLimit]];     // top speed
    [laGameInfo[1] setString:[NSString stringWithFormat:@"가속도 : %.2f", fGameAcceleration]];      // acceleration
    [laGameInfo[2] setString:[NSString stringWithFormat:@"출발속도 : %.2f", fGameStartSpeed]];      // launch speed
    [laGameInfo[3] setString:[NSString stringWithFormat:@"공기저항 : %.2f", fGameAir]];             // air resistance
    [laGameInfo[5] setString:[NSString stringWithFormat:@"산타각 : %.2f", fGameAngle]];             // Santa's angle
    [laGameInfo[6] setString:[NSString stringWithFormat:@"높이 : %.3f", fGameHeight]];              // height
    [laGameInfo[7] setString:[NSString stringWithFormat:@"SantaView : x%.1f y%.1f", pSantaView.x, pSantaView.y]];
    [laGameInfo[8] setString:[NSString stringWithFormat:@"SantaWorld : x%.1f y%.1f", pSantaWorld.x, pSantaWorld.y]];
    [laGameInfo[9] setString:[NSString stringWithFormat:@"WorldXY : x%.1f y%.1f", pWorldXY.x, pWorldXY.y]];
    [laGameInfo[10] setString:[NSString stringWithFormat:@"로켓 파워 : %.1f", fRoketPower]];        // rocket power
    [laGameInfo[13] setString:[NSString stringWithFormat:@"미끄러진 : %.3f", fGameSkiddedDistance]];  // slid
    [laGameInfo[14] setString:[NSString stringWithFormat:@"오일량 : %.0f", fRoketRemainingOil]];    // fuel
    nTextPrint = 5;
}

// 00005C08
- (void)ImsiDropDelete
{
    // "imsi" is Korean for temporary: remove the snow thrown up by the last landing
    if (nGameDropType == 1 || nGameDropType == 2) {
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
    } else if (nGameDropType == 3) {
        for (int i = 0; i < DROPSNOWS; i++)
            [self removeChild:[self getChildByTag:gMapDropsnow[i].nTag] cleanup:YES];
    }
}

// 00005CF0
- (void)ccTouchesBegan:(id)touches withEvent:(id)event
{
    if (!bSantaFly)
        return;
    NSArray *all = [touches allObjects];
    for (unsigned int i = 0; i < [touches count]; i++) {
        UITouch *touch = [all objectAtIndex:i];
        CGPoint pos = [touch locationInView:[[all objectAtIndex:i] view]];
        pos = [[Director sharedDirector] convertCoordinate:pos];

        // remember the touch in the first free slot
        int nSlot = 0;
        while (nSlot < TOUCHES && bGameControlLife[nSlot])
            nSlot++;
        if (nSlot == TOUCHES)
            continue;
        bGameControlLife[nSlot] = YES;
        pGameControlPoint[nSlot] = pos;
        nGameControlCnt++;

        nGameControlCommand[nSlot] = CommandAt(self, pos);
        Press(self, nGameControlCommand[nSlot]);
    }
}

// 000062C8
- (void)ccTouchesMoved:(id)touches withEvent:(id)event
{
    if (!bSantaFly)
        return;
    int nNearest = 1000;
    NSArray *all = [touches allObjects];
    for (unsigned int i = 0; i < [touches count]; i++) {
        UITouch *touch = [all objectAtIndex:i];
        CGPoint pos = [touch locationInView:[[all objectAtIndex:i] view]];
        pos = [[Director sharedDirector] convertCoordinate:pos];
        int nSlot = NearestTouch(self, pos, &nNearest);
        if (nSlot < TOUCHES) {
            pGameControlPoint[nSlot] = pos;
            int nCommand = CommandAt(self, pos);
            if (nCommand != nGameControlCommand[nSlot]) {
                Release(self, nGameControlCommand[nSlot]);
                nGameControlCommand[nSlot] = nCommand;
                Press(self, nCommand);
            }
        }
        nNearest = 10000;  // only the first touch is limited to 1000
    }
}

// 00006CC8
- (void)ControlBtn:(id)sender
{
    [self removeChild:[self getChildByTag:9002] cleanup:YES];
    bControlHelp = NO;
}

// 00006D24
- (void)LaunchBtn:(id)sender
{
    if (!bControlHelp) {
        if (gOptionSave.bSFX)
            [soundEngine playSound:5 channelGroupId:1 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
        [self removeChild:[self getChildByTag:9000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"launcher_start_1.png"];
        [sprite setPosition:LauncherBtnPos];
        [self addChild:sprite z:10 tag:9000];
        [sprite runAction:[Repeat actionWithAction:[Animate actionWithAnimation:[Animation animationWithName:@"Launcher Start" delay:0.1f images:@"launcher_start_1.png", @"launcher_start_2.png", @"launcher_start_3.png", nil]] times:1]];
        nLauncherFrames = 32;
    }
}

// 00006F38
- (void)GameNextBtn:(id)sender
{
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    Scene *scene = [Scene node];
    [scene addChild:[Mission node]];
    [[Director sharedDirector] replaceScene:scene];
}

// 00007028
- (void)TestBoosterBtn:(id)sender
{
    fGameSpeed = fGameSpeed + 10.0f < fGameSpeedLimit ? fGameSpeed + 10.0f : fGameSpeedLimit;
}

// 00007078
- (void)TestInput1Btn:(id)sender
{
    if (bSantaFly)
        return;
    nInputType = 1;
    [self ShowInputWindow];
}

// 000070C8
- (void)TestInput2Btn:(id)sender
{
    if (bSantaFly)
        return;
    nInputType = 2;
    [self ShowInputWindow];
}

// 00007118
- (void)TestInput3Btn:(id)sender
{
    if (bSantaFly)
        return;
    nInputType = 3;
    [self ShowInputWindow];
}

// 00007168
- (void)TestInput4Btn:(id)sender
{
    if (bSantaFly)
        return;
    nInputType = 4;
    [self ShowInputWindow];
}

// 000071B8
- (void)TestInput5Btn:(id)sender
{
    if (bSantaFly)
        return;
    nInputType = 5;
    [self ShowInputWindow];
}

// 00007208
- (void)TestInput6Btn:(id)sender
{
    if (bSantaFly)
        return;
    nInputType = 6;
    [self ShowInputWindow];
}

// 00007258
- (void)TestInput7Btn:(id)sender
{
    if (bSantaFly)
        return;
    nInputType = 7;
    [self ShowInputWindow];
}

// 000072A8
- (void)ControlAcceleration
{
    if (!bSantaFly)
        return;
    if (fControlPower < 2.0f)
        fControlPower += 1.0f;
    else if (fControlPower < 10.0f)
        fControlPower += 1.5f;
    else
        fControlPower += 2.5f;
}

// 00007338
- (void)alertView:(id)alertView clickedButtonAtIndex:(int)index
{
    NSLog(@"%d", index);
    if (index == 1) {
        float f = [[infoField text] floatValue];
        switch (nInputType) {
        case 1:
            fGameSpeedLimit = f;
            return;
        case 2:
            fGameAcceleration = f;
            return;
        case 3:
            fGameStartSpeed = f;
            return;
        case 4:
            fGameAir = f;
            return;
        case 5:
            fStartHeight = f;
            return;
        case 6:
            fRoketPower = f;
            return;
        case 7:
            fRoketOilLimit = f;
        }
        return;
    }
}

// 00007498
- (BOOL)CrushPointToBox:(CGPoint)pos boxpos:(CGPoint)boxpos width:(int)width height:(int)height
{
    if (boxpos.x - width / 2 < pos.x && boxpos.x + width / 2 > pos.x
        && pos.y > boxpos.y - height / 2 && pos.y < boxpos.y + height / 2)
        return YES;
    return NO;
}

// 0000752C
- (BOOL)CrushBoxToBox:(CGPoint)pos width:(int)width height:(int)height pos2:(CGPoint)pos2 width2:(int)width2 height2:(int)height2
{
    if (pos.x - width / 2 < pos2.x + width2 / 2 && pos.x + width / 2 > pos2.x - width2 / 2
        && pos.y - height / 2 < pos2.y + height2 / 2 && pos.y + height / 2 > pos2.y - height2 / 2)
        return YES;
    return NO;
}

// 000075FC
- (BOOL)CrushPointToCircle:(CGPoint)pos Pos2:(CGPoint)pos2 Radius:(float)radius
{
    return radius * radius > cpvlengthsq(CGPointMake(pos.x - pos2.x, pos.y - pos2.y));
}

// 00007658
- (float)GetPointAngle:(CGPoint)from Pos:(CGPoint)to
{
    float dx = to.x - from.x;
    float dy = to.y - from.y;
    double length = sqrt(dx * dx + dy * dy);
    dx = dx / length;
    dy = dy / length;
    // angle from straight up (0, 1), clockwise, in degrees
    if (dx < 0.0f)
        return acosf(dy + dx * 0.0f) / M_PI * -180.0 + 360.0;
    return acosf(dy + dx * 0.0f) / M_PI * 180.0;
}

// 0000773C
- (float)GetInnerProduct:(CGPoint)a Pos2:(CGPoint)b
{
    float la = sqrtf(a.x * a.x + a.y * a.y);
    float lb = sqrtf(b.x * b.x + b.y * b.y);
    return acosf((a.x / la) * (b.x / lb) + (a.y / la) * (b.y / lb)) / M_PI * 180.0;
}

// 000077C8
- (double)GetMagnitude:(CGPoint)a Pos2:(CGPoint)b
{
    float dx = b.x - a.x;
    float dy = b.y - a.y;
    return sqrt(dx * dx + dy * dy);
}

// 000077F8
- (void)SaveGameData
{
    char path[512];
    NSString *folder = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0];
    sprintf(path, "%s", [[folder stringByAppendingPathComponent:@"/bluewind_santa2_game.sav"] UTF8String]);
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gGameSaveData, 1, sizeof(gGameSaveData), f);
        fclose(f);
    }
}

// 000078A8
- (void)SaveOpenfeint
{
    char path[512];
    NSString *folder = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0];
    sprintf(path, "%s", [[folder stringByAppendingPathComponent:@"/bluewind_santa_openfeint.sav"] UTF8String]);
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gNewGameSaveData, 1, sizeof(gNewGameSaveData), f);
        fclose(f);
    }
}

// 00007958
- (CGPoint)GetDistancePos2:(CGPoint)pos Angle:(float)angle Distance:(double)distance
{
    double rad = -angle * kDegToRad;
    float x = pos.x + (float)(sin(rad) * distance);
    float y = pos.y - (float)(cos(rad) * distance);
    return CGPointMake(x, y);
}

// 000079F0
- (CGPoint)GetDistancePos:(CGPoint)pos Angle:(float)angle Distance:(double)distance
{
    double rad = (angle - fGameAngle) * kDegToRad;
    float x = pos.x + (float)(sin(rad) * distance);
    float y = pos.y - (float)(cos(rad) * distance);
    return CGPointMake(x, y);
}

// 00007AA0
- (void)mTestRoket2btn:(id)sender
{
    if (!(nRoketLev < 5))
        return;
    nRoketLev++;
    [self removeChild:[self getChildByTag:130] cleanup:YES];
    [self removeChild:[self getChildByTag:140] cleanup:YES];
    if (nRoketLev == 0)
        return;
    SantaPartsBe[2] = YES;
    SantaPartsBe[3] = YES;
    AddRoket(self);
    SetFlame(self);
}

// 00008BF8
- (void)mTestRoket1btn:(id)sender
{
    if (!(nRoketLev > 1))
        return;
    nRoketLev--;
    [self removeChild:[self getChildByTag:130] cleanup:YES];
    [self removeChild:[self getChildByTag:140] cleanup:YES];
    if (nRoketLev == 0)
        return;
    SantaPartsBe[2] = YES;
    SantaPartsBe[3] = YES;
    AddRoket(self);
    SetFlame(self);
}

// 00009D60
- (void)mTestWing2btn:(id)sender
{
    if (!(nWingLev < 5))
        return;
    nWingLev++;
    [self removeChild:[self getChildByTag:120] cleanup:YES];
    SantaPartsBe[1] = YES;
    AddWings(self);
}

// 0000A550
- (void)mTestWing1btn:(id)sender
{
    if (!(nWingLev > 1))
        return;
    nWingLev--;
    [self removeChild:[self getChildByTag:120] cleanup:YES];
    SantaPartsBe[1] = YES;
    AddWings(self);
}

// 0000AD3C
- (void)TestRunBtn:(id)sender
{
    if (bSantaFly || nGameMode < 5)
        return;
    [self ImsiDropDelete];
    [self InitGameData];
    [self ResetGameMap];
    fGameSpeed = fGameSpeedLimit;
    fGameHeight = fStartHeight;
    // above 200 the camera follows and Santa stays at 200 on the screen
    float fWorldY = fGameHeight * 100.0f;
    pSantaWorld = CGPointMake(150, fWorldY);
    pSantaView = CGPointMake(150, fWorldY > 200.0f ? 200.0f : fWorldY);
    pWorldXY = CGPointMake(0, fWorldY > 200.0f ? fWorldY - 200.0f : 0);
    bSantaFly = YES;
}

// 0000AF24
- (void)HelpBtn:(id)sender
{
    if (!bControlHelp) {
        MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"help_control.png" selectedImage:@"help_control.png" target:self selector:@selector(ControlBtn:)];
        Menu *menu = [Menu menuWithItems:item, nil];
        [menu setPosition:CGPointMake(0, 0)];
        [item setPosition:CGPointMake(240, 160)];
        [self addChild:menu z:20 tag:9002];
        bControlHelp = YES;
    }
}

// 0000B044
- (void)ccTouchesEnded:(id)touches withEvent:(id)event
{
    NSArray *all = [touches allObjects];
    if (nGameMode >= 4)
        return;
    int nNearest = 1000;
    for (unsigned int i = 0; i < [touches count]; i++) {
        UITouch *touch = [all objectAtIndex:i];
        CGPoint pos = [touch locationInView:[[all objectAtIndex:i] view]];
        pos = [[Director sharedDirector] convertCoordinate:pos];
        int nSlot = NearestTouch(self, pos, &nNearest);
        if (nSlot < TOUCHES) {
            Release(self, nGameControlCommand[nSlot]);
            bGameControlLife[nSlot] = NO;
            pGameControlPoint[nSlot] = CGPointMake(-500, -500);
            nGameControlCommand[nSlot] = 0;
            nGameControlCnt--;
        }
        nNearest = 10000;
    }
}

// 0000B498
- (void)InsertSonicboom:(CGPoint)pos Angle:(float)angle
{
    static NSString *const kFile[3] = { @"fire_lev1_cloud_1.png", @"fire_lev2_cloud_1.png", @"fire_lev3_cloud_1.png" };
    for (int i = 0; i < SONICBOOMS; i++) {
        if (gMapSonicboom[i].bLife)
            continue;
        gMapSonicboom[i].bLife = YES;
        gMapSonicboom[i].nFrames = 1;
        gMapSonicboom[i].fAngle = angle;
        if (nRoketLev >= 1 && nRoketLev <= 5) {
            gMapSonicboom[i].pos.x = pos.x + pWorldXY.x;
            gMapSonicboom[i].pos.y = pos.y + pWorldXY.y + 40.0f;
            Sprite *sprite = [Sprite spriteWithFile:kFile[nRoketLev < 3 ? nRoketLev - 1 : 2]];
            [sprite setPosition:CGPointMake(pos.x, pos.y + 40)];
            [sprite setRotation:angle];
            [self addChild:sprite z:6 tag:2500 + i];
        }
        break;
    }
}

// 0000B75C
- (void)GameResultsLoop
{
    static const int kDrop[5] = { 100, 100, 50, 40, 30 };
    if (nGameResultsFrames < 20)
        nGameResultsFrames++;
    if (nGameResultsFrames == 47) {
        MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"upgrade_next_n.png" selectedImage:@"upgrade_next_o.png" target:self selector:@selector(GameNextBtn:)];
        Menu *menu = [Menu menuWithItems:item, nil];
        [menu setPosition:CGPointMake(0, 0)];
        [item setPosition:CGPointMake(240, 18)];
        [self addChild:menu z:10];
        nGameResultsFrames++;
    }

    switch (nGameResultsFrames) {
    case 20: {
        if (gOptionSave.bSFX)
            [soundEngine playSound:14 channelGroupId:3 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
        GameResultsPos = CGPointMake(240, 480);
        Sprite *sprite = [Sprite spriteWithFile:@"results_board.png"];
        [sprite setPosition:GameResultsPos];
        [self addChild:sprite z:10 tag:8000];
        break;
    }
    case 21: case 22: case 23: case 24: case 25:
        GameResultsPos.y -= kDrop[nGameResultsFrames - 21];
        [[self getChildByTag:8000] setPosition:GameResultsPos];
        break;
    case 29:
        AddResult(self, @"distance_num_%d.png", fGameDistance, 194);
        break;
    case 33:
        AddResult(self, @"altitude_num_%d.png", fGameBestHeight * 100.0f, 164);
        break;
    case 37:
        AddResult(self, @"duration_num_%d.png", fGameFlyTime, 136);
        break;
    case 41: {
        int nMoney = fGameDistance * 4.0f + 0.0f;
        nMoney += fGameBestHeight;
        nMoney += fGameFlyTime * 4.0f;
        if (nMoney >= 100000)
            nMoney = 99999;
        int x = 328;
        for (int n = nMoney; n >= 10; n /= 10)
            x -= 12;
        AddImage(self, @"results_num_d.png", CGPointMake(x, 84), 10);
        AddDigits(self, @"results_num_%d.png", nMoney, 340, 12, 84, 10);

        if (fGameBestSpeed > gGameSaveData.fBestSpeed)
            gGameSaveData.fBestSpeed = fGameBestSpeed;
        if (fGameBestHeight > gGameSaveData.fBestHeight)
            gGameSaveData.fBestHeight = fGameBestHeight;
        if (fGameFlyTime > gGameSaveData.fBestTime)
            gGameSaveData.fBestTime = fGameFlyTime;
        if (fGameDistance > gGameSaveData.fBestDistance) {
            gbBestScore = 1;
            gGameSaveData.fBestDistance = fGameDistance;
        }
        if (fGameSkiddedDistance > gGameSaveData.fBestSkid)
            gGameSaveData.fBestSkid = fGameSkiddedDistance;

        UnlockNext(self, &gNewGameSaveData.nDistance, gGameSaveData.fBestDistance, kDistanceAchievements);
        UnlockNext(self, &gNewGameSaveData.nHeight, gGameSaveData.fBestHeight, kHeightAchievements);
        UnlockNext(self, &gNewGameSaveData.nTime, gGameSaveData.fBestTime, kTimeAchievements);

        gGameSaveData.nMoney += nMoney;
        gGameSaveData.nDay++;
        if (gGameSaveData.nDay >= 100 && !gGameSaveData.bEnding)
            [OFAchievementService unlockAchievement:@"98934"];
        [self SaveGameData];
        break;
    }
    case 26: case 27: case 28: case 30: case 31: case 32: case 34: case 35: case 36:
    case 38: case 39: case 40: case 42: case 43: case 44: case 45: case 46:
        break;
    default:
        return;
    }
    nGameResultsFrames++;
}

// 0000DA5C
- (void)MapObjectLoop
{
    // mountains are far away: they pass at an eighth of the speed and start again on the right
    for (int i = 0; i < MOUNTAINS; i++) {
        CocosNode *node = [self getChildByTag:3100 + i];
        if (bSantaFly)
            gMapMountain[i].pos.x += fGameSpeed * 0.5f * -0.25f;
        if (gMapMountain[i].pos.x < -160.0f)
            gMapMountain[i].pos.x += 855.0f;
        [node setPosition:CGPointMake(gMapMountain[i].pos.x, gMapMountain[i].pos.y - pWorldXY.y)];
    }

    for (int i = 0; i < TREES; i++) {
        CocosNode *node = [self getChildByTag:3200 + i];
        [node setPosition:CGPointMake(gMapTree[i].pos.x - pWorldXY.x, gMapTree[i].pos.y - pWorldXY.y)];
    }

    for (int i = 0; i < CLOUDS; i++) {
        CocosNode *node = [self getChildByTag:3000 + i];
        gMapCloud[i].pos.x -= gMapCloud[i].fSpeed;
        float x = gMapCloud[i].pos.x - pWorldXY.x;
        float y = gMapCloud[i].pos.y - pWorldXY.y;
        if (x < -50.0f) {
            // the new place is used on the screen once without subtracting pWorldXY.y
            x = pWorldXY.x + 600.0f;
            y = rand() % 9000 + 100;
            gMapCloud[i].pos = CGPointMake(x, y);
        }
        [node setPosition:CGPointMake(x, y)];
    }

    for (int i = 0; i < GROUNDS; i++) {
        CocosNode *node = [self getChildByTag:3500 + i];
        float x = gMapGround[i].pos.x - pWorldXY.x;
        float y = gMapGround[i].pos.y - pWorldXY.y;
        if (x < -130.0f)
            gMapGround[i].pos.x += 1920.0f;
        [node setPosition:CGPointMake(x, y)];
    }

    for (int i = 0; i < SONICBOOMS; i++) {
        if (!gMapSonicboom[i].bLife)
            continue;
        [self removeChild:[self getChildByTag:2500 + i] cleanup:YES];
        float x = gMapSonicboom[i].pos.x - pWorldXY.x;
        float y = gMapSonicboom[i].pos.y - pWorldXY.y;
        Sprite *sprite = nil;
        int nFrame = gMapSonicboom[i].nFrames;
        if (nRoketLev >= 1 && nRoketLev <= 5) {
            if (nFrame >= 1 && nFrame <= 4) {
                sprite = [Sprite spriteWithFile:kSonicboom[nRoketLev < 3 ? nRoketLev - 1 : 2][nFrame - 1]];
                gMapSonicboom[i].nFrames++;
            } else if (nFrame == 5) {
                gMapSonicboom[i].nFrames = 6;
            }
        }
        if (gMapSonicboom[i].nFrames < 6) {
            [sprite setPosition:CGPointMake(x, y)];
            [sprite setRotation:gMapSonicboom[i].fAngle];
            [self addChild:sprite z:6 tag:2500 + i];
        } else {
            gMapSonicboom[i].bLife = NO;
        }
    }
}

// 0000E0EC
- (void)GameMainLoop
{
    // the sky: below 100 the ground view scrolls by and fades into the blue one with height
    int nOpacity = fGameHeight + fGameHeight + 20.0f;
    if (nOpacity < 0)
        nOpacity = 0;
    if (nOpacity > 255)
        nOpacity = 255;
    if (fGameHeight < 100.0f) {
        float dx = fGameSpeed / 90.0f * (90.0f - fabsf(fGameAngle));
        GameBgmap[0].x -= dx;
        GameBgmap[1].x -= dx;
        if (GameBgmap[0].x < -400.0f)
            GameBgmap[0].x += 1120.0f;
        if (GameBgmap[1].x < -400.0f)
            GameBgmap[1].x += 1120.0f;
        [[self getChildByTag:2000] setPosition:GameBgmap[0]];
        [[self getChildByTag:2004] setPosition:GameBgmap[1]];
        [self removeChild:[self getChildByTag:2001] cleanup:YES];
        [[self getChildByTag:2002] setVisible:NO];
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setScale:10.0f];
        [sprite setOpacity:nOpacity];
        [self addChild:sprite z:1 tag:2001];
    } else {
        [[self getChildByTag:2002] setVisible:YES];
    }

    // nGameMode: 1 on the launcher, 2 flying into view, 3 flying, 4 landing, 5 results
    if (nGameMode == 5)
        [self GameResultsLoop];

    if (nGameMode == 1) {
        if (gNewGameSaveData.nAchievement == 2) {
            // for waiting 15 seconds before the launch
            fGameWaitTime += 0.065;
            if (fGameWaitTime > 15.0f) {
                [OFAchievementService unlockAchievement:@"97983"];
                gNewGameSaveData.nAchievement++;
                [self SaveOpenfeint];
            }
        }
        if (nLauncherFrames < 30)
            nLauncherFrames++;
        if (nLauncherFrames == 30) {
            if (gOptionSave.bSFX)
                [soundEngine playSound:4 channelGroupId:0 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            Sprite *sprite = ReplaceFace(self, @"face_fear_1.png");
            [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:
                [Animation animationWithName:@"Santa Face" delay:0.08f images:@"face_fear_1.png", @"face_fear_2.png", nil]]]];
            sprite = [Sprite spriteWithFile:@"launcher_sweat_1.png"];
            [sprite setPosition:CGPointMake(LauncherPos.x - 50, LauncherPos.y + 110)];
            [sprite setRotation:-30.0f];
            [self addChild:sprite z:8 tag:2106];
            [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:
                [Animation animationWithName:@"Launcher Sweat" delay:0.08f images:@"launcher_sweat_1.png", @"launcher_sweat_2.png",
                 @"launcher_sweat_3.png", @"launcher_sweat_4.png", nil]]]];
            sprite = [Sprite spriteWithFile:@"launcher_fire_1.png"];
            [sprite setPosition:CGPointMake(LauncherPos.x - 158, LauncherPos.y - 91)];
            [self addChild:sprite z:8 tag:2102];
            [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:
                [Animation animationWithName:@"Launcher Fire" delay:0.08f images:@"launcher_fire_1.png", @"launcher_fire_2.png",
                 @"launcher_fire_3.png", @"launcher_fire_2.png", nil]]]];
            sprite = [Sprite spriteWithFile:@"launcher_smoke_1.png"];
            [sprite setPosition:CGPointMake(LauncherPos.x - 99, LauncherPos.y - 43)];
            [self addChild:sprite z:8 tag:2103];
            [sprite runAction:[Repeat actionWithAction:[Animate actionWithAnimation:
                [Animation animationWithName:@"Launcher Smoke" delay:0.08f images:@"launcher_smoke_1.png", @"launcher_smoke_2.png",
                 @"launcher_smoke_3.png", @"launcher_smoke_4.png", @"launcher_smoke_5.png", @"common_none.png", nil]] times:1]];
            MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"launcher_control_start_n.png" selectedImage:@"launcher_control_start_o.png" target:self selector:@selector(LaunchBtn:)];
            Menu *menu = [Menu menuWithItems:item, nil];
            [menu setPosition:CGPointMake(0, 0)];
            [item setPosition:CGPointMake(240, 40)];
            [self addChild:menu z:10 tag:9000];
            LauncherBtnPos = CGPointMake(240, 40);
            nLauncherFrames++;  // to 31: waiting for LaunchBtn:, which sets 32
        }

        CocosNode *sled = [self getChildByTag:2101];
        switch (nLauncherFrames) {
        case 32: {
            [self removeChild:[self getChildByTag:2106] cleanup:YES];
            ReplaceFace(self, @"face_worst.png");
            [self removeChild:[self getChildByTag:2102] cleanup:YES];
            MoveSled(self, sled, 100);
            AddLauncherFire(self, @"launcher_fire_4.png", @"launcher_fire_effect_1.png");
            Sprite *sprite = [Sprite spriteWithFile:@"launcher_cloud_1.png"];
            [sprite setPosition:CGPointMake(LauncherPos.x - 125, LauncherPos.y - 70)];
            [self addChild:sprite z:9 tag:2105];
            [sprite runAction:[Repeat actionWithAction:[Animate actionWithAnimation:
                [Animation animationWithName:@"Launcher Sonicboom" delay:0.08f images:@"launcher_cloud_1.png", @"launcher_cloud_2.png",
                 @"launcher_cloud_3.png", @"launcher_cloud_4.png", @"launcher_cloud_5.png", @"common_none.png", nil]] times:1]];
            pSantaView = CGPointMake(LauncherPos.x + 2.0f, LauncherPos.y + 9.0f);
            nLauncherFrames++;
            break;
        }
        case 33:
            RemoveLauncherFire(self);
            MoveSled(self, sled, 100);
            AddLauncherFire(self, @"launcher_fire_5.png", @"launcher_fire_effect_2.png");
            pSantaView = CGPointMake(LauncherPos.x + 2.0f, LauncherPos.y + 9.0f);
            nLauncherFrames++;
            break;
        case 34:
            RemoveLauncherFire(self);
            MoveSled(self, sled, 40);
            AddLauncherFire(self, @"launcher_fire_5.png", @"launcher_fire_effect_3.png");
            pSantaView = CGPointMake(LauncherPos.x + 2.0f, LauncherPos.y + 9.0f);
            nLauncherFrames++;
            break;
        case 35:
            // the sled brakes, Santa doesn't
            RemoveLauncherFire(self);
            MoveSled(self, sled, 36);
            AddLauncherFire(self, @"launcher_fire_6.png", @"launcher_fire_effect_4.png");
            pSantaView = CGPointMake(LauncherPos.x + 2.0f + 60.0f, LauncherPos.y + 9.0f + 40.0f);
            nLauncherFrames++;
            break;
        case 36:
            RemoveLauncherFire(self);
            [sled setRotation:5.0f];
            [sled setPosition:CGPointMake(LauncherPos.x - 2, LauncherPos.y + 4)];
            pSantaView = CGPointMake(LauncherPos.x + 2.0f + 100.0f, LauncherPos.y + 9.0f + 80.0f);
            nLauncherFrames++;
            break;
        case 37:
            [sled setRotation:6.0f];
            [sled setPosition:CGPointMake(LauncherPos.x - 6, LauncherPos.y + 6)];
            nLauncherFrames++;
            break;
        case 38: {
            CGPoint pos = [self GetDistancePos2:LauncherPos Angle:LauncherAngle Distance:-10];
            [sled setRotation:0.0f];
            [sled setPosition:pos];
            LauncherPos = pos;
            LauncherBtnPos.y -= 15.0f;
            [[self getChildByTag:9000] setPosition:LauncherBtnPos];
            nLauncherFrames++;
            break;
        }
        case 39: case 40: case 41: {
            static const int kBack[3] = { -30, -60, -100 };
            MoveSled(self, sled, kBack[nLauncherFrames - 39]);
            LauncherBtnPos.y -= 15.0f;
            [[self getChildByTag:9000] setPosition:LauncherBtnPos];
            nLauncherFrames++;
            break;
        }
        case 42:
            MoveSled(self, sled, -76);
            [self removeChild:[self getChildByTag:9000] cleanup:YES];
            [self removeChild:[self getChildByTag:9001] cleanup:YES];
            nLauncherFrames++;
            break;
        case 43: {
            // cut to the sky: Santa comes in from the right
            [self removeChild:[self getChildByTag:100] cleanup:YES];
            bSantaFlyImg = YES;
            Sprite *sprite = [Sprite spriteWithFile:@"side_char_fly_1.png"];
            [sprite setPosition:pSantaView];
            [self addChild:sprite z:5 tag:100];
            [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:
                [Animation animationWithName:@"Santa Fly" delay:0.1f images:@"side_char_fly_1.png", @"side_char_fly_2.png", nil]]]];
            [self removeChild:[self getChildByTag:2100] cleanup:YES];
            [self removeChild:[self getChildByTag:2101] cleanup:YES];
            fGameAngle = 0.0f;
            fGameSpeed = fGameStartSpeed < fGameSpeedLimit ? fGameStartSpeed : fGameSpeedLimit;
            fGameHeight = fStartHeight;
            float fWorldY = fGameHeight * 100.0f;
            pWorldXY = CGPointMake(0, fWorldY > 200.0f ? fWorldY - 200.0f : 0.0f);
            SantaStartingPos = CGPointMake(950 + SpeedOffset(fGameSpeed), 200);
            pSantaView = SantaStartingPos;
            nGameMode = 2;
            break;
        }
        }
    }

    if (nGameMode == 2) {
        pWorldXY.x += (fGameSpeed + 40.0f) * 0.5f;
        if (nStartingFrames < 40) {
            if (nStartingFrames == 0 && gOptionSave.bSFX)
                [soundEngine playSound:6 channelGroupId:0 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            pSantaView.x = SantaStartingPos.x - nStartingFrames * 20;
            pSantaView.y = 200.0f;
            // the buttons and gauges slide in
            [[self getChildByTag:1000] setPosition:CGPointMake(cgpControl[0].x, nStartingFrames * 5 + cgpControl[0].y)];
            [[self getChildByTag:1001] setPosition:CGPointMake(cgpControl[1].x, nStartingFrames * 5 + cgpControl[1].y)];
            if (gGameSaveData.nUpgrade[5] > 0)
                [[self getChildByTag:1002] setPosition:CGPointMake(cgpControl[2].x - nStartingFrames * 5, cgpControl[2].y)];
            GameuiBoardPos.y -= 5.0f;
            GameuiSpeedPos.y -= 5.0f;
            GameuiHeightPos.y -= 5.0f;
            nStartingFrames++;
        } else {
            if (gOptionSave.bSFX)
                [soundEngine playSound:7 channelGroupId:1 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            cgpControl[0] = CGPointMake(198, 40);
            cgpControl[1] = CGPointMake(282, 40);
            if (gGameSaveData.nUpgrade[5] > 0)
                cgpControl[2] = CGPointMake(430, 90);
            [[self getChildByTag:1000] setPosition:cgpControl[0]];
            [[self getChildByTag:1001] setPosition:cgpControl[1]];
            if (gGameSaveData.nUpgrade[5] > 0)
                [[self getChildByTag:1002] setPosition:cgpControl[2]];
            GameuiBoardPos = CGPointMake(388, 278);
            GameuiSpeedPos = CGPointMake(374, 314);
            GameuiHeightPos = CGPointMake(465, 280);
            ReplaceFace(self, @"face_normal.png");
            nGameMode = 3;
            bSantaFly = YES;
            bBGM_ON = YES;
        }
    }

    if (nGameMode == 4 && bSantaFlyImg) {
        [self removeChild:[self getChildByTag:100] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"side_char_body.png"];
        [sprite setPosition:pSantaView];
        [self addChild:sprite z:5 tag:100];
        [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:
            [Animation animationWithName:@"Santa Dorp" delay:0.4f images:@"side_char_body.png", @"side_char_drop.png", nil]]]];
        bSantaFlyImg = NO;
    }

    // Santa moves between 100 and 200 on the screen; past that the world moves instead
    float fWorldY = fGameHeight * 100.0f;
    if (nGameMode > 2) {
        float fDown = pSantaWorld.y - fWorldY;
        float fViewY = pSantaView.y;
        if (fDown < 0.0f) {
            if (fViewY - fDown > 200.0f) {
                pSantaView.y = 200.0f;
                pWorldXY.y -= fDown + (200.0f - fViewY);
            } else {
                pSantaView.y = fViewY - fDown;
            }
        } else {
            if (fViewY - fDown < 100.0f) {
                pSantaView.y = 100.0f;
                pWorldXY.y -= fDown - (fViewY - 100.0f);
                if (pWorldXY.y < 0.0f) {  // the bottom of the world: only Santa can go lower
                    pSantaView.y += pWorldXY.y;
                    pWorldXY.y = 0.0f;
                }
            } else {
                pSantaView.y = fViewY - fDown;
            }
        }
    }
    int nOffset = SpeedOffset(fGameSpeed);
    if (bSantaFly) {
        pWorldXY.x += fGameSpeed * 0.5f / 90.0f * (90.0f - fabsf(fGameAngle));
        pSantaView.x = nOffset + 150;
    }
    pSantaWorld = CGPointMake(150, fWorldY);

    // body, face, wings, rocket
    CocosNode *body = [self getChildByTag:100];
    [body setRotation:fGameAngle];
    [body setPosition:CGPointMake(pSantaView.x, pSantaView.y + 40.0f)];
    if (SantaPartsBe[0])
        TurnPart(self, 0, 110);
    if (SantaPartsBe[1])
        TurnPart(self, 1, 120);
    if (SantaPartsBe[2])
        TurnPart(self, 2, 130);
    if (SantaPartsBe[3])
        TurnPart(self, 3, 140);
    if (SantaPartsBe[4]) {
        // the fuel gauge on the rocket, 0 full to 29 empty
        [self removeChild:[self getChildByTag:141] cleanup:YES];
        int n = 29 - (int)(fRoketRemainingOil / (fRoketOilLimit / 100.0f) * 0.29f);
        if (n < 0)
            n = 0;
        if (n > 29)
            n = 29;
        [self addChild:[Sprite spriteWithFile:[NSString stringWithFormat:@"side_char_roket_energy_%d.png", n]] z:6 tag:141];
        TurnPart(self, 4, 141);
    }

    // nRoketFrames: 0 to 4 starting, 5 burning, 100 the last puff after switching off
    if (bControlRoket && fRoketRemainingOil > 0.0f) {
        if (nRoketSound <= 0) {
            if (gOptionSave.bSFX)
                [soundEngine playSound:10 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            nRoketSound = 7;
        } else {
            nRoketSound--;
        }
        if (nRoketFrames == 100)
            nRoketFrames = 0;
        BurnRoket(self);
    } else {
        nRoketSound = 0;
        if (nRoketLev != 0 && nRoketFrames > 0) {
            if (nRoketFrames == 100) {
                [self removeChild:[self getChildByTag:150] cleanup:YES];
                nRoketFrames = 0;
            } else {
                [self removeChild:[self getChildByTag:151] cleanup:YES];
                if (nRoketLev >= 1 && nRoketLev <= 5) {
                    AddFire(self, 6);
                    nRoketFrames = 100;
                }
            }
        }
    }
    TurnPart(self, 5, 150);
    TurnPart(self, 6, 151);

    CGSize size = [[Director sharedDirector] displaySize];
    if (nGameMode != 4)
        return;

    // landing: 1 slow, 2 head first or on the feet, 3 sliding
    if (nGameDropType == 1 || nGameDropType == 2) {
        switch (nGameAniFrames) {
        case 0:
            if (gOptionSave.bSFX)
                [soundEngine playSound:nGameDropType == 1 ? 12 : 11 channelGroupId:3 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            fGameSpeed = 0.0f;
            // the stronger shake for fast landings never happens: the speed has just been cleared
            if (nGameDropType == 2)
                ShakeCamera(self, fGameSpeed >= 100.0f ? 250.0f : 246.0f, size.height);
            AddSnow(self, @"map_dorpsnow_01.png", 40, 4000);
            AddSnow(self, @"map_dorpsnow_effect_01.png", 60, 4001);
            break;
        case 1:
            if (nGameDropType == 2)
                [[self camera] restore];
            [self removeChild:[self getChildByTag:4000] cleanup:YES];
            [self removeChild:[self getChildByTag:4001] cleanup:YES];
            AddSnow(self, @"map_dorpsnow_02.png", 40, 4000);
            AddSnow(self, @"map_dorpsnow_effect_02.png", 60, 4001);
            break;
        case 2: case 3: case 4: case 5:
            [self removeChild:[self getChildByTag:4001] cleanup:YES];
            AddSnow(self, kSnowEffect[nGameAniFrames], 60, 4001);
            break;
        case 6:
            [self removeChild:[self getChildByTag:4001] cleanup:YES];
            nGameMode = 5;
            nGameResultsFrames = 0;
            break;
        default:
            return;
        }
        nGameAniFrames++;
        return;
    }
    if (nGameDropType != 3)
        return;

    // the snow of a slide stays behind in the world: 0 the impact, 1 the spray, 2 and up the trail
    if (nGameAniFrames == 0) {
        if (gOptionSave.bSFX)
            [soundEngine playSound:13 channelGroupId:3 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
        ShakeCamera(self, 242.0f, size.height);
        gMapDropsnow[0].nTag = 4100;
        gMapDropsnow[0].pos = CGPointMake(pWorldXY.x + pSantaView.x, 40);
        AddDropsnow(self, @"map_dorpsnow_01.png", 0);
        gMapDropsnow[1].nTag = 4101;
        gMapDropsnow[1].pos = CGPointMake(pWorldXY.x + pSantaView.x, 60);
        AddDropsnow(self, kSnowEffect[0], 1);
        nGameAniFrames++;
    } else if (nGameAniFrames >= 1 && nGameAniFrames <= 6) {
        if (nGameAniFrames == 1)
            [[self camera] restore];
        [self removeChild:[self getChildByTag:gMapDropsnow[1].nTag] cleanup:YES];
        if (nGameAniFrames < 6)
            AddDropsnow(self, kSnowEffect[nGameAniFrames], 1);
        nGameAniFrames++;
    }
    if (nGameAniFrames <= 0)
        return;

    if (nGameDropSlideNow < nGameDropSlideCnt) {
        float fSlide = fGameSpeed / 5.0f;
        // a bonus for touching down between 25 and 45 degrees, best at 35
        if (fGameAngle > 25.0f && fGameAngle < 45.0f && fGameSpeed > 80.0f) {
            if (fGameAngle < 35.0f)
                fSlide += 25.0f - (35.0f - fGameAngle);
            else
                fSlide += 25.0f - (fGameAngle - 35.0f);
        }
        if (fSlide + pSantaView.x < 350.0f)
            pSantaView.x += fSlide;
        else
            pWorldXY.x += fSlide;
        fGameSpeed -= nDecelerateSpeed;
        fGameSkiddedDistance += fSlide / 1200.0f;

        Sprite *sprite;
        if (rand() & 1)
            sprite = [Sprite spriteWithFile:@"map_dorpsnow_slide_last_01.png"];
        else
            sprite = [Sprite spriteWithFile:@"map_dorpsnow_slide_last_02.png"];
        MapDropsnow *snow = &gMapDropsnow[nGameDropSlideNow + 2];
        if (nGameDropSlideNow == nGameDropSlideCnt - 1) {
            snow->nTag = nGameDropSlideCnt + 4101;
            snow->pos = CGPointMake(pWorldXY.x + pSantaView.x + 40.0f, 36);
        } else {
            snow->nTag = nGameDropSlideNow + 4102;
            snow->pos.x = pWorldXY.x + pSantaView.x + 30.0f;
            snow->pos.y = rand() % 10 + 20;
        }
        [sprite setPosition:CGPointMake(snow->pos.x - pWorldXY.x, snow->pos.y)];
        [self addChild:sprite z:7 tag:snow->nTag];

        for (int i = 0; i < nGameDropSlideNow + 2; i++) {
            if (i == 1)
                continue;
            [[self getChildByTag:gMapDropsnow[i].nTag] setPosition:
                CGPointMake(gMapDropsnow[i].pos.x - pWorldXY.x, gMapDropsnow[i].pos.y - pWorldXY.y)];
        }
        nGameDropSlideNow++;
    } else if (nGameAniFrames == 7) {
        fGameSpeed = 0.0f;
        nGameMode = 5;
        nGameResultsFrames = 0;
    }
}

// 00015444
- (void)InitGameSanta
{
    Sprite *sprite = [Sprite spriteWithFile:@"side_char_body.png"];
    [sprite setPosition:pSantaView];
    [self addChild:sprite z:5 tag:100];
    SantaPartsBe[0] = YES;
    AddPart(self, 0, @"face_normal.png", 25, -2, 110);
    SantaPartsBe[1] = YES;
    AddWings(self);
    if (nRoketLev == 0)
        return;
    SantaPartsBe[2] = YES;
    SantaPartsBe[3] = YES;
    SantaPartsBe[4] = YES;
    AddRoket(self);
    SetFlame(self);
    CGPoint pos = [self GetDistancePos:pSantaView Angle:SantaPartsAngle[4] Distance:SantaPartsMag[4]];
    sprite = [Sprite spriteWithFile:@"side_char_roket_energy_0.png"];
    [sprite setPosition:pos];
    [self addChild:sprite z:6 tag:141];
}

// 000170F0
- (void)InitGameMap
{
    static NSString *const kTree[3] = { @"map_tree_01.png", @"map_tree_02.png", @"map_tree_03.png" };
    static NSString *const kCloud[3] = { @"map_cloud_1.png", @"map_cloud_2.png", @"map_cloud_3.png" };
    GameBgmap[0] = CGPointMake(240, 160);
    GameBgmap[1] = CGPointMake(800, 160);
    Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg.png"];
    [sprite setPosition:GameBgmap[0]];
    [sprite setScale:10.0f];
    [self addChild:sprite z:0 tag:2000];
    sprite = [Sprite spriteWithFile:@"game_map_bg6.png"];
    [sprite setPosition:GameBgmap[1]];
    [sprite setScale:10.0f];
    [self addChild:sprite z:0 tag:2004];
    sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
    [sprite setPosition:CGPointMake(240, 160)];
    [sprite setScale:10.0f];
    [self addChild:sprite z:1 tag:2001];
    AddHiddenImage(self, @"game_map_bg3.png", CGPointMake(240, 160), 2, 2002);

    for (int i = 0; i < MOUNTAINS; i++) {
        sprite = [Sprite spriteWithFile:@"map_background2.png"];
        gMapMountain[i].pos = CGPointMake(140 + 285 * i, 60);
        [sprite setPosition:gMapMountain[i].pos];
        [self addChild:sprite z:0 tag:3100 + i];
    }

    for (int i = 0; i < TREES; i++) {
        sprite = [Sprite spriteWithFile:kTree[rand() % 3]];
        [sprite texture];
        CGSize size = [[sprite texture] contentSize];
        gMapTree[i].pos.x = rand() % 20 + 40 * i;
        gMapTree[i].pos.y = size.height * 0.5f + 20.0f;
        [sprite setPosition:gMapTree[i].pos];
        // half of them stand in front
        [self addChild:sprite z:rand() & 1 ? 2 : 3 tag:3200 + i];
    }

    for (int i = 0; i < CLOUDS; i++) {
        sprite = [Sprite spriteWithFile:kCloud[rand() % 3]];
        gMapCloud[i].pos.x = pWorldXY.x + rand() % 600;
        gMapCloud[i].pos.y = rand() % (i < 3 ? 300 : 9000) + 100;  // three start low, where Santa is
        [sprite setPosition:gMapCloud[i].pos];
        gMapCloud[i].fSpeed = (rand() % 8 + 2) / 10.0f;
        [self addChild:sprite z:1 tag:3000 + i];
    }

    for (int i = 0; i < GROUNDS; i++) {
        sprite = [Sprite spriteWithFile:@"map_ground2.png"];
        gMapGround[i].pos = CGPointMake(121 + 240 * i, 18);
        [sprite setPosition:gMapGround[i].pos];
        [self addChild:sprite z:8 tag:3500 + i];
    }

    for (int i = 0; i < SONICBOOMS; i++)
        gMapSonicboom[i].bLife = NO;

    nLauncherFrames = 0;
    nStartingFrames = 0;
    sprite = [Sprite spriteWithFile:@"launcher_base.png"];
    [sprite setPosition:CGPointMake(280, 160)];
    [self addChild:sprite z:3 tag:2100];
    LauncherPos = CGPointMake(118, 91);
    LauncherMag = [self GetMagnitude:CGPointMake(344, 249) Pos2:LauncherPos];
    LauncherAngle = [self GetPointAngle:CGPointMake(344, 249) Pos:LauncherPos];
    sprite = [Sprite spriteWithFile:@"launcher_base_sled.png"];
    [sprite setPosition:CGPointMake(118, 91)];
    [self addChild:sprite z:8 tag:2101];
}

// 00017A64
- (void)InitGameData
{
    nTextPrint = 10;
    nGameInfotextCnt = 2;
    pSantaView.x = 120.0f;
    pSantaView.y = 100.0f;
    pSantaWorld.x = 120.0f;
    pSantaWorld.y = 140.0f;
    pWorldXY.x = 0.0f;
    pWorldXY.y = 0.0f;
    bControlLeft = NO;
    bControlRight = NO;
    bControlRoket = NO;
    nControlBtn = 0;
    fControlPower = 0.0f;
    bSantaShot = NO;
    bSantaFly = NO;
    fGameSpeed = 0.0f;
    fGameBestSpeed = 0.0f;
    fGameAngle = -30.0f;
    fGameWaitTime = 0.0f;
    fGameFlyTime = 0.0f;
    fGameDistance = 0.0f;
    fGameHeight = 0.0f;
    fGameBestHeight = 0.0f;
    fGameSkiddedDistance = 0.0f;
    fCrashAcceleration = 0.0f;
    switch (gGameSaveData.nUpgrade[0]) {
    case 0:
        fGameStartSpeed = 80.0f;
        break;
    case 1:
        fGameStartSpeed = 90.0f;
        break;
    case 2:
        fGameStartSpeed = 100.0f;
        break;
    case 3:
        fGameStartSpeed = 120.0f;
        break;
    case 4:
        fGameStartSpeed = 140.0f;
        break;
    case 5:
        fGameStartSpeed = 160.0f;
        break;
    case 6:
        fGameStartSpeed = 180.0f;
        break;
    case 7:
        fGameStartSpeed = 200.0f;
        break;
    case 8:
        fGameStartSpeed = 220.0f;
        break;
    case 9:
        fGameStartSpeed = 240.0f;
        break;
    case 10:
    default:
        fGameStartSpeed = 260.0f;
    }
    fStartHeight = (float)(gGameSaveData.nUpgrade[1] + 5);
    switch (gGameSaveData.nUpgrade[2]) {
    case 0:
        fGameAcceleration = 0.0f;
        break;
    case 1:
        fGameAcceleration = 0.1f;
        break;
    case 2:
        fGameAcceleration = 0.2f;
        break;
    case 3:
        fGameAcceleration = 0.3f;
        break;
    case 4:
        fGameAcceleration = 0.4f;
        break;
    case 5:
        fGameAcceleration = 0.5f;
        break;
    case 6:
        fGameAcceleration = 0.6f;
        break;
    case 7:
        fGameAcceleration = 0.7f;
        break;
    case 8:
        fGameAcceleration = 0.8f;
        break;
    case 9:
        fGameAcceleration = 0.9f;
        break;
    case 10:
    default:
        fGameAcceleration = 1.0f;
    }
    switch (gGameSaveData.nUpgrade[3]) {
    case 0:
        fGameAir = 0.3f;
        break;
    case 1:
        fGameAir = 0.28f;
        break;
    case 2:
        fGameAir = 0.26f;
        break;
    case 3:
        fGameAir = 0.24f;
        break;
    case 4:
        fGameAir = 0.22f;
        break;
    case 5:
        fGameAir = 0.2f;
        break;
    case 6:
        fGameAir = 0.18f;
        break;
    case 7:
        fGameAir = 0.16f;
        break;
    case 8:
        fGameAir = 0.14f;
        break;
    case 9:
        fGameAir = 0.12f;
        break;
    case 10:
    default:
        fGameAir = 0.1f;
    }
    switch (gGameSaveData.nUpgrade[4]) {
    case 0:
        fGameSpeedLimit = 90.0f;
        break;
    case 1:
        fGameSpeedLimit = 110.0f;
        break;
    case 2:
        fGameSpeedLimit = 130.0f;
        break;
    case 3:
        fGameSpeedLimit = 170.0f;
        break;
    case 4:
        fGameSpeedLimit = 230.0f;
        break;
    case 5:
    default:
        fGameSpeedLimit = 300.0f;
    }
    switch (gGameSaveData.nUpgrade[5]) {
    case 0:
        fRoketPower = 0.0f;
        break;
    case 1:
        fRoketPower = 5.0f;
        break;
    case 2:
        fRoketPower = 6.0f;
        break;
    case 3:
        fRoketPower = 7.0f;
        break;
    case 4:
        fRoketPower = 8.0f;
        break;
    case 5:
    default:
        fRoketPower = 10.0f;
    }
    fGameAcceleratedBasis = 0.3f;
    fGameGravity = 0.3f;
    nWingLev = gGameSaveData.nUpgrade[4];
    nRoketLev = gGameSaveData.nUpgrade[5];
    nRoketFrames = 0;
    switch (gGameSaveData.nUpgrade[6]) {
    case 0:
        fRoketOilLimit = 5.0f;
        break;
    case 1:
        fRoketOilLimit = 10.0f;
        break;
    case 2:
        fRoketOilLimit = 20.0f;
        break;
    case 3:
        fRoketOilLimit = 30.0f;
        break;
    case 4:
        fRoketOilLimit = 40.0f;
        break;
    case 5:
        fRoketOilLimit = 50.0f;
        break;
    case 6:
        fRoketOilLimit = 60.0f;
        break;
    case 7:
        fRoketOilLimit = 70.0f;
        break;
    case 8:
        fRoketOilLimit = 80.0f;
        break;
    case 9:
        fRoketOilLimit = 90.0f;
        break;
    case 10:
    default:
        fRoketOilLimit = 100.0f;
    }
    if (0 < gGameSaveData.nUpgrade[5])
        fRoketRemainingOil = fRoketOilLimit;
    nGameMode = 1;
}

// 000185EC
- (void)InitGameControl
{
    nGameControlCnt = 0;
    for (int i = 0; i < TOUCHES; i++) {
        bGameControlLife[i] = NO;
        pGameControlPoint[i] = CGPointMake(-500, -500);
        nGameControlCommand[i] = 0;
    }
}

// 00018688
- (id)init
{
    self = [super init];
    if (self) {
        static const CGPoint kInfoPos[11] = { { 400, 230 }, { 400, 215 }, { 400, 200 }, { 400, 180 }, { 400, 165 }, { 400, 150 },
                                              { 60, 80 }, { 60, 65 }, { 60, 50 }, { 400, 135 }, { 60, 95 } };
        isTouchEnabled = YES;
        srand(time(NULL));
        bBGM_ON = NO;
        nRoketSound = 0;
        gbBestScore = 0;
        [self InitGameControl];
        [self InitGameData];
        [self InitGameMap];
        [self InitGameSanta];
        [self InitGameUI];

        // labels for GameDebugPrint, always empty in the released game
        for (int i = 0; i < 15; i++) {
            laGameInfo[i] = [Label labelWithString:@"" fontName:@"Arial" fontSize:12.0f];
            [laGameInfo[i] setPosition:CGPointMake(60, 240 - 15 * i)];
            [self addChild:laGameInfo[i] z:10];
        }
        for (int i = 4; i < 15; i++)
            [laGameInfo[i] setPosition:kInfoPos[i - 4]];

        MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"upgrade_help_n.png" selectedImage:@"upgrade_help_o.png" target:self selector:@selector(HelpBtn:)];
        Menu *menu = [Menu menuWithItems:item, nil];
        [menu setPosition:CGPointMake(0, 0)];
        [item setPosition:CGPointMake(452, 28)];
        [self addChild:menu z:10 tag:9001];
        bControlHelp = NO;
        if (gGameSaveData.nDay == 1) {
            item = [MenuItemImage itemFromNormalImage:@"help_control.png" selectedImage:@"help_control.png" target:self selector:@selector(ControlBtn:)];
            menu = [Menu menuWithItems:item, nil];
            [menu setPosition:CGPointMake(0, 0)];
            [item setPosition:CGPointMake(240, 160)];
            [self addChild:menu z:20 tag:9002];
            bControlHelp = YES;
        }
        [self schedule:@selector(GameTimer:) interval:0.05f];
    }
    return self;
}

// 00018CB4
- (void)ShowInputWindow
{
    // developer window for changing one flight constant; its buttons are never shown
    NSString *title;
    switch (nInputType) {
    case 1:
        title = [NSString stringWithFormat:@"최대속도 : %.2f", fGameSpeedLimit];        // top speed
        break;
    case 2:
        title = [NSString stringWithFormat:@"현재 가속도 : %.2f", fGameAcceleration];     // acceleration
        break;
    case 3:
        title = [NSString stringWithFormat:@"출발 속도 : %.2f", fGameStartSpeed];         // launch speed
        break;
    case 4:
        title = [NSString stringWithFormat:@"현재 공기저항 : %.2f", fGameAir];            // air resistance
        break;
    case 5:
        title = [NSString stringWithFormat:@"현재 시작높이 : %.2f", fStartHeight];        // start height
        break;
    case 6:
        title = [NSString stringWithFormat:@"현재 로켓파워 : %.2f", fRoketPower];         // rocket power
        break;
    case 7:
        title = [NSString stringWithFormat:@"현재 오일탱크 : %.0f", fRoketOilLimit];      // fuel tank
        break;
    }
    UIAlertView *alert = [[[UIAlertView alloc] init] retain];  // one release too few: it leaks
    [alert setDelegate:self];
    [alert setTitle:title];
    [alert setMessage:@" "];
    [alert addButtonWithTitle:@"Cancel"];
    [alert addButtonWithTitle:@"OK"];
    infoField = [[UITextField alloc] initWithFrame:CGRectMake(20, 45, 245, 25)];
    [infoField setBackgroundColor:[UIColor whiteColor]];
    [infoField setKeyboardType:2];
    [alert addSubview:infoField];
    [infoField becomeFirstResponder];
    [alert setTransform:CGAffineTransformMakeTranslation(0, 100)];
    [alert show];
    [alert release];
    [infoField release];
}

// 0001918C
- (void)GameUILoop
{
    [[self getChildByTag:1500] setPosition:GameuiBoardPos];
    int nNeedle = fGameSpeed / -1.66;
    CocosNode *node = [self getChildByTag:1501];
    [node setPosition:GameuiSpeedPos];
    [node setRotation:nNeedle];

    // the height gauge is a window onto a tall image, made anew every time
    [self removeChild:[self getChildByTag:1502] cleanup:YES];
    AtlasSpriteManager *manager = [AtlasSpriteManager spriteManagerWithFile:@"gameui_height.png" capacity:2];
    [self addChild:manager z:9 tag:1502];
    int nTop = fGameHeight * -4.0f + 400.0f;
    if (nTop < 0)
        nTop = 0;
    if (nTop > 400)
        nTop = 400;
    AtlasSprite *gauge = [AtlasSprite spriteWithRect:CGRectMake(0, nTop, 26, 80) spriteManager:manager];
    [gauge setPosition:GameuiHeightPos];
    [manager addChild:gauge];

    if (nGameInfotextCnt >= 0) {
        nGameInfotextCnt--;
        return;
    }
    // shift the text as it grows, so that its left end stays in place; labels 2 and 3 are the shadows
    NSString *text = [NSString stringWithFormat:@"Flight Duration : %.1f", fGameFlyTime];
    [laGameInfo2[0] setString:text];
    [laGameInfo2[2] setString:text];
    float dx = 0.0f;
    if (fGameFlyTime >= 1000.0f)
        dx = 15.0f;
    else if (fGameFlyTime >= 100.0f)
        dx = 10.0f;
    else if (fGameFlyTime >= 10.0f)
        dx = 5.0f;
    [laGameInfo2[0] setPosition:CGPointMake(dx + GameInfoPos[0].x, GameInfoPos[0].y)];
    [laGameInfo2[2] setPosition:CGPointMake(dx + GameInfoPos[0].x + 2, GameInfoPos[0].y - 3)];

    text = [NSString stringWithFormat:@"Distance : %.2f", fGameDistance];
    [laGameInfo2[1] setString:text];
    [laGameInfo2[3] setString:text];
    dx = 0.0f;
    if (fGameDistance >= 10000.0f)
        dx = 20.0f;
    else if (fGameDistance >= 1000.0f)
        dx = 15.0f;
    else if (fGameDistance >= 100.0f)
        dx = 10.0f;
    else if (fGameDistance >= 10.0f)
        dx = 5.0f;
    [laGameInfo2[1] setPosition:CGPointMake(dx + GameInfoPos[1].x, GameInfoPos[1].y)];
    [laGameInfo2[3] setPosition:CGPointMake(dx + GameInfoPos[1].x + 2, GameInfoPos[1].y - 3)];
    nGameInfotextCnt = 2;
}

// 00019710
- (void)InitGameUI
{
    // everything starts off the screen and slides in after the launch
    cgpControl[0] = CGPointMake(198, -160);
    cgpControl[1] = CGPointMake(282, -160);
    cgpControl[2] = CGPointMake(630, 90);
    bControlImg[0] = NO;
    bControlImg[1] = NO;
    bControlImg[2] = NO;
    Sprite *sprite = [Sprite spriteWithFile:@"game_control_left_n.png"];
    [sprite setPosition:cgpControl[0]];
    [self addChild:sprite z:10 tag:1000];
    sprite = [Sprite spriteWithFile:@"game_control_right_n.png"];
    [sprite setPosition:cgpControl[1]];
    [self addChild:sprite z:10 tag:1001];
    [sprite texture];
    cgsControl = [[sprite texture] contentSize];
    sprite = [Sprite spriteWithFile:@"game_control_roket_n.png"];
    [sprite setPosition:cgpControl[2]];
    [self addChild:sprite z:10 tag:1002];
    [sprite texture];
    cgsRoket = [[sprite texture] contentSize];

    GameuiBoardPos = CGPointMake(388, 478);
    GameuiSpeedPos = CGPointMake(374, 514);
    GameuiHeightPos = CGPointMake(465, 480);
    sprite = [Sprite spriteWithFile:@"gameui_fly.png"];
    [sprite setPosition:GameuiBoardPos];
    [self addChild:sprite z:10 tag:1500];
    sprite = [Sprite spriteWithFile:@"gameui_speed.png"];
    [sprite setPosition:GameuiSpeedPos];
    [self addChild:sprite z:10 tag:1501];
    AtlasSpriteManager *manager = [AtlasSpriteManager spriteManagerWithFile:@"gameui_height.png" capacity:2];
    [self addChild:manager z:9 tag:1502];
    AtlasSprite *gauge = [AtlasSprite spriteWithRect:CGRectMake(0, 400, 26, 80) spriteManager:manager];
    [gauge setPosition:GameuiHeightPos];
    [manager addChild:gauge];

    static const ccColor3B kShadow = { 77, 77, 77 };
    GameInfoPos[0] = CGPointMake(91, 308);
    GameInfoPos[1] = CGPointMake(70, 290);
    for (int i = 0; i < 4; i++)
        laGameInfo2[i] = [Label labelWithString:@"" fontName:@"ArialRoundedMTBold" fontSize:18.0f];
    [laGameInfo2[0] setPosition:GameInfoPos[0]];
    [self addChild:laGameInfo2[0] z:11];
    [laGameInfo2[1] setPosition:GameInfoPos[1]];
    [self addChild:laGameInfo2[1] z:11];
    [laGameInfo2[2] setPosition:CGPointMake(GameInfoPos[0].x + 2, GameInfoPos[0].y - 3)];
    [laGameInfo2[2] setColor:kShadow];
    [self addChild:laGameInfo2[2] z:10];
    [laGameInfo2[3] setPosition:CGPointMake(GameInfoPos[1].x + 2, GameInfoPos[1].y - 3)];
    [laGameInfo2[3] setColor:kShadow];
    [self addChild:laGameInfo2[3] z:10];
}

// 00019E1C
- (BOOL)CrushCircleToCircle:(CGPoint)pos Radius:(float)radius Pos2:(CGPoint)pos2 Radius2:(float)radius2
{
    float reach = radius + radius2;
    return reach * reach > cpvlengthsq(CGPointMake(pos.x - pos2.x, pos.y - pos2.y));
}

@end
