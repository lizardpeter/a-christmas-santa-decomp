// The parts of cocos2d for iPhone the game calls (method types from analysis/iOS_1_1_1/macho/classes.h). Only declarations: the
// library itself is not reconstructed here (docs/libraries.md).
#pragma once
#include "platform/ios.h"

@interface CocosNode : NSObject {
    // CocosNode's own variables, instance size 0x94
    unsigned char cocosNodeStorage[0x90];
}
+ (id)node;
- (id)addChild:(CocosNode *)child;
- (CocosNode *)getChildByTag:(int)tag;
- (void)setVisible:(BOOL)visible;
@end

@interface Layer : CocosNode {
    unsigned char layerStorage[2];
}
@end

@interface Scene : CocosNode
@end

@interface Label : CocosNode
@end

@interface Director : NSObject
+ (Director *)sharedDirector;
- (void)replaceScene:(Scene *)scene;
@end
