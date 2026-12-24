// The parts of OpenFeint the game calls. Declarations only (docs/libraries.md).
#pragma once
#include "platform/ios.h"

#ifdef __cplusplus
extern "C" {
#endif
extern NSString *const OpenFeintSettingDashboardOrientation, *const OpenFeintSettingShortDisplayName,
    *const OpenFeintSettingEnablePushNotifications, *const OpenFeintSettingDisableUserGeneratedContent,
    *const OpenFeintSettingAlwaysAskForApprovalInDebug, *const OpenFeintSettingPresentationWindow;
#ifdef __cplusplus
}
#endif

@interface OFDelegatesContainer : NSObject
+ (id)containerWithOpenFeintDelegate:(id)openFeint andChallengeDelegate:(id)challenge andNotificationDelegate:(id)notification;
@end
@interface SantaOFDelegate : NSObject
@end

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
