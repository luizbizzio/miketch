# Contributing

Thanks for helping. Reports, fixes and tests on other bands are all welcome.

## Reporting a problem

[Open an issue](https://github.com/luizbizzio/miketch/issues/new) with:

- your band and the version of its system, or your browser if it is in the simulator;
- the app, the screen (Vertical, Horizontal or Full) and what you did;
- a picture, if you can. Never show the pairing key (AuthKey) of your band.

For a security problem, follow the [security policy](SECURITY.md) instead.

## Changing the code

1. Fork the repository and make a branch.
2. To see the simulator, open `simulator/index.html`. The watch face is in `face/app/lua`.
3. Run the tests below.
4. Open a pull request that says what changed and why. Say if you tried it on a real band, and which one.

## Testing

The tests run the code of the face on a make-believe band, and compare what it draws with the simulator, pixel by pixel. They need
Python 3.12 or newer and Node.js:

```
pip install -r requirements.txt
python tools/images.py
npm install --prefix tests
node tests/test.js tests tests/out
python tests/render.py tests/out | python tests/compare.py
```

For the other two screens, add `horizontal` or `full` at the end of the `test.js` and `compare.py` lines, and use another output
folder. If you changed a screen on purpose, `tests/browser.js` tells how to update what the tests expect.

## Building the watch face

This needs Windows and the EasyFace Gen2 compiler, V451 (`Compiler.exe`, made by others and not included):

```
python tools/images.py
python tools/build.py "path/to/the/folder/of/Compiler.exe"
```

The face is written to `dist/Miketch-9-Pro.face`. For the Smart Band 10 Pro, add `10pro` at the end of the last line.

## Guidelines

- The game decides. When in doubt, do what the Pokétch of Pokémon Platinum does.
- The face and the simulator draw the same pixels: a change in one needs the same change in the other.
- Add a test for a fix or a new rule.
- Keep the face light. It runs on a small band, so draw again only what changed.
- Code, comments and texts are in English, short and plain.
- Never add the game (`.nds`), a save (`.sav`) or a link to download them.

## Code of conduct

This project follows the [Code of Conduct](CODE_OF_CONDUCT.md).

By contributing, you agree that your work is licensed under the [GNU GPL, version 3](LICENSE) only.
