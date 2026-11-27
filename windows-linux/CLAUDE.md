# Claudinho (Windows e Linux) — instruções para o Claude

Este é o app **Claudinho** para Windows e Linux (Tauri: núcleo em Rust em `src-tauri/`, interface em HTML/JS em `src/`).
Quando a pessoa pedir para **instalar, montar, compilar ou testar o Claudinho**, siga este roteiro. Fale com ela em **português do Brasil**.

> No **macOS**, não use esta pasta: a versão Mac fica em `../macos` (rode `cd ../macos && ./install.sh`).

## 1. Descubra o sistema

- Windows: PowerShell (`$env:OS` = `Windows_NT`).
- Linux: veja a distro em `/etc/os-release` e se a sessão é X11 ou Wayland (`echo $XDG_SESSION_TYPE`).

## 2. Pré-requisitos (instale só o que faltar; confira antes com `--version`)

Peça confirmação à pessoa antes de instalar programas no computador dela.

### Windows

1. **Microsoft C++ Build Tools** (compilador do Rust no Windows), com "Desenvolvimento para desktop com C++":
   ```powershell
   winget install --id Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
   ```
   (A instalação pode pedir para aceitar a licença da Microsoft: é a pessoa quem aceita.)
2. **WebView2**: já vem no Windows 10/11 atualizado. Se faltar: `winget install --id Microsoft.EdgeWebView2Runtime`.
3. **Rust**: `winget install --id Rustlang.Rustup` e depois `rustup default stable-msvc`.
4. **Node.js**: `winget install --id OpenJS.NodeJS.LTS`.
5. Feche e abra o terminal (para o PATH atualizar) e confira: `rustc --version`, `cargo --version`, `node --version`.

### Linux (Debian/Ubuntu; em outras distros, os pacotes equivalentes)

```bash
sudo apt update
sudo apt install -y build-essential curl wget file libwebkit2gtk-4.1-dev libxdo-dev libssl-dev \
  libayatana-appindicator3-dev librsvg2-dev
# opcionais: duplo clique (X11) e música
sudo apt install -y wmctrl playerctl
# Rust e Node, se faltarem
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y && . "$HOME/.cargo/env"
sudo apt install -y nodejs npm     # ou o Node LTS pelo nvm, se o da distro for muito antigo (precisa ≥ 18)
```

Fedora: `sudo dnf install webkit2gtk4.1-devel openssl-devel libappindicator-gtk3-devel librsvg2-devel wmctrl playerctl` e o grupo "C Development Tools and Libraries".
Arch: `sudo pacman -S webkit2gtk-4.1 base-devel openssl libappindicator-gtk3 librsvg wmctrl playerctl`.

## 3. Monte o instalador

Dentro desta pasta (`windows-linux/`):

```bash
npm install
npx tauri build
```

A primeira vez demora (5–15 min). O resultado fica em `src-tauri/target/release/bundle/`:

- **Windows:** `nsis/Claudinho_*_x64-setup.exe` (recomendado) ou `msi/*.msi`.
- **Linux:** `deb/*.deb` e `appimage/*.AppImage` (e `rpm/` em distros com rpm).

Se der erro, leia a mensagem, corrija o pré-requisito que faltou e rode de novo. Erros comuns:
- `link.exe not found` / `MSVC` → faltam os C++ Build Tools (passo 1 do Windows), ou o terminal não foi reaberto.
- `webkit2gtk` / `pkg-config` / `openssl` → faltam os pacotes de desenvolvimento do Linux.
- `appimage` falhando no Linux → o `.deb` já basta; ou rode `npx tauri build --bundles deb`.

## 4. Instale e conecte

- **Windows:** rode o `setup.exe`. Como o app não é assinado, o Windows pode avisar: a pessoa clica em **Mais informações ▸ Executar assim mesmo**.
- **Linux:** `sudo apt install ./src-tauri/target/release/bundle/deb/Claudinho_*.deb` (ou dê `chmod +x` no `.AppImage` e rode).

Depois:
1. Abra o **Claudinho**: ele aparece na **bandeja do sistema** (no GNOME/Ubuntu, a extensão *AppIndicator* precisa estar ligada; o Ubuntu já vem com ela).
2. Conecte ao Claude Code: menu da bandeja (botão direito) ▸ **Conectar ao Claude Code**.
   Ou pelo terminal, com o executável instalado: `claudinho install` (Linux, após o `.deb`) ou, no Windows,
   `& "$env:LOCALAPPDATA\Claudinho\claudinho.exe" install` (o instalador `setup.exe` instala só para o usuário, nessa pasta).
   Isso registra os hooks em `~/.claude/settings.json` (com backup em `settings.json.claudinho-backup`).
3. Opcional: menu da bandeja ▸ **Iniciar com o sistema**.

## 5. Confira que funciona

- Mande um prompt no Claude Code: o Claudinho da bandeja deve martelar ("Trabalhando") e comemorar no fim ("Feito!").
- Clique no ícone da bandeja: abre o painel. Dois cliques no Claudinho do painel trazem a janela da sessão; cinco cliques, ele dança.
- Menu da bandeja ▸ **Abrir Claudinho…**: a janela com estatísticas, conquistas, guarda-roupa, aniversários e ajustes.
- Um pedido de permissão do Claude mostra **Permitir / Negar / Ver** no painel.

Peça à pessoa para anotar o que não funcionou (ícone, painel, posição, Permitir/Negar, consumo de CPU) para reportar.

## Para desenvolver

- Rodar sem instalar: `npx tauri build --debug --no-bundle` e abrir `src-tauri/target/debug/claudinho`.
- Testes do núcleo: `cd src-tauri && cargo test`.
- Contrato entre núcleo, desenho e janela: `docs/CONTRATO.md`. Comportamento de referência: a versão Mac em `../macos/Sources`.
- Desinstalar os hooks: `claudinho uninstall`.
