// Faithful reconstruction of Classes/MissionScene.mm (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameData.h"
#include "Classes/MissionScene.h"
#include "Classes/UpgradeScene.h"
#include "Drawing.h"
#include "OpenFeint/OpenFeint.h"

// Goal and reward of each mission by stage. After the fifth stage only the unreachable last entry is left.
static const int kGoal[5][6] = {
    { 7, 15, 55, 100, 300, 9999 },             // distance, in the units of fGameDistance
    { 6, 10, 30, 50, 99, 999 },                // height, shown times 100
    { 95, 115, 165, 225, 295, 999 },           // speed
    { 6, 15, 30, 70, 200, 9999 },              // flight time
    { 9999, 9999, 9999, 9999, 9999, 9999 },    // hidden: special flights, no goal shown
};
static const int kMoney[5][6] = {
    { 141, 457, 2722, 11170, 74790, 0 },
    { 28, 91, 544, 2234, 14958, 0 },
    { 28, 91, 544, 2234, 14958, 0 },
    { 84, 274, 1633, 6702, 44874, 0 },
    { 28, 91, 544, 2234, 14958, 0 },
};
// height of the five mission rows on the board
static const int kRowY[5] = { 231, 185, 139, 93, 47 };

static void SetGoals(int *nMissionGoal, int *nMissionMoney)
{
    for (int i = 0; i < 5; i++) {
        int nStage = gGameSaveData.nMission[i];
        int n = nStage >= 1 && nStage <= 5 ? nStage - 1 : 5;
        nMissionGoal[i] = kGoal[i][n];
        nMissionMoney[i] = kMoney[i][n];
    }
}

// Up to four digits, right-aligned at x = 285; 9999 for anything larger
static void AddGoal(CocosNode *parent, NSString *format, int value, int y, int z)
{
    if (value >= 10000)
        value = 9999;
    int nDivisor = value >= 1000 ? 1000 : value >= 100 ? 100 : value >= 10 ? 10 : 1;
    int x = nDivisor == 1000 ? 252 : nDivisor == 100 ? 263 : nDivisor == 10 ? 274 : 285;
    for (; nDivisor; nDivisor /= 10, x += 11)
        AddImage(parent, [NSString stringWithFormat:format, value / nDivisor % 10], CGPointMake(x, y), z);
}

static void AddMissionRows(Mission *self, const int *nMissionGoal, const int *nMissionMoney, int z, int zMoney)
{
    static NSString *const kFormat[5] = { @"distance_num_%d.png", @"altitude_num_%d.png", @"speed_num_%d.png",
                                          @"duration_num_%d.png", @"hidden_num_%d.png" };
    for (int i = 0; i < 5; i++) {
        AddImage(self, [NSString stringWithFormat:kFormat[i], gGameSaveData.nMission[i]], CGPointMake(133, kRowY[i]), z);
        if (i < 4)
            AddGoal(self, kFormat[i], i == 1 ? nMissionGoal[i] * 100 : nMissionGoal[i], kRowY[i], z);
        [self PrintMoney:nMissionMoney[i] PosY:kRowY[i] z:zMoney];
    }
}

@implementation Mission

// 0001DC18
+ (id)scene
{
    Scene *scene = [Scene node];
    [scene addChild:[Mission node]];
    return scene;
}

// 0001DC74
- (void)dealloc
{
    [super dealloc];
}

// 0001DCB0
- (void)MissionNextBtn:(id)sender
{
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    [self SaveGameData];
    Scene *scene = [Scene node];
    [scene addChild:[Upgrade node]];
    [[Director sharedDirector] replaceScene:scene];
}

// 0001DDB8
- (void)SaveGameData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa2_game.sav"] UTF8String]);
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gGameSaveData, 1, sizeof(gGameSaveData), f);
        fclose(f);
    }
}

