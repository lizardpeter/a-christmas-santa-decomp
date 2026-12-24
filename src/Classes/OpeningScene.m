// Faithful reconstruction of Classes/OpeningScene.m (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameData.h"
#include "Classes/OpeningScene.h"
#include "Classes/ReadyScene.h"

@implementation Opening

// 0002B440
+ (id)scene
{
    Scene *scene = [Scene node];
    [scene addChild:[Opening node]];
    return scene;
}

// 0002B49C
- (void)dealloc
{
    [super dealloc];
}

// 0002B4D8
- (void)ccTouchesEnded:(id)touches withEvent:(id)event
{
    // the story waits for a tap in three places
    if (nFrames == 28)
        nFrames = 29;
    if (nFrames == 41)
        nFrames = 42;
    if (nFrames != 54)
        return;
    [self NewGameData];
    [self NewOpenfeintData];
    Scene *scene = [Scene node];
    [scene addChild:[Ready node]];
    [[Director sharedDirector] replaceScene:scene];
}

// 0002B5D0
- (void)NewGameData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa2_game.sav"] UTF8String]);
    gGameSaveData.nMoney = 0;
    gGameSaveData.nDay = 1;
    gGameSaveData.bEnding = 0;
    for (int i = 0; i < 5; i++)
        gGameSaveData.nMission[i] = 1;
    gGameSaveData.nUpgrade[0] = 0;
    gGameSaveData.nUpgrade[1] = 0;
    gGameSaveData.nUpgrade[2] = 0;
    gGameSaveData.nUpgrade[3] = 0;
    gGameSaveData.nUpgrade[4] = 0;
    gGameSaveData.nUpgrade[5] = 0;
    gGameSaveData.nUpgrade[6] = 0;
    gGameSaveData.fBestSpeed = 0;
    gGameSaveData.fBestTime = 0;
    gGameSaveData.fBestDistance = 0;
    gGameSaveData.fBestHeight = 0;
    gGameSaveData.fBestSkid = 0;
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gGameSaveData, 1, sizeof(gGameSaveData), f);
        fclose(f);
    }
}

// 0002B6EC
- (void)NewOpenfeintData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa_openfeint.sav"] UTF8String]);
    gNewGameSaveData.nAchievement = 1;
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gNewGameSaveData, 1, sizeof(gNewGameSaveData), f);
        fclose(f);
    }
}

