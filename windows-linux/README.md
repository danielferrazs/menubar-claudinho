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

### Ainda não testado

Só foi compilado e aberto num Mac. **Falta testar de verdade no Windows e no Linux.**

## Próximas etapas

- [ ] Claudinho **animado** no ícone da bandeja (hoje o ícone é fixo e o status vai na dica do mouse)
- [ ] Duplo clique para abrir a janela da sessão do Claude
- [ ] Janela do app: estatísticas, conquistas, níveis, guarda-roupa, aniversários e ajustes
- [ ] Personalidade: danças, surpresas, clima, datas comemorativas, humor, fantasias
- [ ] Iniciar junto com o sistema
- [ ] Instaladores (`.msi` / `.exe` no Windows, `.deb` / `.AppImage` no Linux) e GitHub Actions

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
  tauri.conf.json     janelas, ícones, pacote
```