// 0001DE68
- (void)NowMoney
{
    if (bFirstMoney) {
        for (int i = 0; i < 10; i++)
            [self removeChild:[self getChildByTag:9000 + i] cleanup:YES];
    }

    AddAmount(self, @"upgrade_money_d.png", @"upgrade_money_%d.png", gGameSaveData.nMoney, 299, 10, 9000);
    bFirstMoney = YES;
}

// 0001ED24
- (void)PrintMoney:(int)money PosY:(int)y z:(int)z
{
    static const int kLeft[6] = { 400, 396, 392, 388, 388, 384 };  // by number of digits
    if (money >= 1000000)
        money = 999999;
    int nDivisor = 1, nDigits = 0;
    for (; nDivisor < 100000 && money / nDivisor >= 10; nDivisor *= 10)
        nDigits++;
    for (int x = kLeft[nDigits]; nDivisor; money %= nDivisor, nDivisor /= 10, x += 8)
        AddImage(self, [NSString stringWithFormat:@"upgrade_money_%d.png", money / nDivisor], CGPointMake(x, y), z);
}

// 0001F898
- (void)MissionSetup2
{
    SetGoals(nMissionGoal, nMissionMoney);
    AddMissionRows(self, nMissionGoal, nMissionMoney, 3, 8);
}

// 00021820
- (void)MissionSetup
{
    SetGoals(nMissionGoal, nMissionMoney);
    AddMissionRows(self, nMissionGoal, nMissionMoney, 2, 6);
}

// 000237A8
- (void)NextMission
{
    const BOOL bDone[5] = { gGameSaveData.fBestDistance >= nMissionGoal[0], gGameSaveData.fBestHeight >= nMissionGoal[1],
                            gGameSaveData.fBestSpeed >= nMissionGoal[2], gGameSaveData.fBestTime >= nMissionGoal[3],
                            gNewGameSaveData.nAchievement > gGameSaveData.nMission[4] };
    for (int i = 0; i < 5; i++) {
        if (!bDone[i])
            continue;
        [self removeChild:[self getChildByTag:1000 + i] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"mission_complete_4.png"];
        [sprite setPosition:CGPointMake(240, kRowY[i] + 2)];
        [self addChild:sprite z:4 tag:1000 + i];
        [sprite runAction:[Repeat actionWithAction:[Animate actionWithAnimation:
            [Animation animationWithName:@"Mission Complete" delay:0.15f images:@"mission_complete_4.png", @"mission_complete_5.png",
             @"mission_complete_6.png", @"mission_complete_7.png", @"mission_complete_7.png", @"mission_complete_7.png",
             @"mission_complete_8.png", @"mission_complete_9.png", @"common_none.png", nil]] times:1]];
        gGameSaveData.nMission[i]++;
    }

    // a second board over the first, with the new goals
    AddImage(self, @"mission_board.png", CGPointMake(240, 160), 3);
    AddImage(self, @"mission_text_name.png", CGPointMake(217, 139), 3);
    for (int i = 0; i < 5; i++)
        AddImage(self, @"mission_icon_money.png", CGPointMake(390, kRowY[i] + 2), 7);
    [self MissionSetup2];
}

// 000241D8
- (void)MissionCehk
{
    bMissionClear = NO;
    const BOOL bDone[5] = { gGameSaveData.fBestDistance >= nMissionGoal[0], gGameSaveData.fBestHeight >= nMissionGoal[1],
                            gGameSaveData.fBestSpeed >= nMissionGoal[2], gGameSaveData.fBestTime >= nMissionGoal[3],
                            gNewGameSaveData.nAchievement > gGameSaveData.nMission[4] };
    for (int i = 0; i < 5; i++) {
        if (!bDone[i])
            continue;
        Sprite *sprite = [Sprite spriteWithFile:@"mission_complete_0.png"];
        [sprite setPosition:CGPointMake(240, kRowY[i] + 2)];
        [self addChild:sprite z:3 tag:1000 + i];
        [sprite runAction:[Repeat actionWithAction:[Animate actionWithAnimation:
            [Animation animationWithName:@"Mission Complete" delay:0.1f images:@"mission_complete_0.png", @"mission_complete_1.png",
             @"mission_complete_2.png", @"mission_complete_3.png", nil]] times:1]];
        nAddMoney += nMissionMoney[i];
        bMissionClear = YES;
    }
}

