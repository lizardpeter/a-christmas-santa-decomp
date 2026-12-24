// Faithful reconstruction of Classes/UpgradeScene.m (iOS 1.1.1). Addresses are iOS_1_1_1.
// Original behaviour only, bugs included: fixes go in enhanced/ (AGENTS.md).
#include "Classes/GameData.h"
#include "Classes/MainmenuScene.h"
#include "Classes/ReadyScene.h"
#include "Classes/UpgradeScene.h"
#include "Drawing.h"

// The seven upgrades in screen order, nSelectType 1 to 7. The launcher and Santa have two rows each.
enum { UPGRADES = 7 };
static const int kLevels[UPGRADES] = { 10, 10, 10, 10, 5, 5, 10 };
static const int kRowY[UPGRADES] = { 249, 229, 202, 182, 137, 78, 46 };
// price of the next level, by levels already bought
static const int kCost[UPGRADES][10] = {
    { 20, 29, 64, 95, 316, 473, 1166, 1748, 6503, 9755 },
    { 20, 29, 64, 95, 316, 473, 1166, 1748, 6503, 9755 },
    { 10, 15, 32, 48, 158, 237, 583, 874, 77777, 99999 },
    { 10, 15, 32, 48, 158, 237, 583, 874, 77777, 99999 },
    { 172, 557, 2762, 10199, 56905 },
    { 147, 477, 2367, 8742, 48776 },
    { 39, 59, 127, 191, 631, 947, 2331, 3497, 13007, 19510 },
};
// tags: selection frame 1001.., "complete" text 1101.., level marks 2000, 2200, ... (next) and 100 higher (bought)
#define NEXT_TAG(i) (2000 + 200 * (i))
#define BOUGHT_TAG(i) (2100 + 200 * (i))

@implementation Upgrade

// 00025618
+ (id)scene
{
    Scene *scene = [Scene node];
    [scene addChild:[Upgrade node]];
    return scene;
}

// 00025674
- (void)dealloc
{
    [super dealloc];
}

// 000256B0
- (void)UpgradeCompleteChek
{
    for (int i = 0; i < UPGRADES; i++) {
        if (gGameSaveData.nUpgrade[i] >= kLevels[i])
            [[self getChildByTag:1101 + i] setVisible:YES];
    }
}

// 0002585C
- (void)UpgradeCostUpdate
{
    if (nSelectType >= 1 && nSelectType <= UPGRADES) {
        int nLevel = gGameSaveData.nUpgrade[nSelectType - 1];
        nCost = nLevel < kLevels[nSelectType - 1] ? kCost[nSelectType - 1][nLevel] : 0;
    }
    [self NowMoney];
    [self NowCost];
}

// 00025DFC
- (void)UpgradeLevUpdate
{
    if (nSelectType < 1 || nSelectType > UPGRADES)
        return;
    int n = nSelectType - 1;
    for (int i = 0; i < kLevels[n]; i++) {
        [[self getChildByTag:NEXT_TAG(n) + i] setVisible:NO];
        [[self getChildByTag:BOUGHT_TAG(n) + i] setVisible:NO];
        if (i < gGameSaveData.nUpgrade[n])
            [[self getChildByTag:BOUGHT_TAG(n) + i] setVisible:YES];
        else if (i == gGameSaveData.nUpgrade[n])
            [[self getChildByTag:NEXT_TAG(n) + i] setVisible:YES];
    }
}

// 00026400
- (void)UpgradeBtnDel
{
    if (bUpgradeBtn)
        [self removeChild:[self getChildByTag:9000] cleanup:YES];
}

// 0002645C
- (void)UpgradeBtn:(id)sender
{
    if (gGameSaveData.nMoney < nCost)
        return;
    if (gOptionSave.bSFX)
        [soundEngine playSound:17 channelGroupId:0 pitch:1.0f pan:0.0f gain:1.0f loop:NO];

    int n = nSelectType - 1;
    BOOL bSelected = nSelectType >= 1 && nSelectType <= UPGRADES;
    if (bSelected && gGameSaveData.nUpgrade[n] < kLevels[n]) {
        gGameSaveData.nUpgrade[n]++;
        gGameSaveData.nMoney -= nCost;
        [self UpgradeLevUpdate];
    }
    [self UpgradeCompleteChek];
    [self UpgradeCostUpdate];
    if (gGameSaveData.nMoney < nCost)
        [self UpgradeBtnDel];
    if (bSelected && gGameSaveData.nUpgrade[n] >= kLevels[n]) {
        [[self getChildByTag:nSelectType + 1000] setVisible:NO];
        nSelectType = 0;
        [self UpgradeBtnDel];
    }
}

