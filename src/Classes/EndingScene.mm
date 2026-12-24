// Faithful reconstruction of Classes/EndingScene.mm (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameData.h"
#include "Classes/EndingScene.h"
#include "Classes/MainmenuScene.h"
#include "OpenFeint/OpenFeint.h"

static void Shift(CocosNode *parent, int tag, float dx)
{
    CocosNode *node = [parent getChildByTag:tag];
    [node setPosition:CGPointMake([node position].x + dx, [node position].y)];
}

static void AddPart(CocosNode *parent, NSString *file, CGPoint pos, int tag)
{
    Sprite *sprite = [Sprite spriteWithFile:file];
    [sprite setPosition:pos];
    [parent addChild:sprite z:1 tag:tag];
}

@implementation Ending

// 0002C5B8
+ (id)scene
{
    Scene *scene = [Scene node];
    [scene addChild:[Ending node]];
    return scene;
}

// 0002C614
- (void)dealloc
{
    [super dealloc];
}

// 0002C650
- (void)ccTouchesEnded:(id)touches withEvent:(id)event
{
    if (nFrames != 1000)
        return;
    Scene *scene = [Scene node];
    [scene addChild:[Mainmenu node]];
    [[Director sharedDirector] replaceScene:scene];
}

// 0002C6F8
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

