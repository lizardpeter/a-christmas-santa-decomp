// The upgrade shop. Original: Classes/UpgradeScene.m.
#pragma once
#include "cocos2d/cocos2d.h"

// Variable names, types and order are the original's (Objective-C metadata). Trailing comments: instance offsets.
@interface Upgrade : Layer
{
    BOOL bUpgradeBtn;  // +96
    int nSelectType;  // +98
    int nCost;  // +9c
    BOOL bFirstMoney;  // +a0
    BOOL bFirstCost;  // +a1
}
+ (id)scene;
- (void)SaveGameData;
- (void)NowCost;
- (void)NowMoney;
- (void)UpgradeMainBtn:(id)a1;
- (void)UpgradeNextBtn:(id)a1;
- (void)UpgradeInput7Btn:(id)a1;
- (void)UpgradeInput6Btn:(id)a1;
- (void)UpgradeInput5Btn:(id)a1;
- (void)UpgradeInput4Btn:(id)a1;
- (void)UpgradeInput3Btn:(id)a1;
- (void)UpgradeInput2Btn:(id)a1;
- (void)UpgradeInput1Btn:(id)a1;
- (void)UpgradeBtn:(id)a1;
- (void)UpgradeBtnAdd;
- (void)UpgradeBtnDel;
- (void)UpgradeLevUpdate;
- (void)UpgradeCostUpdate;
- (void)UpgradeCompleteChek;
@end
