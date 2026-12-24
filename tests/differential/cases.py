"""Input ranges that steer branches random values rarely reach. Everything else is generated from the original's types."""


def near(*values, spread=3.0):
    """Mostly values around the thresholds the code compares with, exact hits included."""
    def pick(rng):
        v = float(rng.choice(values))
        return rng.choice((v, v + rng.uniform(-spread, spread), v + rng.uniform(-20, 20)))
    return pick


# saved data shared by all scenes: symbol -> number of 32-bit words, filled from SAVED_VALUES
SAVED = {"_gGameSaveData": 22, "_gNewGameSaveData": 4}
SAVED_VALUES = (0, 0, 1, 1, 2, 3, 4, 5, 6)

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
    "ControlAcceleration": {"fControlPower": near(0, 2, 10)},
}