// Shared by the seven selection buttons
static void Select(Upgrade *self, int *nSelectType, int *nCost, int nType)
{
    if (*nSelectType > 0)
        [[self getChildByTag:*nSelectType + 1000] setVisible:NO];
    *nSelectType = nType;
    [[self getChildByTag:*nSelectType + 1000] setVisible:YES];
    [self UpgradeCostUpdate];
    [self UpgradeBtnDel];
    if (gGameSaveData.nMoney >= *nCost)
        [self UpgradeBtnAdd];
}

// 000267B4
- (void)UpgradeInput1Btn:(id)sender
{
    if (gGameSaveData.nUpgrade[0] < kLevels[0])
        Select(self, &nSelectType, &nCost, 1);
}

// 000268D0
- (void)UpgradeInput2Btn:(id)sender
{
    if (gGameSaveData.nUpgrade[1] < kLevels[1])
        Select(self, &nSelectType, &nCost, 2);
}

// 000269EC
- (void)UpgradeInput3Btn:(id)sender
{
    if (gGameSaveData.nUpgrade[2] < kLevels[2])
        Select(self, &nSelectType, &nCost, 3);
}

// 00026B08
- (void)UpgradeInput4Btn:(id)sender
{
    if (gGameSaveData.nUpgrade[3] < kLevels[3])
        Select(self, &nSelectType, &nCost, 4);
}

// 00026C24
- (void)UpgradeInput5Btn:(id)sender
{
    if (gGameSaveData.nUpgrade[4] < kLevels[4])
        Select(self, &nSelectType, &nCost, 5);
}

// 00026D40
- (void)UpgradeInput6Btn:(id)sender
{
    if (gGameSaveData.nUpgrade[5] < kLevels[5])
        Select(self, &nSelectType, &nCost, 6);
}

// 00026E5C
- (void)UpgradeInput7Btn:(id)sender
{
    // fuel is for sale only once there is a rocket
    if (gGameSaveData.nUpgrade[6] < kLevels[6] && gGameSaveData.nUpgrade[5] > 0)
        Select(self, &nSelectType, &nCost, 7);
}

// 00026F84
- (void)UpgradeNextBtn:(id)sender
{
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    [self SaveGameData];
    Scene *scene = [Scene node];
    [scene addChild:[Ready node]];
    [[Director sharedDirector] replaceScene:scene];
}

// 0002708C
- (void)UpgradeMainBtn:(id)sender
{
    if (gOptionSave.bSFX)
        [soundEngine playSound:2 channelGroupId:2 pitch:1.0f pan:0.0f gain:1.0f loop:NO];
    [self SaveGameData];
    Scene *scene = [Scene node];
    [scene addChild:[Mainmenu node]];
    [[Director sharedDirector] replaceScene:scene];
}

// 00027194
- (void)SaveGameData
{
    char path[512];
    sprintf(path, "%s", [[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0] stringByAppendingPathComponent:@"/bluewind_santa2_game.sav"] UTF8String]);
    FILE *f = fopen(path, "w");
    if (f) {
        fwrite(&gGameSaveData, 1, sizeof(gGameSaveData), f);
        fclose(f);
    }
}

// 00027244
- (void)NowCost
{
    if (bFirstMoney) {
        for (int i = 0; i < 10; i++)
            [self removeChild:[self getChildByTag:13000 + i] cleanup:YES];
    }
    AddAmount(self, @"upgrade_cost_d.png", @"upgrade_cost_%d.png", nCost, 287, 8, 13000);
    bFirstMoney = YES;
}

// 000281DC
- (void)NowMoney
{
    if (bFirstMoney) {
        for (int i = 0; i < 10; i++)
            [self removeChild:[self getChildByTag:12000 + i] cleanup:YES];
    }
    AddAmount(self, @"upgrade_money_d.png", @"upgrade_money_%d.png", gGameSaveData.nMoney, 304, 8, 12000);
    bFirstMoney = YES;
}

