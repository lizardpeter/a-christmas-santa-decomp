// Faithful reconstruction of Classes/MainmenuScene.mm (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameData.h"
#include "Classes/MainmenuScene.h"
#include "Classes/OpeningScene.h"
#include "Classes/UpgradeScene.h"
#include "OpenFeint/OpenFeint.h"

@implementation Mainmenu

// 0001B0A0
+ (id)scene
{
    Scene *scene = [Scene node];
    [scene addChild:[Mainmenu node]];
    return scene;
}

// 0001B0FC
- (void)dealloc
{
    [super dealloc];
}

// 0001B138
- (void)ContinueBtn:(id)sender
{
    if (bPopup)
        return;
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    Scene *scene = [Scene node];
    if (gGameSaveData.nDay == 1)
        [scene addChild:[Opening node]];
    else
        [scene addChild:[Upgrade node]];
    [[Director sharedDirector] replaceScene:scene];
}

// 0001B298
- (void)OpenfeintBtn:(id)sender
{
    if (!bPopup) {
        if (gOptionSave.bSFX)
            [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
        [OpenFeint launchDashboard];
    }
}

// 0001B340
- (void)NewgameYes:(id)sender
{
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    Scene *scene = [Scene node];
    [scene addChild:[Opening node]];
    [[Director sharedDirector] replaceScene:scene];
}

// 0001B430
- (void)NewgameNo:(id)sender
{
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    [self removeChild:[self getChildByTag:5000] cleanup:YES];
    [self removeChild:[self getChildByTag:5001] cleanup:YES];
    bPopup = NO;
}

// 0001B51C
- (void)OptionClose:(id)sender
{
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    [self OptionSave];
    [self removeChild:[self getChildByTag:6000] cleanup:YES];
    [self removeChild:[self getChildByTag:6001] cleanup:YES];
    [self removeChild:[self getChildByTag:6002] cleanup:YES];
    [self removeChild:[self getChildByTag:6003] cleanup:YES];
    bPopup = NO;
}

// 0001B66C
- (void)OptionSave
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa2_option.sav"] UTF8String]);
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gOptionSave, 1, sizeof(gOptionSave), f);
        fclose(f);
    }
}

// 0001B71C
- (void)OptionSFX:(id)sender
{
    id pvVar1;
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    gOptionSave.bSFX = !gOptionSave.bSFX;
    [self removeChild:[self getChildByTag:6003] cleanup:YES];
    if (!gOptionSave.bSFX) {
        pvVar1 = [Sprite spriteWithFile:@"option_off.png"];
    } else {
        pvVar1 = [Sprite spriteWithFile:@"option_on.png"];
    }
    [pvVar1 setPosition:CGPointMake(364, 166)];
    [self addChild:pvVar1 z:21 tag:6003];
}

// 0001B8A4
- (void)OptionBGM:(id)sender
{
    id pvVar1;
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    gOptionSave.bBGM = !gOptionSave.bBGM;
    [self removeChild:[self getChildByTag:6002] cleanup:YES];
    if (!gOptionSave.bBGM) {
        pvVar1 = [Sprite spriteWithFile:@"option_off.png"];
    } else {
        pvVar1 = [Sprite spriteWithFile:@"option_on.png"];
    }
    [pvVar1 setPosition:CGPointMake(204, 166)];
    [self addChild:pvVar1 z:21 tag:6002];
}

// 0001BA24
- (void)OptionBtn:(id)sender
{
    id pvVar1;
    if (!bPopup) {
        if (gOptionSave.bSFX)
            [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
        pvVar1 = [Sprite spriteWithFile:@"option_base.png"];
        [pvVar1 setPosition:CGPointMake(240, 160)];
        [self addChild:pvVar1 z:20 tag:6000];
        if (!gOptionSave.bBGM) {
            pvVar1 = [Sprite spriteWithFile:@"option_off.png"];
        } else {
            pvVar1 = [Sprite spriteWithFile:@"option_on.png"];
        }
        [pvVar1 setPosition:CGPointMake(204, 166)];
        [self addChild:pvVar1 z:21 tag:6002];
        if (!gOptionSave.bSFX) {
            pvVar1 = [Sprite spriteWithFile:@"option_off.png"];
        } else {
            pvVar1 = [Sprite spriteWithFile:@"option_on.png"];
        }
        [pvVar1 setPosition:CGPointMake(364, 166)];
        [self addChild:pvVar1 z:21 tag:6003];
        bPopup = YES;
        nPopup = 0;
        MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"option_button_bgm_n.png" selectedImage:@"option_button_bgm_o.png" target:self selector:@selector(OptionBGM:)];
        MenuItemImage *item2 = [MenuItemImage itemFromNormalImage:@"option_button_sfx_n.png" selectedImage:@"option_button_sfx_o.png" target:self selector:@selector(OptionSFX:)];
        MenuItemImage *item3 = [MenuItemImage itemFromNormalImage:@"option_button_close_n.png" selectedImage:@"option_button_close_o.png" target:self selector:@selector(OptionClose:)];
        Menu *menu = [Menu menuWithItems:item, item2, item3, nil];
        [menu setPosition:CGPointMake(0, 0)];
        [item setPosition:CGPointMake(124, 166)];
        [item2 setPosition:CGPointMake(284, 166)];
        [item3 setPosition:CGPointMake(240, 110)];
        [self addChild:menu z:21 tag:6001];
    }
}

