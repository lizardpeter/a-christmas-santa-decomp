// Faithful reconstruction of Classes/SantaAppDelegate.mm (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/LoadingScene.h"
#include "Classes/SantaAppDelegate.h"
#include "OpenFeint/OpenFeint.h"
#include "cocos2d/cocos2d.h"

@implementation SantaAppDelegate

// 00030C44
- (void)applicationDidFinishLaunching:(UIApplication *)application
{
    window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    [window setUserInteractionEnabled:YES];
    [window setMultipleTouchEnabled:YES];
    [[UIApplication sharedApplication] setStatusBarHidden:YES animated:NO];
    [[[Director sharedDirector] openGLView] setMultipleTouchEnabled:NO];
    [[Director sharedDirector] setDeviceOrientation:CCDeviceOrientationLandscapeLeft];
    [Texture2D setDefaultAlphaPixelFormat:kTexture2DPixelFormat_RGBA8888];
    [[Director sharedDirector] attachInView:window];
    [window makeKeyAndVisible];

    Scene *scene = [Scene node];
    [scene addChild:[Loading node]];
    [[Director sharedDirector] runWithScene:scene];

    NSNumber *orientation = [NSNumber numberWithInt:UIInterfaceOrientationLandscapeRight];
    NSNumber *push = [NSNumber numberWithBool:YES];
    NSNumber *noContent = [NSNumber numberWithBool:NO];
    NSNumber *approval = [NSNumber numberWithBool:NO];
    NSDictionary *settings = [NSDictionary dictionaryWithObjectsAndKeys:
        orientation, OpenFeintSettingDashboardOrientation,
        @"A Christmas Santa", OpenFeintSettingShortDisplayName,
        push, OpenFeintSettingEnablePushNotifications,
        noContent, OpenFeintSettingDisableUserGeneratedContent,
        approval, OpenFeintSettingAlwaysAskForApprovalInDebug,
        window, OpenFeintSettingPresentationWindow,
        nil];
    ofDelegate = [SantaOFDelegate new];
    OFDelegatesContainer *delegates = [OFDelegatesContainer containerWithOpenFeintDelegate:ofDelegate andChallengeDelegate:nil andNotificationDelegate:nil];
    [OpenFeint initializeWithProductKey:@"oF7Lxcuu1F4sqP2SmL3PDw" andSecret:@"VvSUwJUXZByhPy0bS6wnYHsA0DYgEF6zI1tfsHzA"
                         andDisplayName:@"A Christmas Santa" andSettings:settings andDelegates:delegates];
}

// 00031084
- (void)applicationWillResignActive:(UIApplication *)application
{
    [OpenFeint applicationWillResignActive];
    [[Director sharedDirector] pause];
}

// 000310D8
- (void)applicationDidBecomeActive:(UIApplication *)application
{
    [OpenFeint applicationDidBecomeActive];
    [[Director sharedDirector] resume];
}

// 0003112C
- (void)applicationDidReceiveMemoryWarning:(UIApplication *)application
{
    [[TextureMgr sharedTextureMgr] removeAllTextures];
}

// 00031164
- (void)applicationWillTerminate:(UIApplication *)application
{
    [OpenFeint shutdown];
    [[Director sharedDirector] end];
}

// 000311B8
- (void)applicationSignificantTimeChange:(UIApplication *)application
{
    [[Director sharedDirector] setNextDeltaTimeZero:YES];
}

// 000311F4
- (void)dealloc
{
    [ofDelegate release];
    [[Director sharedDirector] release];
    [window release];
    [super dealloc];
}

// 00031294  -[SantaAppDelegate window]
// 000312A8  -[SantaAppDelegate setWindow:]
@synthesize window;

@end
