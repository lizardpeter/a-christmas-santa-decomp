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
}
# answers to messages whose reply steers a branch; otherwise a value of the declared type
REPLIES = {"sharedManagerState": (0, 1, 2), "asynchLoadProgress": tuple(f32(x) for x in (0.0, 0.5, 1.0, 1.5))}

# instance variables that steer branches in more than one method
COMMON = {"nFrames": lambda rng: rng.choice((rng.randint(0, 110), rng.randint(0, 60), 20, 21, 22, 100)),
          "nAddMoney": lambda rng: rng.choice((0, digits(rng))), "nSelectType": tuple(range(9))}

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
    "ControlAcceleration": {"fControlPower": near(0, 2, 10)},
}

GOALS = 239  # of 1895 instructions
# original instructions no input can reach, per method: how many, and why. Counted as covered.
UNREACHABLE = {
    "MissionSetup": (GOALS, "goals come from the method's own table, so most numbers of digits never occur"),
    "MissionSetup2": (GOALS, "as MissionSetup"),
    "OptionSFX:": (1, "the option is read again right after playSound:, which never changes it"),
}
