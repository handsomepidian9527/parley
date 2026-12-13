# Source from the project root. Local pins must never change the user's toolchain.
export CARGO_HOME="$PWD/.tools/cargo" RUSTUP_HOME="$PWD/.tools/rustup"
export PATH="$PWD/.tools/xcodegen/bin:$PWD/.tools/bin:$CARGO_HOME/bin:$PATH"
export CARGO_NET_OFFLINE=true RUSTUP_AUTO_INSTALL=0 RUSTUP_NO_UPDATE_CHECK=1
export CARGO_TARGET_DIR="$PWD/target" TMPDIR="$PWD/.build/tmp"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/modules"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH"
export PARLEY_XC_FILTER="${PARLEY_XC_FILTER:-$HOME/.local/bin/xc-filter}"
export HOME="$PWD/.build/home" CFFIXED_USER_HOME="$PWD/.build/home"
export XDG_CACHE_HOME="$PWD/.build/cache" XDG_CONFIG_HOME="$PWD/.build/config" XDG_DATA_HOME="$PWD/.build/data"
mkdir -p "$HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
