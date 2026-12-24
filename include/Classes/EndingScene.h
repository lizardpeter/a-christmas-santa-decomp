// The good and the bad ending. Original: Classes/EndingScene.mm.
#pragma once
#include "cocos2d/cocos2d.h"

// Variable names, types and order are the original's (Objective-C metadata). Trailing comments: instance offsets.
@interface Ending : Layer
{
    int nFrames;  // +98
    int nTextDelay;  // +9c
    CGPoint pSantaView;  // +a0
}
+ (id)scene;
- (void)SaveGameData;
- (void)ccTouchesEnded:(id)a1 withEvent:(id)a2;
- (void)EndingTimer:(float)a1;
@end
