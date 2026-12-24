// Faithful reconstruction of Classes/LoadingScene.m (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameData.h"
#include "Classes/LoadingScene.h"
#include "Classes/MainmenuScene.h"

int _appState;
CDAudioManager *am;
GameSaveData gGameSaveData;
OpenfeintSaveData gNewGameSaveData;
OptionSave gOptionSave;
int gbBestScore;
CDSoundEngine *soundEngine;

@implementation Loading

// 00019E98
+ (id)scene
{
    Scene *scene = [Scene node];
    [scene addChild:[Loading node]];
    return scene;
}

// 00019EF4
- (id)init
{
    self = [super init];
    if (self) {
        isTouchEnabled = YES;
        Sprite *sprite = [Sprite spriteWithFile:@"loading_bg.png"];
        [sprite setPosition:CGPointMake(240, 160)];
        [self addChild:sprite z:0];
        [self LoadOptionData];
        [self LoadGameData];
        [self LoadOpenfeintData];
        if (gGameSaveData.nBestDays == 0)
            gGameSaveData.nBestDays = 99;
        nFrames = 0;
        [self schedule:@selector(LoadingTimer:) interval:0.1f];
    }
    return self;
}

// 0001A05C
- (void)dealloc
{
    [super dealloc];
}

// 0001A098
- (void)LoadingTimer:(float)dt
{
    if (nFrames < 10) {
        if (nFrames == 5) {
            // load these images now, so that the first scenes don't stall
            [Sprite spriteWithFile:@"mainmenu_background.png"];
            [Sprite spriteWithFile:@"mainmenu_glass_effect.png"];
            [Sprite spriteWithFile:@"mainmenu_title_0.png"];
            [Sprite spriteWithFile:@"mainmenu_title_1.png"];
            [Sprite spriteWithFile:@"map_background2.png"];
            [Sprite spriteWithFile:@"map_ground2.png"];
            [Sprite spriteWithFile:@"map_tree_01.png"];
            [Sprite spriteWithFile:@"map_tree_02.png"];
            [Sprite spriteWithFile:@"map_tree_03.png"];
            [Sprite spriteWithFile:@"launcher_base.png"];
            [Sprite spriteWithFile:@"launcher_base_sled.png"];
            [Sprite spriteWithFile:@"help_control.png"];
        }
        if (nFrames == 8)
            [self GameSoundInit];
        nFrames++;
    } else if (_appState == 2) {
        am = [CDAudioManager sharedManager];
        soundEngine = [am soundEngine];
        Scene *scene = [Scene node];
        [scene addChild:[Mainmenu node]];
        [[Director sharedDirector] replaceScene:scene];
    } else {
        [CDAudioManager sharedManager];
        [[CDAudioManager sharedManager] soundEngine];
        if ([[[CDAudioManager sharedManager] soundEngine] asynchLoadProgress] >= 1.0f) {
            _appState = 2;
            [[CDAudioManager sharedManager] setBackgroundMusicCompletionListener:self selector:@selector(backgroundMusicFinished)];
            [CDAudioManager sharedManager];
            [[[CDAudioManager sharedManager] soundEngine] setChannelGroupNonInterruptible:4 isNonInterruptible:YES];
            [[CDAudioManager sharedManager] setResignBehavior:1 autoHandle:YES];
        }
    }
}

// 0001A3F8
- (void)GameSoundInit
{
    am = nil;
    soundEngine = nil;
    [self setUpAudioManager:nil];
    if ([CDAudioManager sharedManagerState] == 2) {
        [self loadSoundBuffers:nil];
        _appState = 1;
    } else {
        NSInvocationOperation *operation = [[[NSInvocationOperation alloc] initWithTarget:self selector:@selector(loadSoundBuffers:) object:nil] autorelease];
        [[[[NSOperationQueue alloc] init] autorelease] addOperation:operation];
        _appState = 0;
    }
}