// 00029090
- (void)UpgradeBtnAdd
{
    MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"upgrade_upgrade_btn_n.png" selectedImage:@"upgrade_upgrade_btn_o.png" target:self selector:@selector(UpgradeBtn:)];
    Menu *menu = [Menu menuWithItems:item, nil];
    [menu setPosition:CGPointMake(0, 0)];
    if (nSelectType >= 1 && nSelectType <= UPGRADES)
        [item setPosition:CGPointMake(404, kRowY[nSelectType - 1])];
    [self addChild:menu z:10 tag:9000];
    bUpgradeBtn = YES;
}

static void ShowLevels(Upgrade *self, int n)
{
    for (int i = 0; i < kLevels[n]; i++) {
        if (i < gGameSaveData.nUpgrade[n])
            [[self getChildByTag:BOUGHT_TAG(n) + i] setVisible:YES];
        else if (i == gGameSaveData.nUpgrade[n])
            [[self getChildByTag:NEXT_TAG(n) + i] setVisible:YES];
    }
}

// Ten check marks per row, for `rows` rows starting with upgrade n
static void AddCheckRows(Upgrade *self, int n, int rows, NSString *complete, NSString *bought)
{
    for (int i = n; i < n + rows; i++)
        AddHiddenImage(self, @"upgrade_select_chekbox.png", CGPointMake(240, kRowY[i]), 2, 1001 + i);
    for (int i = n; i < n + rows; i++)
        AddHiddenImage(self, complete, CGPointMake(408, kRowY[i] + 1), 2, 1101 + i);
    for (int k = 0; k < 10; k++) {
        for (int i = n; i < n + rows; i++) {
            CGPoint pos = CGPointMake(219 + 16 * k, kRowY[i]);
            AddImage(self, @"upgrade_check_none.png", pos, 5);
            AddHiddenImage(self, @"upgrade_check_now.png", pos, 6, NEXT_TAG(i) + k);
            AddHiddenImage(self, bought, pos, 6, BOUGHT_TAG(i) + k);
        }
    }
    for (int i = n; i < n + rows; i++)
        ShowLevels(self, i);
}

