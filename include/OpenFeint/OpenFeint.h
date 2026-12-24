// The parts of OpenFeint the game calls. Declarations only (docs/libraries.md).
#pragma once
#include "platform/ios.h"

@interface OpenFeint : NSObject
+ (void)initializeWithProductKey:(NSString *)key andSecret:(NSString *)secret andDisplayName:(NSString *)name
                     andSettings:(NSDictionary *)settings andDelegates:(id)delegates;
+ (void)applicationDidBecomeActive;
+ (void)applicationWillResignActive;
+ (void)launchDashboard;
+ (void)shutdown;
@end
@interface OFAchievementService : NSObject
+ (void)unlockAchievement:(NSString *)achievementId;
@end

#ifdef __cplusplus
class OFDelegate {
public:
    OFDelegate();
    ~OFDelegate();
private:
    void *storage[4];
};
@interface OFHighScoreService : NSObject
+ (void)setHighScore:(long long)score forLeaderboard:(NSString *)leaderboardId
           onSuccess:(const OFDelegate &)onSuccess onFailure:(const OFDelegate &)onFailure;
@end
#endif
