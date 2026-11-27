# Claudinho — Windows e Linux (em construção)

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

## Próximas etapas

- [ ] Duplo clique para abrir a janela da sessão do Claude
- [ ] Janela do app: estatísticas, conquistas, níveis, guarda-roupa, aniversários e ajustes
- [ ] Personalidade: danças, surpresas, clima, datas comemorativas, humor, fantasias
- [ ] Instaladores prontos para baixar (sem precisar compilar)

## Para quem vai testar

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
No Linux, também as [dependências do Tauri](https://tauri.app/start/prerequisites/#linux) (WebKitGTK etc.).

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
  strip.html          tirinha flutuante
  style.css
src-tauri/
  src/main.rs         app: bandeja, janelas, pulso de status
  src/hook.rs         hook do Claude Code
  src/status.rs       decide o que o Claudinho mostra
  src/install.rs      instala / remove os hooks
  src/paths.rs        ~/.claude/claudebar e utilitários
  src/tray.rs         Claudinho animado no ícone da bandeja
  tray/               quadros da animação (PNG) e frames.json
  tauri.conf.json     janelas, ícones, pacote
tools/                gerador dos quadros da bandeja
```