// 0002B7A8
- (void)OpeningTimer:(float)dt
{
    if (nFrames < 20)
        nFrames++;
    switch (nFrames) {
    case 20: {
        Sprite *sprite = [Sprite spriteWithFile:@"opening_scene_0_text_0.png"];
        [sprite setPosition:CGPointMake(240, 340)];
        [self addChild:sprite z:1 tag:1000];
        nFrames++;
        break;
    }
    case 21:
        [[self getChildByTag:1000] setPosition:CGPointMake(240, 300)];
        nFrames++;
        break;
    case 22:
        [[self getChildByTag:1000] setPosition:CGPointMake(240, 260)];
        nFrames++;
        break;
    case 23:
        [[self getChildByTag:1000] setPosition:CGPointMake(240, 270)];
        nFrames++;
        break;
    case 24: {
        Sprite *sprite = [Sprite spriteWithFile:@"opening_scene_0_text_1.png"];
        [sprite setPosition:CGPointMake(0, 200)];
        [self addChild:sprite z:1 tag:1001];
        nFrames++;
        break;
    }
    case 25:
        [[self getChildByTag:1001] setPosition:CGPointMake(100, 200)];
        nFrames++;
        break;
    case 26:
        [[self getChildByTag:1001] setPosition:CGPointMake(260, 200)];
        nFrames++;
        break;
    case 27:
        [[self getChildByTag:1001] setPosition:CGPointMake(240, 200)];
        nFrames++;
        break;
    case 29: {
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:50];
        [sprite setScale:10.0f];
        [self addChild:sprite z:2 tag:2000];
        nFrames++;
        break;
    }
    case 30: {
        [self removeChild:[self getChildByTag:2000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:100];
        [sprite setScale:10.0f];
        [self addChild:sprite z:2 tag:2000];
        nFrames++;
        break;
    }
    case 31: {
        [self removeChild:[self getChildByTag:2000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:200];
        [sprite setScale:10.0f];
        [self addChild:sprite z:2 tag:2000];
        nFrames++;
        break;
    }
    case 32: {
        [self removeChild:[self getChildByTag:2000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setScale:10.0f];
        [self addChild:sprite z:2 tag:2000];
        nFrames++;
        break;
    }
    case 33: {
        Sprite *sprite = [Sprite spriteWithFile:@"opening_scene_1_char.png"];
        [sprite setPosition:CGPointMake(60, 132)];
        [self addChild:sprite z:3 tag:2001];
        sprite = [Sprite spriteWithFile:@"opening_scene_1_text_1.png"];
        [sprite setPosition:CGPointMake(0, 280)];
        [self addChild:sprite z:3 tag:2002];
        nFrames++;
        break;
    }
    case 34:
        [[self getChildByTag:2001] setPosition:CGPointMake(160, 132)];
        [[self getChildByTag:2002] setPosition:CGPointMake(100, 280)];
        nFrames++;
        break;
    case 35:
        [[self getChildByTag:2001] setPosition:CGPointMake(260, 132)];
        [[self getChildByTag:2002] setPosition:CGPointMake(200, 280)];
        nFrames++;
        break;
    case 36:
        [[self getChildByTag:2001] setPosition:CGPointMake(300, 132)];
        [[self getChildByTag:2002] setPosition:CGPointMake(240, 280)];
        nFrames++;
        break;
    case 37: {
        Sprite *sprite = [Sprite spriteWithFile:@"opening_scene_1_text_0.png"];
        [sprite setPosition:CGPointMake(240, 0)];
        [self addChild:sprite z:3 tag:2003];
        nFrames++;
        break;
    }
    case 38:
        [[self getChildByTag:2003] setPosition:CGPointMake(240, 100)];
        nFrames++;
        break;
    case 39:
        [[self getChildByTag:2003] setPosition:CGPointMake(240, 250)];
        nFrames++;
        break;
    case 40:
        [[self getChildByTag:2003] setPosition:CGPointMake(240, 244)];
        nFrames++;
        break;
    case 42: {
        [self removeChild:[self getChildByTag:2001] cleanup:YES];
        [self removeChild:[self getChildByTag:2002] cleanup:YES];
        [self removeChild:[self getChildByTag:2003] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"opening_white.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setScale:10.0f];
        [self addChild:sprite z:3 tag:3000];
        nFrames++;
        break;
    }
    case 43: {
        [self removeChild:[self getChildByTag:3000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"opening_white.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:200];
        [sprite setScale:10.0f];
        [self addChild:sprite z:3 tag:3000];
        nFrames++;
        break;
    }
    case 44: {
        [self removeChild:[self getChildByTag:3000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"opening_white.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:100];
        [sprite setScale:10.0f];
        [self addChild:sprite z:3 tag:3000];
        nFrames++;
        break;
    }
    case 45:
        [self removeChild:[self getChildByTag:3000] cleanup:YES];
        nFrames++;
        break;
    case 46: {
        Sprite *sprite = [Sprite spriteWithFile:@"opening_scene_2_char.png"];
        [sprite setPosition:CGPointMake(500, 135)];
        [self addChild:sprite z:3 tag:3001];
        nFrames++;
        break;
    }
    case 47:
        [[self getChildByTag:3001] setPosition:CGPointMake(420, 135)];
        nFrames++;
        break;
    case 48:
        [[self getChildByTag:3001] setPosition:CGPointMake(320, 135)];
        nFrames++;
        break;
    case 49:
        [[self getChildByTag:3001] setPosition:CGPointMake(330, 135)];
        nFrames++;
        break;
    case 50: {
        Sprite *sprite = [Sprite spriteWithFile:@"opening_scene_2_char_arm.png"];
        [sprite setPosition:CGPointMake(220, 120)];
        [self addChild:sprite z:2 tag:3002];
        nFrames++;
        break;
    }
    case 51:
        [[self getChildByTag:3002] setPosition:CGPointMake(220, 100)];
        nFrames++;
        break;
    case 52:
        [[self getChildByTag:3002] setPosition:CGPointMake(220, 120)];
        nFrames++;
        break;
    case 53: {
        Sprite *sprite = [Sprite spriteWithFile:@"santa_eye_and_ending_0.png"];
        [sprite setPosition:CGPointMake(338, 180)];
        [self addChild:sprite z:3 tag:3003];
        [sprite runAction:[Repeat actionWithAction:[Animate actionWithAnimation:[Animation animationWithName:@"Opeing Eye" delay:0.1f images:@"santa_eye_and_ending_0.png", @"santa_eye_and_ending_1.png", @"santa_eye_and_ending_2.png", @"santa_eye_and_ending_3.png", @"common_none.png", nil]] times:1]];
        sprite = [Sprite spriteWithFile:@"opening_scene_2_text_0.png"];
        [sprite setPosition:CGPointMake(240, 280)];
        [self addChild:sprite z:3 tag:3004];
        nFrames++;
        break;
    }
    default:  // waiting for a tap
        break;
    }
}

// 0002C408
- (id)init
{
    self = [super init];
    if (self) {
        isTouchEnabled = YES;
        Sprite *sprite = [Sprite spriteWithFile:@"scene_0_base.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [self addChild:sprite z:0];
        sprite = [Sprite spriteWithFile:@"opening_scene_0_effect.png"];
        [sprite setPosition:CGPointMake(343, 74)];
        [self addChild:sprite z:0];
        [sprite runAction:[MoveTo actionWithDuration:3.0f position:CGPointMake(343, 54)]];
        nFrames = 0;
        [self schedule:@selector(OpeningTimer:) interval:0.1f];
    }
    return self;
}

@end
