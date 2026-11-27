#!/bin/sh
# Confere, no Mac, se a versão Windows compila (não gera o .exe).
# Precisa do rustup com o alvo do Windows:
#   brew install rustup && rustup toolchain install stable --profile minimal --target x86_64-pc-windows-msvc
# O llvm-rc de mentirinha só existe para o build script do Tauri passar (o ícone do .exe não é gerado).
set -e
cd "$(dirname "$0")/../src-tauri"
TC="$HOME/.rustup/toolchains/stable-$(uname -m | sed 's/arm64/aarch64/')-apple-darwin/bin"
FAKE="$(mktemp -d)"
cat > "$FAKE/llvm-rc" <<'RC'
#!/bin/sh
prev=""
for a in "$@"; do case "$prev" in /fo|-fo|/FO|-FO) : > "$a" ;; esac; prev="$a"; done
RC
chmod +x "$FAKE/llvm-rc"
PATH="$FAKE:$TC:$PATH" RUSTC="$TC/rustc" "$TC/cargo" check --target x86_64-pc-windows-msvc --target-dir target/win-check "$@"
rm -rf "$FAKE"