// 0001BDF8
- (void)NewGameBtn:(id)sender
{
    if (!bPopup) {
        if (gOptionSave.bSFX)
            [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
        if (gGameSaveData.nDay == 1) {
            Scene *scene = [Scene node];
            [scene addChild:[Opening node]];
            [[Director sharedDirector] replaceScene:scene];
        } else {
            Sprite *sprite = [Sprite spriteWithFile:@"newgame_base.png"];
            [sprite setPosition:CGPointMake(240, 160)];
            [self addChild:sprite z:20 tag:5000];
            bPopup = YES;
            nPopup = 0;
            MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"newgame_button_yes_n.png" selectedImage:@"newgame_button_yes_o.png" target:self selector:@selector(NewgameYes:)];
            MenuItemImage *item2 = [MenuItemImage itemFromNormalImage:@"newgame_button_no_n.png" selectedImage:@"newgame_button_no_o.png" target:self selector:@selector(NewgameNo:)];
            Menu *menu = [Menu menuWithItems:item, item2, nil];
            [menu setPosition:CGPointMake(0, 0)];
            [item setPosition:CGPointMake(180, 110)];
            [item2 setPosition:CGPointMake(300, 110)];
            [self addChild:menu z:21 tag:5001];
        }
    }
}

// 0001C0FC
- (void)MainmenuTimer:(float)dt
{
    if (nFrames < 10) {
        if (nFrames == 0)
            [am pauseBackgroundMusic];
        [self removeChild:[self getChildByTag:1000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_loding.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:~(nFrames * 25) & 255];
        [self addChild:sprite z:1 tag:1000];
        nFrames++;
    } else if (nFrames == 10) {
        [self removeChild:[self getChildByTag:1000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_char_0.png"];
        [sprite setPosition:CGPointMake(240, 140)];
        [sprite setScale:0.15f];
        [self addChild:sprite z:1 tag:1001];
        [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:[Animation animationWithName:@"Main Santa" delay:0.1f images:@"mainmenu_char_0.png", @"mainmenu_char_1.png", @"mainmenu_char_2.png", nil]]]];
        nFrames++;
    } else {
        if (nFrames == 30) {
            MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"mainmenu_newgame_n.png" selectedImage:@"mainmenu_newgame_o.png" target:self selector:@selector(NewGameBtn:)];
            MenuItemImage *item2 = [MenuItemImage itemFromNormalImage:@"mainmenu_continue_n.png" selectedImage:@"mainmenu_continue_o.png" target:self selector:@selector(ContinueBtn:)];
            MenuItemImage *item3 = [MenuItemImage itemFromNormalImage:@"mainmenu_option_n.png" selectedImage:@"mainmenu_option_o.png" target:self selector:@selector(OptionBtn:)];
            MenuItemImage *item4 = [MenuItemImage itemFromNormalImage:@"mainmenu_openfeint_n.png" selectedImage:@"mainmenu_openfeint_o.png" target:self selector:@selector(OpenfeintBtn:)];
            Menu *menu = [Menu menuWithItems:item, item2, item3, item4, nil];
            [menu setPosition:CGPointMake(0, 0)];
            [item setPosition:CGPointMake(110, 90)];
            [item2 setPosition:CGPointMake(300, 90)];
            [item3 setPosition:CGPointMake(190, 35)];
            [item4 setPosition:CGPointMake(380, 35)];
            [self addChild:menu z:10 tag:9000];
        }
        CGSize size = [[Director sharedDirector] displaySize];
        switch (nFrames) {
        case 11: {
            if (gOptionSave.bSFX)
                [soundEngine playSound:0 channelGroupId:0 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            CocosNode *node = [self getChildByTag:1001];
            [node setPosition:CGPointMake(240, 180)];
            [node setScale:0.3f];
            break;
        }
        case 12: {
            CocosNode *node = [self getChildByTag:1001];
            [node setPosition:CGPointMake(240, 200)];
            [node setScale:0.4f];
            break;
        }
        case 13: {
            CocosNode *node = [self getChildByTag:1001];
            [node setPosition:CGPointMake(240, 240)];
            [node setScale:0.5f];
            break;
        }
        case 14: {
            CocosNode *node = [self getChildByTag:1001];
            [node setPosition:CGPointMake(240, 250)];
            [node setScale:0.6f];
            break;
        }
        case 15: {
            CocosNode *node = [self getChildByTag:1001];
            [node setPosition:CGPointMake(240, 260)];
            [node setScale:0.7f];
            break;
        }
        case 16: {
            CocosNode *node = [self getChildByTag:1001];
            [node setPosition:CGPointMake(240, 260)];
            [node setScale:0.8f];
            break;
        }
        case 17: {
            if (gOptionSave.bSFX)
                [soundEngine playSound:1 channelGroupId:1 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
            [self removeChild:[self getChildByTag:1001] cleanup:YES];
            Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_char_0.png"];
            [sprite setPosition:CGPointMake(240, 130)];
            [sprite setScale:1.7f];
            [self addChild:sprite z:1 tag:1001];
            sprite = [Sprite spriteWithFile:@"mainmenu_glass_effect.png"];
            [sprite setPosition:CGPointMake(240, 160)];
            [self addChild:sprite z:1 tag:1002];
            break;
        }
        case 18:
            [[self camera] setEyeX:160.0f eyeY:230.0f eyeZ:size.height / 1.1566f];
            [[self camera] setCenterX:160.0f centerY:230.0f centerZ:0.0f];
            [[self camera] setUpX:0.0f upY:1.0f upZ:0.0f];
            break;
        case 19:
            [[self camera] restore];
            break;
        case 20:
            [[self camera] setEyeX:160.0f eyeY:235.0f eyeZ:size.height / 1.1566f];
            [[self camera] setCenterX:160.0f centerY:235.0f centerZ:0.0f];
            [[self camera] setUpX:0.0f upY:1.0f upZ:0.0f];
            break;
        case 21:
            [[self camera] restore];
            break;
        case 22: {
            Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_title_0.png"];
            [sprite setPosition:CGPointMake(240, 290)];
            [self addChild:sprite z:2 tag:1003];
            break;
        }
        case 23: {
            [self removeChild:[self getChildByTag:1003] cleanup:YES];
            Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_title_1.png"];
            [sprite setPosition:CGPointMake(240, 140)];
            [self addChild:sprite z:2 tag:1003];
            break;
        }
        case 24: {
            [[self getChildByTag:1001] setPosition:CGPointMake(240, 80)];
            [self removeChild:[self getChildByTag:1003] cleanup:YES];
            Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_title_0.png"];
            [sprite setPosition:CGPointMake(240, 230)];
            [self addChild:sprite z:2 tag:1003];
            break;
        }
        case 25: {
            [[self getChildByTag:1001] setPosition:CGPointMake(240, 30)];
            [self removeChild:[self getChildByTag:1003] cleanup:YES];
            Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_title_1.png"];
            [sprite setPosition:CGPointMake(240, 200)];
            [self addChild:sprite z:2 tag:1003];
            break;
        }
        case 26: {
            [[self getChildByTag:1001] setPosition:CGPointMake(240, -20)];
            [self removeChild:[self getChildByTag:1003] cleanup:YES];
            Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_title_0.png"];
            [sprite setPosition:CGPointMake(240, 220)];
            [self addChild:sprite z:2 tag:1003];
            [self removeChild:[self getChildByTag:1002] cleanup:YES];
            sprite = [Sprite spriteWithFile:@"mainmenu_glass_effect.png"];
            [sprite setPosition:CGPointMake(240, 160)];
            [sprite setOpacity:200];
            [self addChild:sprite z:1 tag:1002];
            break;
        }
        case 27: {
            [[self getChildByTag:1001] setPosition:CGPointMake(240, -80)];
            [self removeChild:[self getChildByTag:1002] cleanup:YES];
            Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_glass_effect.png"];
            [sprite setPosition:CGPointMake(240, 160)];
            [sprite setOpacity:160];
            [self addChild:sprite z:1 tag:1002];
            break;
        }
        case 28: {
            [[self getChildByTag:1001] setPosition:CGPointMake(240, -150)];
            [self removeChild:[self getChildByTag:1002] cleanup:YES];
            Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_glass_effect.png"];
            [sprite setPosition:CGPointMake(240, 160)];
            [sprite setOpacity:80];
            [self addChild:sprite z:1 tag:1002];
            break;
        }
        case 29:
            [self removeChild:[self getChildByTag:1002] cleanup:YES];
            bBGM_ON = YES;
            break;
        }
        if (nFrames <= 30)  // then the menu is complete and nothing moves
            nFrames++;
    }

    if (_appState == 2 && bBGM_ON) {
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
}

// 0001D24C
- (id)init
{
    self = [super init];
    if (self) {
        isTouchEnabled = YES;
        gOptionSave.bBGM = 0;
        Sprite *sprite = [Sprite spriteWithFile:@"mainmenu_background.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [self addChild:sprite z:0];
        sprite = [Sprite spriteWithFile:@"mainmenu_loding.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [self addChild:sprite z:1 tag:1000];
        bPopup = NO;
        nPopup = 0;
        nFrames = 0;
        bBGM_ON = NO;
        [self schedule:@selector(MainmenuTimer:) interval:0.05f];
    }
    return self;
}

@end