// 0002493C
- (void)MissionTimer:(float)dt
{
    if (_appState == 2) {
        am = [CDAudioManager sharedManager];
        soundEngine = [am soundEngine];
        if (![am isBackgroundMusicPlaying]) {
            if (gOptionSave.bBGM) {
                [[am backgroundMusic] setVolume:0.8f];
                [am playBackgroundMusic:@"BGM_GAME.mp3" loop:YES];
            }
        } else if (!gOptionSave.bBGM) {
            [am pauseBackgroundMusic];
        }
    }

    if (nFrames < 20) {
        nFrames++;
    } else if (nFrames == 20) {
        nAddMoney = 0;
        [self MissionCehk];
        if (bMissionClear && gOptionSave.bSFX) {
            [soundEngine playSound:15 channelGroupId:0 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            [soundEngine playSound:16 channelGroupId:1 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
        }
        nFrames++;
    } else if (nFrames == 21) {
        // count the reward into the purse, in steps that shrink with what is left
        if (!bMissionClear) {
            nFrames = 100;
        } else if (nAddMoney > 0) {
            int nStep = nAddMoney >= 100000 ? 100000 : nAddMoney >= 10000 ? 10000 : nAddMoney >= 1000 ? 1000
                      : nAddMoney >= 100 ? 100 : nAddMoney >= 20 ? 10 : 1;
            gGameSaveData.nMoney += nStep;
            nAddMoney -= nStep;
            [self NowMoney];
        } else {
            nFrames = 22;
        }
    } else if (nFrames == 22) {
        [self NextMission];
        nFrames = 100;
    } else if (nFrames == 100) {
        MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"upgrade_next_n.png" selectedImage:@"upgrade_next_o.png" target:self selector:@selector(MissionNextBtn:)];
        Menu *menu = [Menu menuWithItems:item, nil];
        [menu setPosition:CGPointMake(0, 0)];
        [item setPosition:CGPointMake(240, 18)];
        [self addChild:menu z:10];
        nFrames++;
    }
}

// 00024DF8
- (id)init
{
    self = [super init];
    if (self) {
        static NSString *const kIcon[5] = { @"mission_icon_distance.png", @"mission_icon_altitude.png", @"mission_icon_speed.png",
                                            @"mission_icon_duration.png", @"mission_icon_hidden.png" };
        isTouchEnabled = YES;
        AddImage(self, @"ready_house.png", CGPointMake(240, 160), 0);
        AddImage(self, @"mission_board.png", CGPointMake(240, 160), 1);
        AddImage(self, @"mission_text_name.png", CGPointMake(217, 139), 2);
        AddImage(self, @"upgrade_money_box.png", CGPointMake(408, 299), 10);
        AddImage(self, @"upgrade_money.png", CGPointMake(375, 299), 10);
        bFirstMoney = NO;
        [self NowMoney];
        for (int i = 0; i < 5; i++)
            AddImage(self, kIcon[i], CGPointMake(76, kRowY[i] + 2), 6);
        for (int i = 0; i < 5; i++)
            AddImage(self, @"mission_icon_money.png", CGPointMake(390, kRowY[i] + 2), 6);

        if (gGameSaveData.fBestDistance > gGameSaveData.nSentDistance) {
            gGameSaveData.nSentDistance = gGameSaveData.fBestDistance;
            [OFHighScoreService setHighScore:gGameSaveData.nSentDistance forLeaderboard:@"81763" onSuccess:OFDelegate() onFailure:OFDelegate()];
        }
        [self MissionSetup];
        nFrames = 0;
        [self schedule:@selector(MissionTimer:) interval:0.05f];
    }
    return self;
}

@end
