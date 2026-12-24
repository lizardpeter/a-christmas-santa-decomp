# Libraries in the executable

Only `Classes/` and `main.m` are the game's own code.

| Part | What it is | Plan |
|---|---|---|
| `cocos2d/` | cocos2d for iPhone, before the `CC` class prefix (0.8 era) | use the published source; find the exact version and any local changes first |
| `CocosDenshion/` | cocos2d's sound engine | same |
| `Chipmunk/` | physics library; only `cpvlengthsq` is present, used for circle collisions | one line |
| `OpenFeint/` | online leaderboards, achievements, chat; the service no longer exists | not reconstructed; the game's calls to it become local or nothing |

The version of cocos2d is an estimate from its class names and has not been confirmed against a release.
