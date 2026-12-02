# Claudinho — Windows e Linux (em construção)

[English](README.md) · **Português**

Versão do Claudinho para **Windows e Linux**, feita com [Tauri](https://tauri.app): núcleo em Rust e interface em HTML/CSS/JS.
O mascote é o mesmo da versão Mac, portado para canvas ([`src/mascot.js`](src/mascot.js)).

> No Mac, use a versão nativa em [`../macos`](../macos): ela tem a Touch Bar e todos os recursos.

## O que já funciona (etapa 1)

- [x] **Hook embutido** no executável: `claudinho hook <estado>`. Faz o mesmo que o hook de shell da versão Mac, sem precisar de shell, Python ou `plutil`, e grava em `~/.claude/claudebar/` no mesmo formato.
- [x] `claudinho install` / `claudinho uninstall`: registram e removem os hooks no `~/.claude/settings.json` (com backup).
- [x] **Status** igual ao da versão Mac: Pronto, Trabalhando (com o comando e o tempo), Precisa de você, Feito!, Dormindo e Sem limite de uso.
- [x] **Ícone na bandeja**: um clique abre o painel colado no ícone (embaixo dele no Linux, em cima dele no Windows), e o botão direito abre o menu.
- [x] **Painel** translúcido com o Claudinho animado e o status, mais **Permitir / Negar / Ver** quando o Claude pede permissão. O 📍 aparece com o mouse por perto: fixado, o painel fica aberto e dá para arrastar.
- [x] **Tirinha flutuante**, ligada pelo menu da bandeja: fica por cima das janelas e dá para arrastar.
- [x] **Claudinho animado no ícone da bandeja**, com os mesmos desenhos da versão Mac (quadros em `src-tauri/tray/`, gerados por `tools/tray-frames.html`).
- [x] **Conectar ao Claude Code** pelo menu da bandeja (registra os hooks, sem terminal).
- [x] **Iniciar com o sistema**, pelo menu da bandeja.

### Ainda não testado

Só foi compilado e aberto num Mac. **Falta testar de verdade no Windows e no Linux.**

## O que já funciona (etapa 2 — tudo da versão Mac que faz sentido fora dela)

- [x] **Janela do app** ("Abrir Claudinho…" no menu da bandeja), no estilo do Claude, com modo claro e escuro:
  **Início** (nível e XP, humor e energia, streak, números, horas trabalhadas, calendário de 12 meses, resumo da semana, próxima data especial),
  **Animações** (galeria ao vivo com "Ver no Claudinho"), **Guarda-roupa**, **Aniversários** (adicionar, editar, remover),
  **Conquistas** (as 38) e **Ajustes**.
- [x] **Desenho completo:** 5 danças (5 cliques rápidos no Claudinho do painel), 7 fantasias, 8 acessórios, café, almoço, raio do carregador, facepalm, chuva, tristeza e suor.
- [x] **Personalidade:** danças em datas especiais, surpresas, cochilo, café e almoço, bateria, facepalm quando um comando falha, humor de bichinho, clima (Open-Meteo), "Sem limite de uso" com o tempo até voltar, comemoração de conquistas e de nível.
- [x] **Estatísticas** a partir dos transcripts do Claude Code (`~/.claude/projects`), como na versão Mac.

Dados da versão Windows/Linux: `~/.claude/claudebar/claudinho-dados.json` (ajustes, guarda-roupa, conquistas).

- [x] **Duplo clique** no Claudinho do painel ou da tirinha: traz para a frente a janela da sessão (terminal, VS Code, app do Claude), mesmo minimizada. No Windows usa a API do sistema; no Linux, o `wmctrl` ou o `xdotool` (só X11; no Wayland o sistema não deixa um app trazer outro para a frente).
- [x] **Dançar no ritmo da música:** no Windows, o controle de mídia do sistema (Spotify, navegador, app Música…); no Linux, o `playerctl`.
- [x] **Prévia da resposta** no "Feito!": a primeira frase da última resposta do Claude.
- [x] **Português e inglês:** Ajustes ▸ Idioma (Automático segue o idioma do sistema). As datas especiais dependem da região do sistema (Brasil, EUA ou outra).

## Ainda falta

- [ ] Instaladores prontos para baixar (sem precisar compilar)
- [ ] Testar de verdade no Windows e no Linux

### Conferir, no Mac, se compila para Windows

```bash
brew install rustup
rustup toolchain install stable --profile minimal --target x86_64-pc-windows-msvc
tools/check-windows.sh
```

## Para quem vai testar

**Jeito mais fácil: peça ao Claude.** Abra o Claude Code na pasta do repositório e peça, por exemplo:

> *"Monta e instala o Claudinho da pasta windows-linux pra mim."*

O Claude lê o [`CLAUDE.md`](CLAUDE.md) desta pasta, que tem o passo a passo completo para Windows e Linux: pré-requisitos, compilação, instalação, conexão com o Claude Code e o que conferir.

**Na mão:**

1. Instale o [Rust](https://rustup.rs) e o [Node.js](https://nodejs.org) (no Linux, também as [dependências do Tauri](https://tauri.app/start/prerequisites/#linux); no Windows, o [Build Tools do Visual Studio](https://tauri.app/start/prerequisites/#windows) com "Desenvolvimento para desktop com C++").
2. Monte o instalador:
   ```bash
   cd windows-linux
   npm install
   npx tauri build
   ```
   Ele fica em `src-tauri/target/release/bundle/`:
   - **Windows:** `nsis/Claudinho_*_x64-setup.exe` ou `msi/*.msi`. Como o app não é assinado, o Windows pode avisar: clique em **Mais informações ▸ Executar assim mesmo**.
   - **Linux:** `deb/*.deb` (`sudo apt install ./Claudinho_*.deb`) ou `appimage/*.AppImage` (`chmod +x` e rode).
3. Abra o Claudinho. Ele aparece na **bandeja do sistema**.
4. No menu da bandeja (botão direito), clique em **Conectar ao Claude Code**.
5. Use o Claude Code normalmente e veja o Claudinho reagir. Teste também um pedido de permissão (Permitir / Negar) e a tirinha flutuante.

O que vale anotar: o ícone aparece e anima? O painel abre no lugar certo? O Permitir / Negar funciona? O consumo de CPU fica baixo?

## Desenvolvimento

Requisitos: [Rust](https://rustup.rs) e [Node.js](https://nodejs.org).
No Linux, também as [dependências do Tauri](https://tauri.app/start/prerequisites/#linux) (WebKitGTK etc.) e o OpenSSL (`libssl-dev`).
Opcionais no Linux: `wmctrl` ou `xdotool` (duplo clique) e `playerctl` (música).

```bash
cd windows-linux
npm install
npx tauri build --debug --no-bundle          # compila em src-tauri/target/debug/claudinho
./src-tauri/target/debug/claudinho install   # registra os hooks no Claude Code
./src-tauri/target/debug/claudinho           # abre o Claudinho
```

Instalador final: `npx tauri build`.

### Linux: ícone da bandeja

No **GNOME** (Ubuntu padrão), os ícones de bandeja só aparecem com a extensão
[AppIndicator](https://extensions.gnome.org/extension/615/appindicator-support/) (o Ubuntu já vem com ela). No KDE funciona direto.

### Redesenhar os quadros da bandeja

Os quadros do ícone animado são feitos pelo mesmo `src/mascot.js`. Se mudar o desenho, gere de novo:

```bash
python3 tools/save-frames.py 5180      # e abra http://localhost:5180/tools/tray-frames.html
```

## Estrutura

```
src/                  interface
  mascot.js           o Claudinho em canvas (porte do Mascot.swift)
  app.js              liga as telas ao núcleo (status, Permitir / Negar, 📍)
  panel.html          painel da bandeja
  app.html            janela do app (app-window.js, app-window.css, app-catalog.js)
  app-mock.js         dados de mentira para abrir app.html num navegador (app.html?lang=en para inglês)
  i18n.js             português ou inglês: L("Pronto", "Ready")
  strip.html          tirinha flutuante
  style.css
src-tauri/
  src/main.rs         app: bandeja, janelas, pulso de status
  src/hook.rs         hook do Claude Code
  src/status.rs       decide o que o Claudinho mostra
  src/install.rs      instala / remove os hooks
  src/paths.rs        ~/.claude/claudebar e utilitários
  src/lang.rs         idioma (pt/en) e região do sistema
  src/stats.rs        estatísticas dos transcripts
  src/achievements.rs as 38 conquistas
  src/pet.rs          XP, níveis, humor e guarda-roupa
  src/holidays.rs     datas comemorativas e aniversários
  src/weather.rs      clima (Open-Meteo)
  src/limit.rs        "Sem limite de uso" e "Volta em …"
  src/personality.rs  danças, surpresas, café, bateria, facepalm…
  src/settings.rs     ajustes e dados guardados
  src/focus.rs        duplo clique: achar e trazer a janela da sessão
  src/music.rs        o que está tocando (Windows / Linux)
  src/reply.rs        prévia da resposta no "Feito!"
  src/tray.rs         Claudinho animado no ícone da bandeja
  tray/               quadros da animação (PNG) e frames.json
  tauri.conf.json     janelas, ícones, pacote
tools/                gerador dos quadros da bandeja e check-windows.sh
```

## Licença

[MIT](../LICENSE). Baseado no [touchbar-claude](https://github.com/nokzon/touchbar-claude), de nokzon (Janelle Tan). Não afiliado à Anthropic; "Claude" e "Claude Code" são marcas da Anthropic.