// 00029220
- (id)init
{
    self = [super init];
    if (self) {
        isTouchEnabled = YES;
        AddImage(self, @"ready_house.png", CGPointMake(240, 160), 0);
        AddImage(self, @"upgrade_main2.png", CGPointMake(240, 168), 1);
        AddImage(self, @"upgrade_text_name.png", CGPointMake(126, 149), 5);
        AddImage(self, @"upgrade_money_cost_box.png", CGPointMake(409, 295), 5);
        AddImage(self, @"upgrade_money.png", CGPointMake(375, 304), 5);
        AddImage(self, @"upgrade_cost.png", CGPointMake(370, 287), 5);

        AddCheckRows(self, 0, 2, @"upgrade_text_complete_launcher.png", @"upgrade_check_complete_g.png");
        AddCheckRows(self, 2, 2, @"upgrade_text_complete_santa.png", @"upgrade_check_complete_r.png");

        AddHiddenImage(self, @"upgrade_select_glider.png", CGPointMake(240, kRowY[4]), 2, 1005);
        AddHiddenImage(self, @"upgrade_text_complete_glider_rocket.png", CGPointMake(408, kRowY[4] + 1), 2, 1105);
        for (int i = 0; i < 5; i++) {
            CGPoint pos = CGPointMake(141 + 51 * i, kRowY[4]);
            AddImage(self, [NSString stringWithFormat:@"upgrade_glider_none_%d.png", i + 1], pos, 5);
            AddHiddenImage(self, [NSString stringWithFormat:@"upgrade_glider_close_%d.png", i + 1], pos, 6, NEXT_TAG(4) + i);
            AddHiddenImage(self, [NSString stringWithFormat:@"upgrade_glider_open_%d.png", i + 1], pos, 6, BOUGHT_TAG(4) + i);
        }
        ShowLevels(self, 4);

        AddHiddenImage(self, @"upgrade_select_rocket.png", CGPointMake(240, kRowY[5]), 2, 1006);
        AddHiddenImage(self, @"upgrade_text_complete_glider_rocket.png", CGPointMake(408, kRowY[5] + 1), 2, 1106);
        for (int i = 0; i < 5; i++) {
            CGPoint pos = CGPointMake(168 + 46 * i, kRowY[5]);
            AddImage(self, [NSString stringWithFormat:@"upgrade_rocket_none_%d.png", i + 1], pos, 5);
            AddHiddenImage(self, [NSString stringWithFormat:@"upgrade_rocket_close_%d.png", i + 1], pos, 6, NEXT_TAG(5) + i);
            AddHiddenImage(self, [NSString stringWithFormat:@"upgrade_rocket_open_%d.png", i + 1], pos, 6, BOUGHT_TAG(5) + i);
        }
        ShowLevels(self, 5);

        AddCheckRows(self, 6, 1, @"upgrade_text_complete_energy.png", @"upgrade_check_complete_y.png");
        [self UpgradeCompleteChek];
        nSelectType = 0;
        bUpgradeBtn = NO;

        MenuItemImage *item = [MenuItemImage itemFromNormalImage:@"upgrade_select_chekbox_input.png" selectedImage:@"upgrade_select_chekbox_input.png" target:self selector:@selector(UpgradeInput1Btn:)];
        MenuItemImage *item2 = [MenuItemImage itemFromNormalImage:@"upgrade_select_chekbox_input.png" selectedImage:@"upgrade_select_chekbox_input.png" target:self selector:@selector(UpgradeInput2Btn:)];
        MenuItemImage *item3 = [MenuItemImage itemFromNormalImage:@"upgrade_select_chekbox_input.png" selectedImage:@"upgrade_select_chekbox_input.png" target:self selector:@selector(UpgradeInput3Btn:)];
        MenuItemImage *item4 = [MenuItemImage itemFromNormalImage:@"upgrade_select_chekbox_input.png" selectedImage:@"upgrade_select_chekbox_input.png" target:self selector:@selector(UpgradeInput4Btn:)];
        MenuItemImage *item5 = [MenuItemImage itemFromNormalImage:@"upgrade_select_glider_input.png" selectedImage:@"upgrade_select_glider_input.png" target:self selector:@selector(UpgradeInput5Btn:)];
        MenuItemImage *item6 = [MenuItemImage itemFromNormalImage:@"upgrade_select_rocket_input.png" selectedImage:@"upgrade_select_rocket_input.png" target:self selector:@selector(UpgradeInput6Btn:)];
        MenuItemImage *item7 = [MenuItemImage itemFromNormalImage:@"upgrade_select_chekbox_input.png" selectedImage:@"upgrade_select_chekbox_input.png" target:self selector:@selector(UpgradeInput7Btn:)];
        Menu *menu = [Menu menuWithItems:item, item2, item3, item4, item5, item6, item7, nil];
        [menu setPosition:CGPointMake(0, 0)];
        [item setPosition:CGPointMake(240, 249)];
        [item2 setPosition:CGPointMake(240, 229)];
        [item3 setPosition:CGPointMake(240, 202)];
        [item4 setPosition:CGPointMake(240, 182)];
        [item5 setPosition:CGPointMake(240, 137)];
        [item6 setPosition:CGPointMake(240, 78)];
        [item7 setPosition:CGPointMake(240, 46)];
        [self addChild:menu z:5];
        item = [MenuItemImage itemFromNormalImage:@"upgrade_next_n.png" selectedImage:@"upgrade_next_o.png" target:self selector:@selector(UpgradeNextBtn:)];
        item2 = [MenuItemImage itemFromNormalImage:@"upgrade_mainmenu_n2.png" selectedImage:@"upgrade_mainmenu_o2.png" target:self selector:@selector(UpgradeMainBtn:)];
        menu = [Menu menuWithItems:item, item2, nil];
        [menu setPosition:CGPointMake(0, 0)];
        [item setPosition:CGPointMake(240, 18)];
        [item2 setPosition:CGPointMake(36, 27)];
        [self addChild:menu z:10];
        nCost = 0;
        bFirstMoney = NO;
        bFirstCost = NO;
        [self NowMoney];
        [self NowCost];
    }
    return self;
}

@end