// 0002C7A8
- (void)EndingTimer:(float)dt
{
    if (_appState == 2) {
        am = [CDAudioManager sharedManager];
        soundEngine = [am soundEngine];
        if (![am isBackgroundMusicPlaying]) {
            if (gOptionSave.bBGM) {
                [[am backgroundMusic] setVolume:1.0f];
                [am playBackgroundMusic:@"BGM_WISH.mp3" loop:YES];
            }
        } else if (!gOptionSave.bBGM) {
            [am pauseBackgroundMusic];
        }
    }
    switch (nFrames) {
    case 0:
        nFrames = 1;
        return;
    case 1: {
        [self removeChild:[self getChildByTag:1000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"opening_white.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:200];
        [sprite setScale:10.0f];
        [self addChild:sprite z:2 tag:1000];
        break;
    }
    case 2: {
        [self removeChild:[self getChildByTag:1000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"opening_white.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:100];
        [sprite setScale:10.0f];
        [self addChild:sprite z:2 tag:1000];
        break;
    }
    case 3:
        [self removeChild:[self getChildByTag:1000] cleanup:YES];
        break;
    case 4: {
        Sprite *sprite = [Sprite spriteWithFile:@"ending_text_0.png"];
        [sprite setPosition:CGPointMake(480, 280)];
        [self addChild:sprite z:2 tag:2000];
        [self removeChild:[self getChildByTag:1002] cleanup:YES];
        sprite = [Sprite spriteWithFile:@"ending_face_1.png"];
        [sprite setPosition:CGPointMake(pSantaView.x + 25, pSantaView.y - 2)];
        [self addChild:sprite z:1 tag:1002];
        break;
    }
    case 5: {
        [[self getChildByTag:2000] setPosition:CGPointMake(280, 280)];
        [self removeChild:[self getChildByTag:1002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"ending_face_2.png"];
        [sprite setPosition:CGPointMake(pSantaView.x + 25, pSantaView.y - 2)];
        [self addChild:sprite z:1 tag:1002];
        break;
    }
    case 6: {
        [[self getChildByTag:2000] setPosition:CGPointMake(120, 280)];
        [self removeChild:[self getChildByTag:1002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"face_normal.png"];
        [sprite setPosition:CGPointMake(pSantaView.x + 25, pSantaView.y - 2)];
        [self addChild:sprite z:1 tag:1002];
        break;
    }
    case 7:
        [[self getChildByTag:2000] setPosition:CGPointMake(130, 280)];
        break;
    case 8: {
        Sprite *sprite = [Sprite spriteWithFile:@"ending_text_1.png"];
        [sprite setPosition:CGPointMake(480, 280)];
        [self addChild:sprite z:2 tag:2001];
        [self removeChild:[self getChildByTag:1002] cleanup:YES];
        sprite = [Sprite spriteWithFile:@"ending_face_1.png"];
        [sprite setPosition:CGPointMake(pSantaView.x + 25, pSantaView.y - 2)];
        [self addChild:sprite z:1 tag:1002];
        break;
    }
    case 9: {
        [[self getChildByTag:2001] setPosition:CGPointMake(320, 280)];
        [self removeChild:[self getChildByTag:1002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"ending_face_2.png"];
        [sprite setPosition:CGPointMake(pSantaView.x + 25, pSantaView.y - 2)];
        [self addChild:sprite z:1 tag:1002];
        break;
    }
    case 10: {
        [[self getChildByTag:2001] setPosition:CGPointMake(330, 280)];
        [self removeChild:[self getChildByTag:1002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"face_normal.png"];
        [sprite setPosition:CGPointMake(pSantaView.x + 25, pSantaView.y - 2)];
        [self addChild:sprite z:1 tag:1002];
        nTextDelay = 0;
        break;
    }
    case 11: {
        if (nTextDelay <= 15) {
            nTextDelay++;
            return;
        }
        if (gOptionSave.bSFX)
            [soundEngine playSound:10 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
        Shift(self, 1001, -5);
        Shift(self, 1002, -5);
        Shift(self, 1003, -5);
        Shift(self, 1004, -5);
        Shift(self, 1005, -5);
        break;
    }
    case 12: {
        Shift(self, 1001, -10);
        Shift(self, 1002, -10);
        Shift(self, 1003, -10);
        Shift(self, 1004, -10);
        Shift(self, 1005, -10);
        break;
    }
    case 13: {
        Shift(self, 2000, -100);
        Shift(self, 2001, -100);
        Shift(self, 1001, 100);
        Shift(self, 1002, 100);
        Shift(self, 1003, 100);
        Shift(self, 1004, 100);
        Shift(self, 1005, 100);
        break;
    }
    case 14: {
        Shift(self, 2000, -100);
        Shift(self, 2001, -100);
        Shift(self, 1001, 200);
        Shift(self, 1002, 200);
        Shift(self, 1003, 200);
        Shift(self, 1004, 200);
        Shift(self, 1005, 200);
        break;
    }
    case 15:
        [self removeChild:[self getChildByTag:2000] cleanup:YES];
        [self removeChild:[self getChildByTag:2001] cleanup:YES];
        [self removeChild:[self getChildByTag:1001] cleanup:YES];
        [self removeChild:[self getChildByTag:1002] cleanup:YES];
        [self removeChild:[self getChildByTag:1003] cleanup:YES];
        [self removeChild:[self getChildByTag:1004] cleanup:YES];
        [self removeChild:[self getChildByTag:1005] cleanup:YES];
        break;
    case 16: {
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:50];
        [sprite setScale:10.0f];
        [self addChild:sprite z:3 tag:3000];
        break;
    }
    case 17: {
        [self removeChild:[self getChildByTag:3000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:100];
        [sprite setScale:10.0f];
        [self addChild:sprite z:3 tag:3000];
        break;
    }
    case 18: {
        [self removeChild:[self getChildByTag:3000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setOpacity:200];
        [sprite setScale:10.0f];
        [self addChild:sprite z:3 tag:3000];
        break;
    }
    case 19: {
        [self removeChild:[self getChildByTag:3000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg2.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setScale:10.0f];
        [self addChild:sprite z:3 tag:3000];
        break;
    }
    case 20: {
        Sprite *sprite;
        // the good ending needs Santa to finish within 45 days
        if (gGameSaveData.nDay < 46)
            sprite = [Sprite spriteWithFile:@"goodend_tree.png"];
        else
            sprite = [Sprite spriteWithFile:@"badend_tree.png"];
        [sprite setPosition:CGPointMake(140, gGameSaveData.nDay < 46 ? 130 : 118)];
        [self addChild:sprite z:3 tag:3000];
        break;
    }
    case 21: {
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_char_1.png"];
        [sprite setPosition:CGPointMake(440, 106)];
        [self addChild:sprite z:3 tag:3001];
        break;
    }
    case 22:
        [[self getChildByTag:3001] setPosition:CGPointMake(420, 126)];
        break;
    case 23:
        [[self getChildByTag:3001] setPosition:CGPointMake(400, 106)];
        break;
    case 24:
        [[self getChildByTag:3001] setPosition:CGPointMake(380, 126)];
        break;
    case 25:
        [[self getChildByTag:3001] setPosition:CGPointMake(360, 106)];
        break;
    case 26:
        [[self getChildByTag:3001] setPosition:CGPointMake(340, 126)];
        break;
    case 27:
        [[self getChildByTag:3001] setPosition:CGPointMake(320, 106)];
        if (gGameSaveData.nDay < 46) {
            nFrames = 100;
        } else {
            nFrames = 200;
        }
        return;
    case 100: {
        [self removeChild:[self getChildByTag:3001] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_char_2_0.png"];
        [sprite setPosition:CGPointMake(320, 106)];
        [self addChild:sprite z:3 tag:3001];
        break;
    }
    case 101: {
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_0.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        nTextDelay = 0;
        break;
    }
    case 102: {
        if (nTextDelay <= 15)
            nTextDelay++;
        else
            nFrames = 103;
        return;
    }
    case 103: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_0.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:200];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 104: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_0.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:160];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 105: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_0.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:80];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 106:
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        break;
    case 107: {
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        nTextDelay = 0;
        break;
    }
    case 108: {
        if (nTextDelay <= 15)
            nTextDelay++;
        else
            nFrames = 109;
        return;
    }
    case 109: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:200];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 110: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:160];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 111: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:80];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 112:
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        break;
    case 113: {
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_n_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 114: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_n_2.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 115: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_n_3.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 116: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_n_4.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 117: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_n_5.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 118: {
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_n_6.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        break;
    }
    case 119:
        [self removeChild:[self getChildByTag:3002] cleanup:YES];
        break;
    case 120: {
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_text_2.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:3002];
        [self removeChild:[self getChildByTag:3001] cleanup:YES];
        sprite = [Sprite spriteWithFile:@"goodend_char_3_body.png"];
        [sprite setPosition:CGPointMake(315, 99)];
        [self addChild:sprite z:3 tag:3001];
        sprite = [Sprite spriteWithFile:@"goodend_char_3_face.png"];
        [sprite setPosition:CGPointMake(318, 144)];
        [self addChild:sprite z:3];
        [sprite runAction:[JumpTo actionWithDuration:0.8f position:CGPointMake(318, 144) height:-4.0f jumps:4]];
        sprite = [Sprite spriteWithFile:@"goodend_char_3_arm_0.png"];
        [sprite setPosition:CGPointMake(382, 184)];
        [self addChild:sprite z:3];
        [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:[Animation animationWithName:@"Santa Arm" delay:0.1f images:@"goodend_char_3_arm_0.png", @"goodend_char_3_arm_1.png", @"goodend_char_3_arm_2.png", @"goodend_char_3_arm_1.png", nil]]]];
        nFrames = 1000;
        return;
    }
    case 200: {
        [self removeChild:[self getChildByTag:3001] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_char_0_0.png"];
        [sprite setPosition:CGPointMake(320, 106)];
        [self addChild:sprite z:3 tag:3001];
        sprite = [Sprite spriteWithFile:@"badend_text_0.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:4000];
        break;
    }
    case 201: {
        [self removeChild:[self getChildByTag:3001] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_char_0_1.png"];
        [sprite setPosition:CGPointMake(320, 106)];
        [self addChild:sprite z:3 tag:3001];
        nTextDelay = 0;
        break;
    }
    case 202: {
        if (nTextDelay <= 9)
            nTextDelay++;
        else
            nFrames = 203;
        return;
    }
    case 203: {
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_0.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:200];
        [self addChild:sprite z:3 tag:4000];
        break;
    }
    case 204: {
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_0.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:160];
        [self addChild:sprite z:3 tag:4000];
        break;
    }
    case 205: {
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_0.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:80];
        [self addChild:sprite z:3 tag:4000];
        break;
    }
    case 206:
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        break;
    case 207: {
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:4000];
        [self removeChild:[self getChildByTag:3001] cleanup:YES];
        sprite = [Sprite spriteWithFile:@"badend_char_0_1.png"];
        [sprite setPosition:CGPointMake(320, 106)];
        [self addChild:sprite z:3 tag:3001];
        [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:[Animation animationWithName:@"Santa Bad" delay:0.1f images:@"badend_char_0_1.png", @"badend_char_0_2.png", nil]]]];
        nTextDelay = 0;
        break;
    }
    case 208: {
        if (nTextDelay <= 19)
            nTextDelay++;
        else
            nFrames = 209;
        return;
    }
    case 209:
        nFrames = 210;
        return;
    case 210: {
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:200];
        [self addChild:sprite z:3 tag:4000];
        break;
    }
    case 211: {
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:160];
        [self addChild:sprite z:3 tag:4000];
        break;
    }
    case 212: {
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_1.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [sprite setOpacity:80];
        [self addChild:sprite z:3 tag:4000];
        break;
    }
    case 213: {
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        [self removeChild:[self getChildByTag:3001] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"goodend_char_2_0.png"];
        [sprite setPosition:CGPointMake(320, 106)];
        [self addChild:sprite z:3 tag:3001];
        break;
    }
    case 214: {
        [self removeChild:[self getChildByTag:3001] cleanup:YES];
        Sprite *sprite = [Sprite spriteWithFile:@"badend_char_1_1.png"];
        [sprite setPosition:CGPointMake(320, 84)];
        [self addChild:sprite z:4 tag:3001];
        sprite = [Sprite spriteWithFile:@"badend_char_1_0.png"];
        [sprite setPosition:CGPointMake(316, 150)];
        [self addChild:sprite z:3 tag:5001];
        sprite = [Sprite spriteWithFile:@"badend_char_1_2.png"];
        [sprite setPosition:CGPointMake(316, 122)];
        [self addChild:sprite z:5 tag:5002];
        break;
    }
    case 215: {
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_2.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3 tag:4000];
        nTextDelay = 0;
        break;
    }
    case 216:
        if (nTextDelay < 20) {
            nTextDelay++;
            // Santa trembles
            [[self getChildByTag:5001] setPosition:CGPointMake(320, nTextDelay & 1 ? 148 : 150)];
            [[self getChildByTag:5002] setPosition:CGPointMake(316, nTextDelay & 1 ? 120 : 122)];
        } else {
            nFrames = 217;
        }
        return;
    case 217:
        [self removeChild:[self getChildByTag:4000] cleanup:YES];
        break;
    case 218: {
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_3.png"];
        [sprite setPosition:CGPointMake(240, 296)];
        [self addChild:sprite z:3];
        nTextDelay = 0;
        break;
    }
    case 219: {
        if (nTextDelay <= 9) {
            nTextDelay++;
            return;
        }
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_4.png"];
        [sprite setPosition:CGPointMake(240, 270)];
        [self addChild:sprite z:3];
        nTextDelay = 0;
        break;
    }
    case 220: {
        if (nTextDelay <= 9) {
            nTextDelay++;
            return;
        }
        Sprite *sprite = [Sprite spriteWithFile:@"badend_text_5.png"];
        [sprite setPosition:CGPointMake(240, 236)];
        [self addChild:sprite z:3];
        break;
    }
    case 221:
        nFrames = 1000;
        return;
    default:  // 1000: over, waiting for a tap
        return;
    }
    nFrames++;
}

