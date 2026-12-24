// The opening story, shown before the first flight. Original: Classes/OpeningScene.m.
#pragma once
#include "cocos2d/cocos2d.h"

// Variable names, types and order are the original's (Objective-C metadata). Trailing comments: instance offsets.
@interface Opening : Layer
{
    int nFrames;  // +98
}
+ (id)scene;
- (void)NewOpenfeintData;
- (void)NewGameData;
- (void)ccTouchesEnded:(id)a1 withEvent:(id)a2;
- (void)OpeningTimer:(float)a1;
@end
