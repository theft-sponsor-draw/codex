#!/usr/bin/env bash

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
# For native x86_64 GNU/Linux, with stable Rust, Python 3, curl, git,
# a C/C++ compiler, pkg-config, autoconf, bison, gettext, make, and development
# headers for glib-2.0, ncurses and libclang 19+ installed.
# Set LIBCLANG_PATH if needed, e.g. /usr/lib/llvm-19/lib.
# V8 needs substantial build time and disk space. Its build may download tools,
# including Chromium's Rust toolchain. GN, NINJA and a compatible CLANG_BASE_PATH
# can point it at local tools. Cargo dependencies and zsh source need downloading.

(
    set -euo pipefail
    cd "$(dirname "${BASH_SOURCE[0]}")"

    source_dir="$PWD"
    target=x86_64-unknown-linux-gnu
    build_dir="$source_dir/target/source-install"
    package_dir="$HOME/.local/lib/codex-source"
    cargo_bin_dir="${CARGO_HOME:-$HOME/.cargo}/bin"
    version="$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml)"

    # Compile V8 and generate its bindings instead of using release artifacts.
    export V8_FROM_SOURCE=1
    unset RUSTY_V8_ARCHIVE RUSTY_V8_SRC_BINDING_PATH
    export CARGO_PROFILE_RELEASE_STRIP=symbols
    export CARGO_PROFILE_RELEASE_DEBUG=false

    cargo +stable build --locked --release --target "$target" \
        --target-dir "$build_dir" \
        --bin codex --bin codex-code-mode-host --bin bwrap

    # Same ripgrep version as scripts/codex_package/rg, compiled locally.
    cargo +stable install --locked --version '=15.2.0' \
        --target "$target" --target-dir "$build_dir" \
        --root "$build_dir/tools" ripgrep

    # This revision accepts our EXEC_WRAPPER patch; an ordinary zsh does not.
    # Use a fresh source directory so rerunning does not apply the patch twice.
    zsh_dir="$(mktemp -d "$build_dir/zsh.XXXXXX")"
    git clone https://git.code.sf.net/p/zsh/code "$zsh_dir"
    (
        cd "$zsh_dir"
        git checkout 77045ef899e53b9598bebc5a41db93a548a40ca6
        git apply "$source_dir/shell-escalation/patches/zsh-exec-wrapper.patch"
        ./Util/preconfig
        ./configure
        make -j"$(nproc)"
    )

    # The daemon needs a complete package, not just executables in ~/.cargo/bin.
    mkdir -p "$package_dir/bin" "$package_dir/codex-path" \
        "$package_dir/codex-resources/zsh/bin" "$cargo_bin_dir"
    install -m 755 "$build_dir/$target/release/codex" "$package_dir/bin/codex"
    install -m 755 "$build_dir/$target/release/codex-code-mode-host" \
        "$package_dir/bin/codex-code-mode-host"
    install -m 755 "$build_dir/$target/release/bwrap" "$package_dir/codex-resources/bwrap"
    install -m 755 "$build_dir/tools/bin/rg" "$package_dir/codex-path/rg"
    install -m 755 "$zsh_dir/Src/zsh" "$package_dir/codex-resources/zsh/bin/zsh"

    cat > "$package_dir/codex-package.json" <<EOF
{
  "layoutVersion": 1,
  "version": "$version",
  "target": "$target",
  "variant": "codex",
  "entrypoint": "bin/codex",
  "resourcesDir": "codex-resources",
  "pathDir": "codex-path"
}
EOF

    ln -sfn "$package_dir/bin/codex" "$cargo_bin_dir/codex"

    # First start installs a missing daemon package; an existing package is reused.
    "$package_dir/bin/codex" app-server daemon start
    # Copy and pin this build, replacing any older package. Asks for confirmation
    # and restarts the daemon; active work may be interrupted.
    "$package_dir/bin/codex" app-server daemon update --from-cli

    # Keep $cargo_bin_dir on PATH and retain $package_dir. Rerun to rebuild;
    # plain `codex app-server daemon update` switches to production releases.
)
