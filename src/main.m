// Faithful reconstruction of main.m (iOS 1.1.1). Addresses are iOS_1_1_1.
#include "platform/ios.h"

// 0000440C
int main(int argc, char *argv[])
{
    NSAutoreleasePool *pool = [NSAutoreleasePool new];
    int result = UIApplicationMain(argc, argv, nil, @"SantaAppDelegate");
    [pool release];
    return result;
}
