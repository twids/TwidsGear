# Testing and packaging Twids Gear

[Back to Twids Gear](../README.md) · [Player guide](guide.md)

## Run the simulated client

Run these commands from the repository root with [uv](https://docs.astral.sh/uv/). The test suite runs the actual addon in Lua 5.1 using Lupa. The fake client provides inventory, Equipment Manager, talent events, frames and timers.

```sh
uv run --python 3.12 --with lupa python tests/run.py
```

You can pass a path to the folder containing an installed `TwidsGear.toc` as the last argument. Each scenario starts in a fresh Lua runtime.

## Build the Forever ZIP

```sh
uv run --python 3.12 python tools/package.py
```

The packager reads the version and module list from `TwidsGear.toc`. It writes `dist/TwidsGear-<version>-forever.zip` and prints its SHA-256 checksum. The archive has a single top-level `TwidsGear/` folder containing the manifest and the Lua files in load order. All tools, images and tests stay outside the package.

For a new version, update the TOC, run the tests and extract the ZIP into a clean directory. Run the tests again against its `TwidsGear` folder. Attach the ZIP to the matching GitHub release. The [WowUp Hub guide](https://wowup.io/guide/wowup/hub) describes the expected ZIP layout and the `.previews` directory.

## Check in game

The simulator cannot verify live tooltips, protected actions or server timing. Use a character with two test sets and enough room for temporary sets.

- Link both specs, switch in each direction and check the equipped items.
- Equip a ring, hover over both saved slots, then press **Esc**. Check that the saved sets stayed unchanged.
- Choose a different ring slot per set, save, and verify both positions in Equipment Manager.
- Change one **Include** box. Switch sets and check that the ignored slot stays untouched.
- Equip a fishing pole, put both weapons back, then equip a new item. Only the new item should prompt with the default settings.
- Check **Never ask about**, choose **Skip & remember**, then remove the item with `/tg ignored` and verify that it can prompt again.

When [reporting an issue](https://github.com/twids/TwidsGear/issues), include the game build, addon version, affected slots, active spec and the steps that reproduce it. Please remove player names and account details from screenshots and logs.
