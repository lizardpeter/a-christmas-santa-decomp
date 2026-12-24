// The parts of cocos2d for iPhone and CocosDenshion the game calls, with the original's types (method records in
// analysis/iOS_1_1_1/macho/classes.h). Declarations only: the libraries are not reconstructed here (docs/libraries.md).
#pragma once
#include "platform/ios.h"

@interface Camera : NSObject
- (void)restore;
- (void)setEyeX:(float)x eyeY:(float)y eyeZ:(float)z;
- (void)setCenterX:(float)x centerY:(float)y centerZ:(float)z;
- (void)setUpX:(float)x upY:(float)y upZ:(float)z;
@end

@interface CocosNode : NSObject {
    unsigned char cocosNodeStorage[0x90];  // its own variables; instance size 0x94
}
+ (id)node;
- (id)addChild:(CocosNode *)child;
- (id)addChild:(CocosNode *)child z:(int)z;
- (id)addChild:(CocosNode *)child z:(int)z tag:(int)tag;
- (void)removeChild:(CocosNode *)child cleanup:(BOOL)cleanup;
- (id)getChildByTag:(int)tag;
- (id)runAction:(id)action;
- (void)schedule:(SEL)selector interval:(float)seconds;
- (Camera *)camera;
- (CGPoint)position;
- (CGSize)contentSize;
- (void)setPosition:(CGPoint)position;
- (void)setRotation:(float)degrees;
- (void)setScale:(float)scale;
- (void)setVisible:(BOOL)visible;
@end

@interface Layer : CocosNode {
    BOOL isTouchEnabled;
    BOOL isAccelerometerEnabled;
}
@end
@interface Scene : CocosNode
@end
@interface TextureNode : CocosNode
- (void)setOpacity:(unsigned char)opacity;
- (id)texture;
@end
@interface Sprite : TextureNode
+ (id)spriteWithFile:(NSString *)file;
@end
typedef struct ccColor3B { unsigned char r, g, b; } ccColor3B;
@interface Label : TextureNode
+ (id)labelWithString:(NSString *)string fontName:(NSString *)font fontSize:(float)size;
- (void)setString:(NSString *)string;
- (void)setColor:(ccColor3B)color;
@end
@interface AtlasSpriteManager : CocosNode
+ (id)spriteManagerWithFile:(NSString *)file capacity:(unsigned int)capacity;
@end
@interface AtlasSprite : CocosNode
+ (id)spriteWithRect:(CGRect)rect spriteManager:(AtlasSpriteManager *)manager;
@end
@interface Menu : Layer
+ (id)menuWithItems:(id)first, ...;
@end
@interface MenuItemImage : CocosNode
+ (id)itemFromNormalImage:(NSString *)normal selectedImage:(NSString *)selected target:(id)target selector:(SEL)selector;
@end

@interface Animation : NSObject
+ (id)animationWithName:(NSString *)name delay:(float)delay images:(NSString *)first, ...;
@end
@interface Animate : NSObject
+ (id)actionWithAnimation:(Animation *)animation;
@end
@interface RepeatForever : NSObject
+ (id)actionWithAction:(id)action;
@end
@interface Repeat : NSObject
+ (id)actionWithAction:(id)action times:(unsigned int)times;
@end
@interface MoveTo : NSObject
+ (id)actionWithDuration:(float)duration position:(CGPoint)position;
@end
@interface JumpTo : NSObject
+ (id)actionWithDuration:(float)duration position:(CGPoint)position height:(float)height jumps:(int)jumps;
@end

@interface TransitionScene : Scene
+ (id)transitionWithDuration:(float)duration scene:(Scene *)scene;
@end
@interface PageTurnTransition : TransitionScene
+ (id)transitionWithDuration:(float)duration scene:(Scene *)scene backwards:(BOOL)backwards;
@end

enum { kTexture2DPixelFormat_RGBA8888 = 1 };
@interface Texture2D : NSObject
+ (void)setDefaultAlphaPixelFormat:(int)format;
- (CGSize)contentSize;
@end
@interface TextureMgr : NSObject
+ (TextureMgr *)sharedTextureMgr;
- (void)removeAllTextures;
@end
enum { CCDeviceOrientationLandscapeLeft = 3 };
@interface Director : NSObject
+ (Director *)sharedDirector;
- (BOOL)attachInView:(UIView *)view;
- (CGPoint)convertCoordinate:(CGPoint)point;
- (CGSize)displaySize;
- (void)end;
- (id)openGLView;
- (void)pause;
- (void)replaceScene:(Scene *)scene;
- (void)resume;
- (void)runWithScene:(Scene *)scene;
- (void)setDeviceOrientation:(int)orientation;
- (void)setNextDeltaTimeZero:(BOOL)zero;
@end

// CocosDenshion
@class AVAudioPlayer;
@interface CDBufferLoadRequest : NSObject
- (id)init:(int)soundId filePath:(NSString *)file;
@end
@interface CDSoundEngine : NSObject
- (float)asynchLoadProgress;
- (void)loadBuffersAsynchronously:(NSArray *)requests;
- (unsigned int)playSound:(int)soundId channelGroupId:(int)group pitch:(float)pitch pan:(float)pan gain:(float)gain loop:(BOOL)loop;
- (void)setChannelGroupNonInterruptible:(int)group isNonInterruptible:(BOOL)nonInterruptible;
@end
@interface CDAudioManager : NSObject
+ (void)initAsynchronously:(int)mode channelGroupDefinitions:(int *)definitions channelGroupTotal:(int)total;
+ (CDAudioManager *)sharedManager;
+ (int)sharedManagerState;
- (AVAudioPlayer *)backgroundMusic;
- (BOOL)isBackgroundMusicPlaying;
- (void)pauseBackgroundMusic;
- (void)playBackgroundMusic:(NSString *)file loop:(BOOL)loop;
- (void)setBackgroundMusicCompletionListener:(id)listener selector:(SEL)selector;
- (void)setResignBehavior:(int)behavior autoHandle:(BOOL)handle;
- (CDSoundEngine *)soundEngine;
@end
@interface AVAudioPlayer : NSObject
- (void)setVolume:(float)volume;
@end
