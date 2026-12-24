// Small helpers for code the original repeats for every image, row and number of digits. Not in the original as
// functions; the differential tests show that the messages sent are the same.
#pragma once
#include "cocos2d/cocos2d.h"

static inline void AddImage(CocosNode *parent, NSString *file, CGPoint pos, int z)
{
    Sprite *sprite = [Sprite spriteWithFile:file];
    [sprite setPosition:pos];
    [parent addChild:sprite z:z];
}

static inline void AddHiddenImage(CocosNode *parent, NSString *file, CGPoint pos, int z, int tag)
{
    Sprite *sprite = [Sprite spriteWithFile:file];
    [sprite setPosition:pos];
    [sprite setVisible:NO];
    [parent addChild:sprite z:z tag:tag];
}

// An amount of money, at most 999999, centred around x = 442: the sign at `tag`, then one digit per tag
static inline void AddAmount(CocosNode *parent, NSString *sign, NSString *format, int amount, int y, int z, int tag)
{
    if (amount >= 1000000)
        amount = 999999;
    int nDivisor = 1, x = 434;
    for (; amount / nDivisor >= 10; nDivisor *= 10)
        x -= 4;
    Sprite *sprite = [Sprite spriteWithFile:sign];
    [sprite setPosition:CGPointMake(x, y)];
    [parent addChild:sprite z:z tag:tag];
    for (int nLeft = amount; nDivisor; nLeft %= nDivisor, nDivisor /= 10) {
        x += 8;
        sprite = [Sprite spriteWithFile:[NSString stringWithFormat:format, nLeft / nDivisor]];
        [sprite setPosition:CGPointMake(x, y)];
        [parent addChild:sprite z:z tag:++tag];
    }
}

// A number with its last digit at x and `step` between digits, drawn from the left
static inline void AddDigits(CocosNode *parent, NSString *format, int value, int x, int step, int y, int z)
{
    int nDivisor = 1;
    for (; value / nDivisor >= 10; nDivisor *= 10)
        x -= step;
    for (; nDivisor; value %= nDivisor, nDivisor /= 10, x += step)
        AddImage(parent, [NSString stringWithFormat:format, value / nDivisor], CGPointMake(x, y), z);
}
