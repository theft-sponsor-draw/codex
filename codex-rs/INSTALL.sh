#!/usr/bin/env bash

# =============================================================================
# INSTALL ONLY CODEX (without running this script or setting up the daemon)
# From codex-rs/ (the directory containing this script), run:
#   cargo install --locked --path cli --bin codex
# Then launch it with:
#   codex --no-daemon
# =============================================================================

# | Component                     | What it does                                                                                                  |
# | ----------------------------- | ------------------------------------------------------------------------------------------------------------- |
# | **V8**                        | The C++ JavaScript engine developed for Chromium: parsing, execution, garbage collection and JIT compilation. |
# | **Rusty V8**                  | The Deno project’s bindings that let Rust programs embed and call V8. Its Cargo crate is named **`v8`**.      |
# | **`codex-code-mode-runtime`** | OpenAI’s Rust code that creates the JavaScript execution environment and connects it to Codex’s tools.        |
# | **`codex-code-mode-host`**    | The executable containing that runtime, the Rusty V8 bindings and V8 itself.                                  |
# | **`codex`**                   | The CLI and agent machinery, which communicates with the model and starts the host process.                   |

# To list release tags, newest first:
# git tag --sort=-version:refname

# Run: bash /path/to/codex/codex-rs/INSTALL.sh
# For native x86_64 GNU/Linux, with stable Rust, Python 3.11+, ripgrep, git,
# a C/C++ compiler, pkg-config, strip, and glib-2.0 development headers installed.
# Uses matching prebuilt V8 artifacts by default. Set V8_FROM_SOURCE=1 to build
# V8 locally instead; that requires additional build tools, time and disk space.

(
    set -euo pipefail
    cd "$(dirname "${BASH_SOURCE[0]}")"

    source_dir="$PWD"
    package_dir="$HOME/.local/lib/codex-source"
    cargo_bin_dir="${CARGO_HOME:-$HOME/.cargo}/bin"
    rg_bin="$(command -v rg)" || {
        echo "Install ripgrep (rg) and ensure it is on PATH before running this script." >&2
        exit 1
    }

    export RUSTUP_TOOLCHAIN="${RUSTUP_TOOLCHAIN:-stable}"
    export CODEX_REPO_ROOT="$source_dir/.."
    export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$source_dir/target/source-install}"
    export CARGO_PROFILE_RELEASE_DEBUG=false

    # Stage separately so rg can come from the existing installation.
    mkdir -p "${package_dir%/*}"
    staging_dir="$(mktemp -d "$package_dir.XXXXXX")"
    trap 'rm -rf "$staging_dir"' EXIT

    # Keep the binaries and package metadata in sync with this checkout.
    python3 "$source_dir/../scripts/build_codex_package.py" \
        --target x86_64-unknown-linux-gnu \
        --cargo-profile release \
        --package-dir "$staging_dir" \
        --rg-bin "$rg_bin"

    rm -rf "$package_dir"
    mv "$staging_dir" "$package_dir"
    mkdir -p "$cargo_bin_dir"
    ln -sfn "$package_dir/bin/codex" "$cargo_bin_dir/codex"

    # First start installs a missing daemon package; an existing package is reused.
    "$package_dir/bin/codex" app-server daemon start
    # Copy and pin this build, replacing any older package. Asks for confirmation
    # and restarts the daemon; active work may be interrupted.
    "$package_dir/bin/codex" app-server daemon update --from-cli

    # Keep $cargo_bin_dir on PATH and retain $package_dir. Rerun to rebuild;
    # plain `codex app-server daemon update` switches to production releases.
)
