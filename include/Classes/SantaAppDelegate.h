#pragma once
#include "platform/ios.h"

@class SantaOFDelegate;

@interface SantaAppDelegate : NSObject
{
    UIWindow *window;
    SantaOFDelegate *ofDelegate;
}
@property (nonatomic, retain) UIWindow *window;
@end