// 0001A540
- (void)loadSoundBuffers:(id)object
{
    // called on a background thread when the audio manager was not ready yet
    while ([CDAudioManager sharedManagerState] != 2)
        [NSThread sleepForTimeInterval:0.1];
    [CDAudioManager sharedManager];
    CDSoundEngine *engine = [[CDAudioManager sharedManager] soundEngine];
    NSMutableArray *requests = [[[NSMutableArray alloc] init] autorelease];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:0 filePath:@"opening_santa.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:1 filePath:@"opening_satna_clash.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:2 filePath:@"menu_btn.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:3 filePath:@"santa_ready.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:4 filePath:@"launcher_fire.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:5 filePath:@"launcher_run.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:6 filePath:@"santa_coming.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:7 filePath:@"santa_control_do.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:8 filePath:@"roket_1.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:9 filePath:@"roket_2.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:10 filePath:@"roket_3.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:11 filePath:@"santa_dorp_fast.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:12 filePath:@"santa_dorp_slow.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:13 filePath:@"santa_dorp_slide.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:14 filePath:@"results_down.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:15 filePath:@"mission_complete.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:16 filePath:@"mission_up.wav"] autorelease]];
    [requests addObject:[[[CDBufferLoadRequest alloc] init:17 filePath:@"upgrade_run.wav"] autorelease]];
    [engine loadBuffersAsynchronously:requests];
    _appState = 1;
}

// 0001AB30
- (void)backgroundMusicFinished
{
}

// 0001AB34
- (void)setUpAudioManager:(id)object
{
    int channels[5] = { 1, 1, 1, 1, 2 };  // channels per group
    [CDAudioManager initAsynchronously:2 channelGroupDefinitions:channels channelGroupTotal:5];
}

// 0001AB8C
- (void)LoadOptionData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa2_option.sav"] UTF8String]);
    FILE *f = fopen(path, "r");
    if (!f) {
        [self NewOption];
    } else {
        fread(&gOptionSave, 1, sizeof(gOptionSave), f);
        fclose(f);
    }
}

// 0001AC58
- (void)LoadGameData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa2_game.sav"] UTF8String]);
    FILE *f = fopen(path, "r");
    if (!f) {
        [self NewGameData];
    } else {
        fread(&gGameSaveData, 1, sizeof(gGameSaveData), f);
        fclose(f);
    }
}

// 0001AD24
- (void)LoadOpenfeintData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa_openfeint.sav"] UTF8String]);
    FILE *f = fopen(path, "r");
    if (!f) {
        [self NewOpenfeintData];
    } else {
        fread(&gNewGameSaveData, 1, sizeof(gNewGameSaveData), f);
        fclose(f);
    }
}

// 0001ADF0
- (void)NewOption
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa2_option.sav"] UTF8String]);
    gOptionSave.bBGM = 1;
    gOptionSave.bSFX = 1;
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gOptionSave, 1, sizeof(gOptionSave), f);
        fclose(f);
    }
}

// 0001AEB0
- (void)NewGameData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa2_game.sav"] UTF8String]);
    gGameSaveData.nMoney = 0;
    gGameSaveData.bEnding = 0;
    gGameSaveData.nDay = 1;
    for (int i = 0; i < 5; i++)
        gGameSaveData.nMission[i] = 1;
    gGameSaveData.fBestSpeed = 0;
    gGameSaveData.fBestTime = 0;
    gGameSaveData.fBestDistance = 0;
    gGameSaveData.fBestHeight = 0;
    gGameSaveData.fBestSkid = 0;
    gGameSaveData.nUpgrade[0] = 0;
    gGameSaveData.nUpgrade[1] = 0;
    gGameSaveData.nUpgrade[2] = 0;
    gGameSaveData.nUpgrade[3] = 0;
    gGameSaveData.nUpgrade[4] = 0;
    gGameSaveData.nUpgrade[5] = 0;
    gGameSaveData.nUpgrade[6] = 0;
    gGameSaveData.nSentDistance = 0;
    gGameSaveData.nBestDays = 99;
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gGameSaveData, 1, sizeof(gGameSaveData), f);
        fclose(f);
    }
}

// 0001AFD8
- (void)NewOpenfeintData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa_openfeint.sav"] UTF8String]);
    gNewGameSaveData.nDistance = 1;
    gNewGameSaveData.nHeight = 1;
    gNewGameSaveData.nTime = 1;
    gNewGameSaveData.nAchievement = 1;
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gNewGameSaveData, 1, sizeof(gNewGameSaveData), f);
        fclose(f);
    }
}

@end
