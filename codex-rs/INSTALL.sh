#!/bin/env bash

# | Component                     | What it does                                                                                                  |
# | ----------------------------- | ------------------------------------------------------------------------------------------------------------- |
# | **V8**                        | The C++ JavaScript engine developed for Chromium: parsing, execution, garbage collection and JIT compilation. |
# | **Rusty V8**                  | The Deno project’s bindings that let Rust programs embed and call V8. Its Cargo crate is named **`v8`**.      |
# | **`codex-code-mode-runtime`** | OpenAI’s Rust code that creates the JavaScript execution environment and connects it to Codex’s tools.        |
# | **`codex-code-mode-host`**    | The executable containing that runtime, the Rusty V8 bindings and V8 itself.                                  |
# | **`codex`**                   | The CLI and agent machinery, which communicates with the model and starts the host process.                   |

# To list release tags, newest first:
# git tag --sort=-version:refname

(
    set -euo pipefail

    v8_version=150.4.0
    v8_target=x86_64-unknown-linux-gnu
    v8_variant="ptrcomp_sandbox_release_${v8_target}"
    v8_dir="$HOME/.cache/codex-v8/$v8_version/$v8_target"
    v8_url="https://github.com/openai/codex/releases/download/rusty-v8-v${v8_version}"

    v8_archive="librusty_v8_${v8_variant}.a.gz"
    v8_binding="src_binding_${v8_variant}.rs"
    v8_checksums="rusty_v8_${v8_variant}.sha256"

    mkdir -p "$v8_dir"

    # Download the library, matching bindings, and checksums.
    for file in "$v8_archive" "$v8_binding" "$v8_checksums"; do
        curl --fail --location --retry 3 \
            "$v8_url/$file" -o "$v8_dir/$file"
    done

    # Stop if either artifact fails verification.
    (
        cd "$v8_dir"
        sha256sum --check "$v8_checksums"
    )

    unset V8_FROM_SOURCE
    export RUSTY_V8_ARCHIVE="$v8_dir/$v8_archive"
    export RUSTY_V8_SRC_BINDING_PATH="$v8_dir/$v8_binding"

    cargo +1.95.0 install --locked \
        --target "$v8_target" \
        --path code-mode-host \
        --bin codex-code-mode-host
)
