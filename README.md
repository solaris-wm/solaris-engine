![SolarisEngine](docs/source/_static/logo.png)

> [!NOTE]
> This is **SolarisEngine v2**. It is the code for arXiv v3 of the paper ([arXiv](https://arxiv.org/abs/2602.22208)).
> The code for arXiv v1 and v2 is **SolarisEngine v1**. See the [`v1.0` tag](https://github.com/solaris-wm/solaris-engine/tree/v1.0). Its README has the v1 install steps.
> For v1, read the [v1 documentation](https://solaris-wm.github.io/solaris-engine/v1/).

![SolarisEngine dataset collage](docs/source/_static/dataset-collage.gif)

This repository contains a multiplayer data collection framework for Minecraft. It uses [Mineflayer](https://github.com/PrismarineJS/mineflayer) bots to collect collaborative gameplay. The framework records the official Minecraft graphics annotated with ground truth action for every player.

## What's new in v2

1. **Co-Movement eval episode.** The new `coMovementEval` episode replaces the Memory eval episode (`bothLookAwayEval`). Both bots do the same movement action at the same time.
2. **Movement eval without camera rotation.** v2 removes the camera-rotation eval episodes (`rotationEval`). The Movement eval uses only the `translationEval` episodes.
3. **Three-player proof of concept.** The `--num-players N` flag of `run.sh` collects data with N bots in each Minecraft instance. The bundled skins support up to 3 bots. With more than two bots, the controller runs only the N-player episodes `chaseNp`, `walkLookNp` and `buildTowerNp`.

## Documentation

The framework documentation is available at [solaris-wm.github.io/solaris-engine/](https://solaris-wm.github.io/solaris-engine/index.html).
