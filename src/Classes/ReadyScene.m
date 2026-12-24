// Faithful reconstruction of Classes/ReadyScene.m (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameData.h"
#include "Classes/GameLoopScene.h"
#include "Classes/ReadyScene.h"

@implementation PageTransitionForward

// 0001D400
+ (id)transitionWithDuration:(float)duration scene:(id)scene
{
    return [self transitionWithDuration:duration scene:scene backwards:NO];
}

@end

@implementation PageTransitionBackward

// 0001D42C
+ (id)transitionWithDuration:(float)duration scene:(id)scene
{
    return [self transitionWithDuration:duration scene:scene backwards:YES];
}

@end

@implementation Ready

// 0001D458
+ (id)scene
{
    Scene *scene = [Scene node];
    [scene addChild:[Ready node]];
    return scene;
}

// 0001D4B4
- (void)dealloc
{
    [am pauseBackgroundMusic];
    [super dealloc];
}

// 0001D514
- (void)ReadyTimer:(float)dt
{
    if (nFrames < 30) {
        nFrames++;
        if (nFrames == 10) {
            if (gOptionSave.bSFX)
                [soundEngine playSound:3 channelGroupId:0 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            [self removeChild:[self getChildByTag:1000] cleanup:YES];
            [self removeChild:[self getChildByTag:1001] cleanup:YES];
            Sprite *sprite = [Sprite spriteWithFile:@"ready_face_1.png"];
            [sprite setPosition:CGPointMake(236, 158)];
            [self addChild:sprite z:1 tag:1000];
            [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:[Animation animationWithName:@"Ready Face" delay:0.1f images:@"ready_face_1.png", @"ready_face_2.png", nil]]]];
            sprite = [Sprite spriteWithFile:@"ready_arm_1.png"];
            [sprite setPosition:CGPointMake(327, 167)];
            [self addChild:sprite z:1 tag:1001];

            // the day, at most 99
            int nTens = gGameSaveData.nDay < 100 ? gGameSaveData.nDay / 10 : 9;
            int nOnes = gGameSaveData.nDay < 100 ? gGameSaveData.nDay % 10 : 9;
            sprite = [Sprite spriteWithFile:[NSString stringWithFormat:@"results_num_%d.png", nTens]];
            [sprite setPosition:CGPointMake(346, 186)];
            [self addChild:sprite z:2];
            sprite = [Sprite spriteWithFile:[NSString stringWithFormat:@"results_num_%d.png", nOnes]];
            [sprite setPosition:CGPointMake(358, 186)];
            [self addChild:sprite z:2];
        }
    } else {
        Scene *scene = [Scene node];
        [scene addChild:[GameLoop node]];
        [[Director sharedDirector] replaceScene:[PageTransitionForward transitionWithDuration:0.5f scene:scene]];
    }
}

// 0001DA5C
- (id)init
{
    self = [super init];
    if (self) {
        isTouchEnabled = YES;
        Sprite *sprite = [Sprite spriteWithFile:@"ready_house.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [self addChild:sprite z:0];
        sprite = [Sprite spriteWithFile:@"ready_face_0.png"];
        [sprite setPosition:CGPointMake(236, 158)];
        [self addChild:sprite z:1 tag:1000];
        sprite = [Sprite spriteWithFile:@"ready_arm_0.png"];
        [sprite setPosition:CGPointMake(326, 79)];
        [self addChild:sprite z:1 tag:1001];
        [self schedule:@selector(ReadyTimer:) interval:0.1f];
    }
    return self;
}

@end
