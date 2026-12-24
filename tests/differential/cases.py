"""Input ranges that steer branches random values rarely reach. Everything else is generated from the original's types."""
from harness import f32


def near(*values, spread=3.0):
    """Mostly values around the thresholds the code compares with, exact hits included."""
    def pick(rng):
        v = float(rng.choice(values))
        return rng.choice((v, v + rng.uniform(-spread, spread), v + rng.uniform(-20, 20)))
    return pick


def digits(rng):
    """A whole number of up to seven digits, each length equally likely."""
    return rng.randint(0, 10 ** rng.randint(1, 7))


FLAG, STAGE, LEVEL = (0, 1), (0, 1, 2, 3, 4, 5, 6), tuple(range(12))
ANGLE = near(-90, 0, 90)
PLACE = near(-160, -130, -50, 0, 100, 600)
BEST = near(0, 7, 15, 55, 100, 150, 200, 300, 1000, 1500, 2000)
# globals every method may read, one entry per 32-bit word
SAVED = {
    "_gGameSaveData": [digits, (0, 1, 1, 2, 9, 10, 45, 46, 98, 99, 100, 150), FLAG, *[STAGE] * 5, *[LEVEL] * 7,
                       *[BEST] * 5, digits, (0, 99)],
    "_gNewGameSaveData": [STAGE] * 4,
    "_gOptionSave": [FLAG, FLAG],
    "__appState": [(0, 1, 2)],
    "_gbBestScore": [FLAG],
    "_am": [(0x30000710,)],
    "_soundEngine": [(0x30000810,)],
    # moving things on the map; the first word is the cloud's speed, unused for the others
    "_gMapSonicboom": [FLAG, ANGLE, (1, 2, 3, 4, 5, 6), PLACE, PLACE] * 10,
    "_gMapDropsnow": [(4000, 4001, 4002), PLACE, PLACE] * 12,
    "_gMapTree": [ANGLE, PLACE, PLACE] * 14,
    "_gMapMountain": [ANGLE, PLACE, PLACE] * 3,
    "_gMapGround": [ANGLE, PLACE, PLACE] * 8,
    "_gMapCloud": [near(0, 1, spread=1.0), PLACE, PLACE] * 70,
}
# answers to messages whose reply steers a branch; otherwise a value of the declared type
REPLIES = {"count": (0, 1, 2, 3), "sharedManagerState": (0, 1, 2), "asynchLoadProgress": tuple(f32(x) for x in (0.0, 0.5, 1.0, 1.5))}

# instance variables that steer branches in more than one method; an array takes a value per element
COMMON = {"nFrames": lambda rng: rng.choice((rng.randint(0, 110), rng.randint(0, 60), 20, 21, 22, 100)),
          "nAddMoney": lambda rng: rng.choice((0, digits(rng))), "nSelectType": tuple(range(9)),
          "nRoketLev": tuple(range(7)), "nWingLev": tuple(range(7)), "nGameDropType": (0, 1, 2, 3),
          "nGameControlCommand": (0, 1, 2, 3), "pGameControlPoint": near(-500, 0, 100, 300)}

# selector -> {instance variable: list of values, or a function of the random generator}
VARIABLES = {
    "SantaFlyLoop": {
        "fGameAngle": near(-90, -80, -60, -15, 0, 34, 35, 36, 60),
        "fGameSpeed": near(0, 10, 30, 50, 100, 200, 225, 300),
        "fGameSpeedLimit": near(10, 200, 225, 300),
        "fGameAir": (0.0, 0.1, 0.5),
        "fGameAcceleratedBasis": (0.0, 0.05, 0.2),
        "fGameAcceleration": (0.0, 0.5, 2.0),
        "fGameGravity": near(0, 1, 5, spread=1.0),
        "fGameHeight": near(0, 0, 0, 1, 100, spread=0.5),
        "fGameDistance": near(0, 2, 777, spread=1.0),
        "fCrashAcceleration": near(0, 1, spread=1.0),
        "fRoketRemainingOil": (0.0, 5.0, -1.0),
    },
    "EndingTimer:": {"nFrames": (*range(29), *range(100, 121), *range(200, 222), 1000), "nTextDelay": (0, 5, 9, 10, 15, 16, 19, 20)},
    "ccTouchesEnded:withEvent:": {"nFrames": (0, 5, 28, 41, 54, 1000)},
    "GameResultsLoop": {
        "nGameResultsFrames": (0, 18, *range(19, 49)), "fGameDistance": near(0, 0, 0, 0, 9, 100, 1000, 1500, 2000, 26000, 100000),
        "fGameBestHeight": near(0, 0, 0, 9, 100, 150, 200, 1001), "fGameFlyTime": near(0, 0, 0, 9, 100, 150, 200, 1000, 10000, 100001),
    },
    "GameMainLoop": {
        "nGameMode": (1, 1, 2, 3, 3, 4, 4, 4, 5), "nLauncherFrames": (0, 29, 30, *range(31, 45)), "nStartingFrames": (0, 1, 39, 40),
        "nGameAniFrames": (0, 1, 2, 3, 4, 5, 6, 7, 8), "nRoketFrames": (0, 1, 2, 3, 4, 5, 100), "nRoketSound": (0, 1, 7),
        "nGameDropSlideNow": (0, 1, 2, 5, 9), "nGameDropSlideCnt": (0, 1, 2, 6, 10), "nDecelerateSpeed": (0, 5, 30),
        "fGameHeight": near(-1, 0, 1, 2, 50, 100, 130, spread=1.0), "fGameSpeed": near(0, 80, 100, 300, 400),
        "fGameAngle": near(-90, 0, 25, 35, 45), "fGameWaitTime": near(0, 15, spread=0.1), "fStartHeight": (0.0, 1.0, 2.0, 2.5, 5.0),
        "pSantaView": near(0, 100, 150, 200, 350), "pSantaWorld": near(100, 200, 5000), "pWorldXY": near(0, 0, 100),
        "GameBgmap": near(-400, 240, 800), "fRoketRemainingOil": near(0, 50, 100), "fRoketOilLimit": (5.0, 50.0, 100.0),
    },
    # a sonic boom needs a burning rocket (B0006 is what the original does without one)
    "MapObjectLoop": {"nRoketLev": (1, 2, 3, 4, 5)},
    "GameUILoop": {"fGameDistance": near(0, 10, 100, 1000, 10000), "fGameFlyTime": near(0, 10, 100, 1000),
                   "nGameInfotextCnt": (-1, 0, 2), "fGameHeight": near(0, 50, 100)},
    "alertView:clickedButtonAtIndex:": {"nInputType": tuple(range(9))},
    "ControlAcceleration": {"fControlPower": near(0, 2, 10)},
}

# plain C functions, typed like methods: the harness passes its own values for the first two arguments
FUNCTIONS = {"_main": {"class": None, "selector": "main", "encoding": "i16@0:4"}}
