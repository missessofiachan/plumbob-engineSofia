# Sofia modules

Sofia-specific engine changes live here, grouped first by their host project and
then by feature. `SimsSDL/` contains client features and is compiled into
`SimsSDL`; it is not a dynamically loaded pack. Keep each feature's logic in
its own directory and keep hooks into the upstream engine small.

The existing pack and plugin system remains available for separately
installable mods. A feature in this directory is not automatically a pack and
cannot be removed from a compiled build by deleting its source folder.

## Discord Rich Presence

The built-in `SimsSDL/Discord` module uses Discord's local IPC protocol without
the native Discord SDK. Configure it under Play Options → Discord. Presence is
enabled by default; the details toggle hides names, funds, addresses, actions,
and custom career text. `--discord-rpc-debug` enables diagnostic IPC logging,
including the outgoing presence payload.

The sampler uses the active UI and gameplay panel for mode, district, selected
Sim, motives, funds and clock, the neighborhood map for cached family and lot
names, the budget report for property value, and Seasons client state where
available. Fire is detected from the simulation's fire objects. Family and lot
names may be unavailable when entering a lot directly without visiting its map;
burglar and Grim presence are omitted because no reliable event discriminator
is currently exposed. Unknown values are omitted rather than guessed.

Discord artwork must be uploaded to application `1588223431621480519`:
`sims1_logo`, `hood_neighborhood`, `hood_downtown`, `hood_vacation`,
`hood_oldtown`, `hood_studiotown`, `hood_magictown`, `mode_cas`, `mode_build`,
`mode_buy`, `season_spring`, `season_summer`, `season_autumn`, `season_winter`,
`plumbob_idle`, `plumbob_red`, `plumbob_orange`, `plumbob_yellow`,
`plumbob_green`, `plumbob_bright_green`, `plumbob_fire`, `plumbob_burglar`,
and `plumbob_grim`. Discord cannot display artwork that has not been registered.
Build all of these with [`tools/discord-assets/build_assets.py`](../tools/discord-assets/README.md).
