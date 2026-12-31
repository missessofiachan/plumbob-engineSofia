#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
box="${PLUMBOB_DISTROBOX:-fedora}"
destination="${PLUMBOB_INSTALL_DIR:-$HOME/Desktop/Plumbob Engine}"
inside=0
portable=0
pgo=0
tests=0
clean=0
stage_install=1
verbose=0

usage() {
  cat <<'EOF'
Usage: ./build.sh [options]

Build a self-contained Linux x64 package in the Fedora distrobox.
  --portable       Target x86-64-v3 instead of the build CPU
  --clang          Use Clang and ThinLTO (the default)
  --pgo            Enable .NET dynamic PGO during gameplay
  --no-pgo         Disable .NET dynamic PGO (the default)
  --test           Run the non-E2E .NET test suite
  --clean          Clean native build outputs before rebuilding
  --no-stage       Write to runtime/native-build/output, not the install folder
  -v, --verbose    Show native compiler commands
  -h, --help       Show this help

PLUMBOB_DISTROBOX selects the distrobox (default: fedora).
PLUMBOB_INSTALL_DIR selects the destination (default: ~/Desktop/Plumbob Engine).
PLUMBOB_JOBS limits native build parallelism (default: 8).
SIMS_GAME_DIR optionally identifies your own game for release validation.
EOF
}

original_args=("$@")
while (($#)); do
  case "$1" in
    --inside-container) inside=1 ;;
    --portable) portable=1 ;;
    --clang) ;;
    --pgo) pgo=1 ;;
    --no-pgo) pgo=0 ;;
    --test) tests=1 ;;
    --clean) clean=1 ;;
    --no-stage) stage_install=0 ;;
    -v|--verbose) verbose=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "error: unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if (( ! inside )) && [[ -z "${CONTAINER_ID:-}" && ! -f /run/.containerenv ]]; then
  command -v distrobox >/dev/null || { echo "error: distrobox is required" >&2; exit 1; }
  exec distrobox enter "$box" -- env \
    PLUMBOB_INSTALL_DIR="$destination" PLUMBOB_JOBS="${PLUMBOB_JOBS:-8}" \
    SIMS_GAME_DIR="${SIMS_GAME_DIR:-}" \
    bash "$root/build.sh" --inside-container "${original_args[@]}"
fi

if [[ "$(uname -m)" != x86_64 ]]; then
  echo "error: this Linux package targets x86_64" >&2
  exit 1
fi
for tool in cmake ninja clang clang++ llvm-ar llvm-ranlib mold sccache git python3 pkg-config rsync; do
  command -v "$tool" >/dev/null || { echo "error: missing required tool: $tool" >&2; exit 1; }
done
for dependency in alsa libpulse libpipewire-0.3 wayland-client x11 vulkan; do
  pkg-config --exists "$dependency" || { echo "error: missing development dependency: $dependency" >&2; exit 1; }
done

build_root="$root/runtime/native-build"
mkdir -p "$build_root/src"
if [[ -x "$build_root/dotnet/dotnet" ]]; then
  export DOTNET_ROOT="$build_root/dotnet"
  export PATH="$DOTNET_ROOT:$PATH"
fi
if ! command -v dotnet >/dev/null || ! dotnet --version >/dev/null; then
  echo "error: .NET 9 SDK is required (see global.json)" >&2
  exit 1
fi
export DOTNET_CLI_HOME="$root/runtime/dotnet"
export NUGET_PACKAGES="$root/runtime/nuget"
export NUGET_HTTP_CACHE_PATH="$root/runtime/nuget-http-cache"
export DOTNET_CLI_TELEMETRY_OPTOUT=1

fetch_source() {
  local name="$1" url="$2" tag="$3" commit="$4" path="$build_root/src/$1"
  if [[ ! -d "$path" ]]; then
    git clone --depth 1 --branch "$tag" "$url" "$path"
  fi
  if [[ "$(git -C "$path" rev-parse HEAD)" != "$commit" ]] || \
     [[ -n "$(git -C "$path" status --porcelain --untracked-files=no)" ]]; then
    echo "error: unexpected or modified source in $path" >&2
    exit 1
  fi
}

fetch_source SDL3 https://github.com/libsdl-org/SDL.git release-3.4.22 4efb4a0d95e8187a77f2574d197e6843e483c5bf
fetch_source mimalloc https://github.com/microsoft/mimalloc.git v3.7.2 d152301e379fd5040408a9a1f60b4b0db9811ab4

cpu=native
cpu_flags="-march=native -mtune=native"
if (( portable )); then
  cpu=x86-64-v3
  cpu_flags="-march=x86-64-v3 -mtune=generic"
