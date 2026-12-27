# Contributing to Aetheris

**English** · [Español](CONTRIBUTING.es.md)

If a window moves when it should stay put, start by telling us which app was in front. The order of events often gives us the best clue.

## Report a problem

Open an issue here for problems you encounter in Aetheris. Include the steps, what you expected and what happened. Share your Git revision and Hyprland and Quickshell versions. For visual issues, include the number of displays, their scale factors and the window mode.

Crop screenshots and review logs before sharing. Leave out passwords, network names, personal paths and other people’s information. If the problem affects locking, describe it without risking access to your computer.

## Propose a change

1. Work on a branch and address one problem at a time.
2. When changing a gesture, check keyboard access too. When moving a setting, try it on your smallest display.
3. Add a [test](tests/README.md) that reproduces the issue. Tell us what you ran and what still needs testing.
4. When adapting code from another project, link the original revision and preserve its notices and licenses.

Use [BASE](BASE) when reviewing changes from Caelestia. Compare each component with its upstream revision before changing the profile or shortcuts.
