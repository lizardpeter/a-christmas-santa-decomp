// The title screen and its options. Original: Classes/MainmenuScene.mm.
#pragma once
#include "cocos2d/cocos2d.h"

// Variable names, types and order are the original's (Objective-C metadata). Trailing comments: instance offsets.
@interface Mainmenu : Layer
{
    BOOL bPopup;  // +96
    int nPopup;  // +98
    int nFrames;  // +9c
    BOOL bBGM_ON;  // +a0
}
+ (id)scene;
- (void)OptionSave;
- (void)OptionClose:(id)a1;
- (void)OptionSFX:(id)a1;
- (void)OptionBGM:(id)a1;
- (void)NewgameNo:(id)a1;
- (void)NewgameYes:(id)a1;
- (void)OpenfeintBtn:(id)a1;
- (void)OptionBtn:(id)a1;
- (void)ContinueBtn:(id)a1;
- (void)NewGameBtn:(id)a1;
- (void)MainmenuTimer:(float)a1;
@end
