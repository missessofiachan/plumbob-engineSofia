# Contributing

[← Plumbob Engine](README.md)

Plumbob Engine uses C# (.NET 9) and SDL3. SDL GPU provides Metal on macOS, Direct3D 12 and Vulkan on Windows, and Vulkan on Linux. A Windows C++ renderer implements the same rendering operations on Direct3D 11.

## What you need

- The .NET 9 SDK
- SDL3: `brew install sdl3` on macOS, `SDL3_DIR` or `-SdlDir` on Windows, `SDL3_DIR` or `SDL3_LIB` on Linux
- Your own copy of *The Sims 1* to play or run tests that need game files

The Windows package build needs CMake, Visual Studio with Desktop development with C++, and the Windows SDK with DXC. `tools/build_windows_sdl.ps1` prepares SDL 3.4.22 with [a fix for a Direct3D 12 crash](native/SDL3/d3d12-descriptor-heaps.patch). Point `-SdlDir` at its output. Packaging compiles the core and pack shaders to both DXBC and DXIL before sealing each pack.

## Build and test

On macOS, start with `./tools/dev status`. The [development workflow](tools/workflow/README.md) covers focused builds, side-by-side reviews, testing and signed verification.

```sh
# Refresh the development client and run a focused check
./tools/dev test PlumbobUiTests
./tools/dev play catalog-search

# Build the signed macOS app, check installed content and play selected flows
./tools/dev verify
SIMS_GAME_DIR="/path/to/The Sims 1" ./tools/play_sdl.command

# Package release archives into dist/
./tools/package_release.command <version>
pwsh -File tools/build_windows_sdl.ps1 -OutDir C:\path\to\SDL3
pwsh -File tools/package_windows.ps1 -Version <version> -SdlDir C:\path\to\SDL3
./tools/package_linux.sh <version>

# Run unit and client tests on any supported platform
dotnet test native/SimsEngine.Tests/SimsEngine.Tests.csproj -c Release -p:EnableWindowsTargeting=true --filter "FullyQualifiedName!~E2E" --nologo
```

For an optimized local Linux x64 build, run `./build.sh` from the host. It uses
the `fedora` distrobox, the .NET 9 SDK, Clang, Ninja, mold, sccache, and SDL3
build dependencies (including ALSA, PulseAudio, PipeWire, Wayland, X11 and
Vulkan development files). SDL3 3.4.22 and mimalloc 3.7.2 sources are fetched
into `runtime/native-build`; their native libraries use `-march=native`,
ThinLTO and mold. Set `PLUMBOB_DISTROBOX`, `PLUMBOB_INSTALL_DIR`, or
`PLUMBOB_JOBS` to change the container, destination, or parallelism. The
default destination is `~/Desktop/Plumbob Engine`; existing matching files are
overwritten, but unrelated files are not removed.

Run `./build.sh --help` for options including `--portable`, `--test`, and
`--no-stage`. The self-contained .NET application retains ReadyToRun and
runtime-loaded plugins; its JIT selects instructions for the running CPU.
`--pgo` opts into .NET dynamic PGO, which profiles and optimizes code during
each play session; it is off by default. This is not a two-pass trained
native build, and the bundled .NET runtime itself is prebuilt. The launcher
preloads mimalloc for native allocations; it does not replace the .NET managed
garbage collector.

## Make a pack

Use the [Plumbob Engine UI guide](native/SimsPluginApi/PlumbobUI.md) to build classic windows in C# or JSON. The [Savings Goal example](native/Examples/SavingsGoal) shows both in one pack.

The [guide to Sims in a pack](native/SimsPluginApi/Sims.md) shows how to change the way Sims move, speak and look, add an age to Create a Sim, and stage a scene. The [Generations pack](native/Plugins/Generations) is built with it.

Packs built only on the [plugin SDK](native/SimsPluginApi) can use any license.

## Find your way around

| Folder | Contents |
| --- | --- |
| `native/SimsEngine` | SimAntics VM, routing, file formats, lot state |
| `native/SimsSimulation` | Lot host, scene exporter, catalog and neighborhood services |
| `native/SimsSDL` | SDL3 client, GPU renderer, interface, audio, shaders |
| `native/SimsPluginApi` | Plugin SDK for packs |
| `native/Plugins` | Bundled plugin packs |
| `native/SimsEngine.Tests` | xUnit tests |
| `tools/` | Build, shader, and packaging scripts |
