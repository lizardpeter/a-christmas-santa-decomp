# Roadmap

1. **Game code.** 143 functions, about 182 KB. Small scenes first (Ready, Opening, Loading, Main menu), then Upgrade,
   Mission and Ending, then the rest of `GameLoopScene.mm`. `GameMainLoop` alone is 29 KB.
2. **cocos2d version.** Identify the release and check it for local changes against `analysis/iOS_1_1_1`.
3. **A build that runs.** The game code on a small replacement for the parts of cocos2d it uses, without OpenFeint. The
   platform and renderer are not decided.
4. **Enhanced build**, from `records/bugs.tsv`: working music setting, safe saving, simulation independent of frame rate.