fi
native_build="$build_root/clang-$cpu"
jobs="${PLUMBOB_JOBS:-8}"
if [[ ! "$jobs" =~ ^[1-9][0-9]*$ ]]; then
  echo "error: PLUMBOB_JOBS must be a positive integer" >&2
  exit 1
fi
common=(
  -G Ninja -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++
  -DCMAKE_AR="$(command -v llvm-ar)" -DCMAKE_RANLIB="$(command -v llvm-ranlib)"
  -DCMAKE_C_COMPILER_LAUNCHER="$(command -v sccache)"
  -DCMAKE_CXX_COMPILER_LAUNCHER="$(command -v sccache)"
  -DCMAKE_C_FLAGS="$cpu_flags -flto=thin"
  -DCMAKE_CXX_FLAGS="$cpu_flags -flto=thin"
  -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=mold -flto=thin"
  -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=mold -flto=thin"
  -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
)
build_args=(--parallel "$jobs")
if (( verbose )); then build_args+=(--verbose); fi

echo "Building SDL3 and mimalloc: Clang, $cpu, ThinLTO, mold, sccache"
cmake -S "$build_root/src/SDL3" -B "$native_build/sdl" "${common[@]}" \
  -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_TEST_LIBRARY=OFF \
  -DSDL_EXAMPLES=OFF -DSDL_JACK=OFF
cmake -S "$build_root/src/mimalloc" -B "$native_build/mimalloc" "${common[@]}" \
  -DMI_BUILD_SHARED=ON -DMI_BUILD_STATIC=OFF -DMI_BUILD_OBJECT=OFF -DMI_BUILD_TESTS=OFF -DMI_OVERRIDE=ON
if (( clean )); then
  cmake --build "$native_build/sdl" --target clean
  cmake --build "$native_build/mimalloc" --target clean
fi
cmake --build "$native_build/sdl" "${build_args[@]}"
cmake --build "$native_build/mimalloc" "${build_args[@]}"

if (( tests )); then
  dotnet test "$root/native/SimsEngine.Tests/SimsEngine.Tests.csproj" -c Release \
    -p:EnableWindowsTargeting=true -p:NuGetAudit=false \
    --filter "FullyQualifiedName!~SimsEngine.Tests.E2E." --nologo
fi

stage="$(mktemp -d "$build_root/stage.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
export PLUMBOB_PACKAGE_STAGE="$stage"
export PLUMBOB_PACKAGE_STAGE_ONLY=1
export PLUMBOB_R2R_PGO=false
if (( pgo )); then export PLUMBOB_TIERED_PGO=true; else export PLUMBOB_TIERED_PGO=false; fi
export SDL3_LIB="$native_build/sdl/libSDL3.so.0"
bash "$root/tools/package_linux.sh"

cp -L "$native_build/mimalloc/libmimalloc.so" "$stage/libmimalloc.so"
mkdir -p "$stage/licenses"
cp "$build_root/src/mimalloc/LICENSE" "$stage/licenses/mimalloc.txt"
cp "$build_root/src/SDL3/LICENSE.txt" "$stage/licenses/SDL3.txt"
mv "$stage/SimsSDL" "$stage/SimsSDL.bin"
cat > "$stage/SimsSDL" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export LD_LIBRARY_PATH="$dir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LD_PRELOAD="libmimalloc.so${LD_PRELOAD:+:$LD_PRELOAD}"
exec "$dir/SimsSDL.bin" "$@"
EOF
chmod 755 "$stage/SimsSDL" "$stage/SimsSDL.bin"
for library in "$stage/SimsSDL.bin" "$stage/libSDL3.so.0" "$stage/libmimalloc.so"; do
  if ldd "$library" | grep -q 'not found'; then
    echo "error: unresolved native dependencies in $library" >&2
    ldd "$library" >&2
    exit 1
  fi
done
python3 "$root/tools/checks/check_release_bundle.py" "$stage" --platform linux

if (( ! stage_install )); then destination="$build_root/output"; fi
mkdir -p "$destination"
rsync -a "$stage/" "$destination/"
if ! MIMALLOC_VERBOSE=1 "$destination/SimsSDL" --help >"$stage/launcher-smoke.log" 2>&1; then
  cat "$stage/launcher-smoke.log" >&2
  echo "error: installed launcher failed its smoke test" >&2
  exit 1
fi
if ! grep -q '^mimalloc: process init:' "$stage/launcher-smoke.log"; then
  cat "$stage/launcher-smoke.log" >&2
  echo "error: installed launcher did not load mimalloc" >&2
  exit 1
fi
echo "Finished: $destination"
echo "Run: $destination/SimsSDL"
echo "Dynamic PGO: $PLUMBOB_TIERED_PGO"
