// The short "day N" scene before each flight. Original: Classes/ReadyScene.m.
#pragma once
#include "cocos2d/cocos2d.h"

// Variable names, types and order are the original's (Objective-C metadata). Trailing comments: instance offsets.
@interface Ready : Layer
{
    int nFrames;  // +98
}
+ (id)scene;
- (void)ReadyTimer:(float)a1;
@end

@interface PageTransitionForward : PageTurnTransition
@end
@interface PageTransitionBackward : PageTurnTransition
@end
