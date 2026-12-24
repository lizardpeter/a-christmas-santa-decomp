// Faithful reconstruction of Classes/GameLoopScene.mm (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameLoopScene.h"
#include "Classes/GameData.h"

@interface CDAudioManager : NSObject
- (void)pauseBackgroundMusic;
@end
@interface Ending : Layer
@end
@interface OFAchievementService : NSObject
+ (void)unlockAchievement:(NSString *)achievementId;
@end

extern "C" CDAudioManager *am;  // Classes/LoadingScene.m
extern "C" float cpvlengthsq(CGPoint v);  // Chipmunk/src/cpVect.c

static const double kDegToRad = M_PI / 180.0;

@implementation GameLoop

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

// 00019E1C
- (BOOL)CrushCircleToCircle:(CGPoint)pos Radius:(float)radius Pos2:(CGPoint)pos2 Radius2:(float)radius2
{
    float reach = radius + radius2;
    return reach * reach > cpvlengthsq(CGPointMake(pos.x - pos2.x, pos.y - pos2.y));
}

@end
