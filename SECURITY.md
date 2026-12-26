# Security policy

## Supported versions

Only the [latest release](https://github.com/luizbizzio/miketch/releases/latest) and the simulator at
<https://miketch.luizbizzio.com> get security fixes.

## Reporting a vulnerability

Please do not open a public issue. Use **[Report a vulnerability](https://github.com/luizbizzio/miketch/security/advisories/new)**
on GitHub, or write to contact@luizbizzio.com.

Include what you found, the steps to reproduce it, and the version of Miketch. For the watch face, add your band and the version
of its system; for the simulator, your browser.

**Never send the pairing key (AuthKey) of your band**, not even in private. Hide it in pictures of AstroBox too.

## What is in scope

- The simulator running code it should not, for example from an address or from a file opened in it.
- The simulator sending anything out of the browser. A copy of the game opened in it must never leave the computer.
- The watch face changing or deleting files that are not its own, or keeping the band from starting.
- A file in the releases that does not come from the code of this repository.

Out of scope: AstroBox, Mi Fitness and the system of the band, which are made by others. An app that looks wrong or a face that does
not open is a normal problem: [open an issue](https://github.com/luizbizzio/miketch/issues/new).
