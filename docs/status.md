# Towards the first stable release

**English** · [Español](estado.md)

**1.0.0-rc2 · In development · Estimated progress 80%**

The goal is for someone else to install Aetheris on Arch, use it every day and recover their session if an update goes wrong. Aetheris is already the daily desktop on the development machine. Getting the same experience on another computer is the next challenge.

## How we estimate progress

We allocate 100 points across five areas according to their importance for the first stable release. The scores reflect engineering judgment. Test pass rates are tracked separately.

| Area | Progress | Remaining work |
| --- | ---: | --- |
| Interface, themes and language | 23 / 25 | Check long labels, contrast and animations at more display scales. |
| Windows and displays | 21 / 25 | Exercise mixed scaling, reconnecting monitors and full-screen games. |
| Sessions, updates and recovery | 17 / 20 | Rehearse interrupted updates and recovery on a second installation. |
| Builds, documentation and tests | 13 / 15 | Automate clean builds and publish a compatibility matrix. |
| Installation and distribution | 6 / 15 | Ship a standalone starter profile, test removal and prepare reproducible packages. |
| **Total** | **80 / 100** | **The stable release is still ahead.** |

## Release checklist

- [ ] Install and remove Aetheris on a new account without copying another user’s files.
- [ ] Validate sign-in, locking and recovery in a test environment with a proven fallback.
- [ ] Test an update and restore using sample data, including a missing file.
- [ ] Publish results for single and dual monitors, different scales and multiple GPU and driver combinations.
- [ ] Repeat the build and tests from a clean checkout of the exact release revision.

The remaining points measure scope. The time it takes to finish depends on what these checks uncover.