// 0002FD9C
- (id)init
{
    self = [super init];
    if (self) {
        isTouchEnabled = YES;
        srand(time(NULL));
        Sprite *sprite = [Sprite spriteWithFile:@"game_map_bg.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setScale:10.0f];
        [self addChild:sprite z:0];
        sprite = [Sprite spriteWithFile:@"opening_white.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [sprite setScale:10.0f];
        [self addChild:sprite z:2 tag:1000];
        for (int i = 0; i < 5; i++) {
            int n = rand() % 3;
            if (n == 0)
                sprite = [Sprite spriteWithFile:@"map_cloud_1.png"];
            else if (n == 1)
                sprite = [Sprite spriteWithFile:@"map_cloud_2.png"];
            else if (n == 2)
                sprite = [Sprite spriteWithFile:@"map_cloud_3.png"];
            int x = rand() % 480;
            int y = rand() % 320;
            [sprite setPosition:CGPointMake(x, y)];
            [self addChild:sprite z:1];
        }

        // Santa as last equipped
        pSantaView = CGPointMake(220, 160);
        AddPart(self, @"side_char_body.png", pSantaView, 1001);
        AddPart(self, @"face_normal.png", CGPointMake(pSantaView.x + 25, pSantaView.y - 2), 1002);
        switch (gGameSaveData.nUpgrade[4]) {
        case 0:
            AddPart(self, @"side_char_0_arm.png", CGPointMake(pSantaView.x - 15, pSantaView.y + 6), 1003);
            break;
        case 1:
            AddPart(self, @"side_char_1_arm.png", CGPointMake(pSantaView.x - 12, pSantaView.y + 34), 1003);
            break;
        case 2:
            AddPart(self, @"side_char_2_arm.png", CGPointMake(pSantaView.x - 29, pSantaView.y + 45), 1003);
            break;
        case 3:
            AddPart(self, @"side_char_3_arm.png", CGPointMake(pSantaView.x - 13, pSantaView.y + 28), 1003);
            break;
        case 4:
            AddPart(self, @"side_char_4_arm.png", CGPointMake(pSantaView.x - 7, pSantaView.y + 32), 1003);
            break;
        case 5:
            AddPart(self, @"side_char_5_arm.png", CGPointMake(pSantaView.x - 17, pSantaView.y + 36), 1003);
            break;
        }
        switch (gGameSaveData.nUpgrade[5]) {
        case 1:
            AddPart(self, @"side_char_1_roket.png", CGPointMake(pSantaView.x - 18, pSantaView.y - 14), 1004);
            break;
        case 2:
            AddPart(self, @"side_char_2_roket.png", CGPointMake(pSantaView.x - 18, pSantaView.y - 12), 1004);
            break;
        case 3:
            AddPart(self, @"side_char_3_roket.png", CGPointMake(pSantaView.x - 18, pSantaView.y - 12), 1004);
            break;
        case 4:
            AddPart(self, @"side_char_4_roket.png", CGPointMake(pSantaView.x - 21, pSantaView.y - 14), 1004);
            break;
        case 5:
            AddPart(self, @"side_char_5_roket.png", CGPointMake(pSantaView.x - 18, pSantaView.y - 16), 1004);
            break;
        }
        if (gGameSaveData.nUpgrade[5]) {
            sprite = [Sprite spriteWithFile:@"fire_lev3_3.png"];
            [sprite setPosition:CGPointMake(pSantaView.x - 135, pSantaView.y - 14)];
            [self addChild:sprite z:1 tag:1005];
            [sprite runAction:[RepeatForever actionWithAction:[Animate actionWithAnimation:
                [Animation animationWithName:@"Roket Ani" delay:0.1f images:@"fire_lev3_3.png", @"fire_lev3_4.png", @"fire_lev3_5.png",
                 @"fire_lev3_4.png", nil]]]];
        }

        if (gGameSaveData.nDay < gGameSaveData.nBestDays) {
            gGameSaveData.nBestDays = gGameSaveData.nDay;
            [OFHighScoreService setHighScore:gGameSaveData.nBestDays forLeaderboard:@"81753" onSuccess:OFDelegate() onFailure:OFDelegate()];
        }
        gGameSaveData.bEnding = 1;
        gGameSaveData.nDay++;
        [self SaveGameData];
        nFrames = 0;
        [self schedule:@selector(EndingTimer:) interval:0.1f];
    }
    return self;
}

@end
