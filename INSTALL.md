# Build and install Codex CLI from source

Run these commands from the repository root.

## Inspect available versions

To list release tags, newest first:

```bash
git tag --sort=-version:refname
```

The following commands build whichever branch, tag, or commit is currently
checked out.

## Install Codex CLI

```bash
cd codex-rs
cargo install --locked --path cli --bin codex \
  # --force                                   \
  --config 'profile.release.strip="symbols"'  \ 
  --config 'profile.release.debug=false'      \
```

`cargo install` builds in release mode automatically and installs the `codex`
executable to `~/.cargo/bin`. The profile overrides remove symbols and debug
line tables to reduce the binary size. This makes crash traces and debugging
less informative but does not affect normal operation.

When installing with `--path`, Cargo normally rebuilds and reinstalls the local
package without `--force`. Add `--force` only if Cargo refuses to overwrite a
`codex` binary installed by another package.

Verify the installation:

```bash
command -v codex
ls -lh ~/.cargo/bin/codex
file ~/.cargo/bin/codex
codex --version
```

## Build without installing

```bash
cd codex-rs
cargo build --release --locked -p codex-cli --bin codex \
  --config 'profile.release.strip="symbols"' \
  --config 'profile.release.debug=false'
./target/release/codex --version
```

The resulting executable remains at `codex-rs/target/release/codex` and is not
copied into `~/.cargo/bin`.
