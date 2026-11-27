<p align="center">
  <img src="macos/Resources/AppIcon-light.png" width="160" alt="Ícone do Claudinho">
</p>

<h1 align="center">Claudinho</h1>

<p align="center">
  Um bonequinho do Claude que mora na barra de menus e mostra, ao vivo, o que o Claude Code está fazendo.<br>
  Em MacBooks com Touch Bar, ele também pode ocupar a Touch Bar.
</p>

| Versão | Pasta | Estado |
|---|---|---|
| **macOS** (barra de menus + Touch Bar como recurso) | [`macos/`](macos) | completa |
| **Windows e Linux** (bandeja do sistema) | [`windows-linux/`](windows-linux) | pronta para testar |

---

## Sumário

- [O que é](#o-que-é)
- [Funcionalidades](#funcionalidades)
- [Requisitos](#requisitos)
- [Instalação](#instalação)
- [Primeira execução e permissões](#primeira-execução-e-permissões)
- [Como usar](#como-usar)
- [O app (janela)](#o-app-janela)
- [Ajustes](#ajustes)
- [Aniversários](#aniversários)
- [Datas comemorativas](#datas-comemorativas)
- [Conquistas, níveis e XP](#conquistas-níveis-e-xp)
- [Como funciona por dentro](#como-funciona-por-dentro)
- [Estrutura do projeto](#estrutura-do-projeto)
- [Desenvolvimento](#desenvolvimento)
- [Desinstalar](#desinstalar)
- [Problemas comuns](#problemas-comuns)
- [Privacidade](#privacidade)
- [Créditos](#créditos)

## O que é

O **Claudinho** é um mascote em pixel art que reage ao Claude Code em tempo real: martela tijolinhos enquanto o Claude trabalha, dá de ombros quando precisa da sua permissão, comemora com confete quando termina, cochila quando fica parado e até dança no ritmo da sua música.

Ele aparece:

- **na barra de menus**, animado, com um painel translúcido ao clicar (com Permitir / Negar);
- **numa tirinha flutuante** opcional, por cima das janelas;
- **numa janela própria**, com estatísticas, conquistas, guarda-roupa, aniversários e ajustes;
- **na Touch Bar** (recurso para MacBooks que têm), ocupando a barra toda, com brilho, mídia e volume ao lado.

Tudo em português do Brasil.

## Funcionalidades

### Na Touch Bar (recurso para MacBooks com Touch Bar)

Liga e desliga em **Ajustes ▸ Touch Bar ▸ Mostrar na Touch Bar**.

| | |
|---|---|
| **Status ao vivo** | Pronto, Trabalhando (com palavrinhas como *Matutando*, *Claudeando*…), Precisa de você, Feito! |
| **O que está rodando** | Mostra o comando (`$ npm test`), o arquivo (`Editando main.swift`), a busca, o site… |
| **Prévia da resposta** | No "Feito!", a primeira frase da última resposta do Claude |
| **Permitir / Negar / Ver** | Responda pedidos de permissão direto na Touch Bar |
| **Controles do sistema** | Brilho, mídia (⏮ ⏯ ⏭) e volume (🔇 🔉 🔊), com repetição ao segurar e o aviso nativo do macOS na tela |
| **Botões dinâmicos** | Os botões encolhem ou crescem para o texto do Claudinho caber sempre inteiro |
| **Um Claudinho por sessão** | Com 2+ sessões abertas, cada uma ganha um bonequinho; toque para ir até ela |
| **Barrinha de uso** | Linha fina com o uso do limite de 5 horas do plano |
| **Detalhes** | Segure o Claudinho: modelo, contexto, uso do plano e sessão |

### Personalidade

- **5 danças** (Balanço, Robô, Polichinelo, Moonwalk, Disco): toque 5 vezes rápido no Claudinho; toque de novo durante a dança para trocar.
- **Surpresas**: de vez em quando, parado, ele apronta alguma coisa.
- **Cochilo** com "zzz" depois de um tempo parado.
- **Café e almoço**: lembretes às 10h, 12h e 15h.
- **Bateria**: sua frio com bateria baixa e "come um raio" quando você liga o carregador.
- **Facepalm** quando um comando falha.
- **Humor de bichinho (Tamagotchi)**: seus prompts alimentam o Claudinho; sem eles por um dia, ele fica com saudade.
- **Clima**: guarda-chuva na chuva, óculos escuros no sol forte, cachecol no frio.
- **Música**: dança no ritmo do Spotify ou do app Música e mostra o nome da música.
- **Fantasias em datas especiais**: gorro de Natal, chapéu de palha no São João, máscara no Carnaval…

### Barra de menus e monitor externo

- **Claudinho animado** na barra de menus, com o status escrito ao lado quando a Touch Bar não está à vista.
- **Clique**: painel translúcido com o Claudinho e o status (+ Permitir/Negar quando houver pedido).
- **📌 Fixar**: o painel fica sempre aberto e pode ser arrastado para qualquer lugar.
- **Duplo clique no Claudinho**: abre o app da sessão (mesmo se estiver minimizado).
- **Tirinha flutuante** opcional por cima das janelas.
- **Automático**: detecta Mac fechado (tela interna desligada) ou Mac sem Touch Bar.

### No app

- **Início**: nível e XP, streak 🔥, humor e energia, prompts, comandos, horas que o Claude trabalhou, calendário de uso dos últimos 12 meses, resumo da semana, próxima data especial e botão de compartilhar uma imagem do seu progresso.
- **Animações**: todas as animações rodando ao vivo, com botão "Ver na Touch Bar".
- **Guarda-roupa**: boné, gorro de lã, fone, florzinha, óculos escuros, óculos de nerd, cachecol e gravata-borboleta, desbloqueados por nível e conquistas.
- **Aniversários**: adicionar, editar e remover.
- **Conquistas**: 38 conquistas, com data de desbloqueio.
- **Ajustes**: liga e desliga cada comportamento.

## Requisitos

- macOS com **Swift** instalado (Xcode ou Command Line Tools: `xcode-select --install`).
- **Claude Code** (CLI, app do Claude, extensões de IDE: os hooks funcionam em todos).
- A Touch Bar é opcional: sem ela, o Claudinho fica na barra de menus (e na tirinha, se quiser).
- `python3` (vem com o macOS / Command Line Tools), usado pelo instalador para editar o `settings.json`.

## Instalação

```bash
git clone https://github.com/<seu-usuario>/menubar-claudinho.git
cd menubar-claudinho/macos
./install.sh
```

O instalador:

1. compila o app e instala em `~/Applications/Claudinho.app` (aparece no Spotlight, no Raycast e no Launchpad);
2. copia os hooks para `~/.claude/claudebar/`;
3. registra os hooks e a linha de status no `~/.claude/settings.json` (faz backup em `settings.json.claudebar-backup`);
4. abre o app.

Para ele abrir sozinho sempre que você fizer login:

```bash
./install.sh --login
```

> Depois de instalado, o app não depende mais da pasta do projeto. Para atualizar, rode `./install.sh` de novo.

### Configuração recomendada da Touch Bar (só se for usar a Touch Bar)

Para o Claudinho ficar sempre visível na Touch Bar (sem precisar segurar `fn`):

**Ajustes do Sistema ▸ Teclado ▸ Configurações da Touch Bar…**

- **A Touch Bar mostra:** Controles do App
- **Mostrar Control Strip:** desligado
- **Pressione e segure fn para:** Mostrar Control Strip expandido

Ou pelo Terminal:

```bash
defaults write com.apple.touchbar.agent PresentationModeGlobal -string app
defaults write com.apple.touchbar.agent PresentationModeFnModes -dict app fullControlStrip
killall ControlStrip
```

## Primeira execução e permissões

| Permissão | Para quê | Quando aparece |
|---|---|---|
| **Acessibilidade** | Brilho e volume com o aviso nativo do macOS; trazer de volta janelas minimizadas | Ao abrir o app |
| **Automação (Spotify / Música)** | Saber qual música está tocando | Na primeira vez que algo tocar |

Ligue em **Ajustes do Sistema ▸ Privacidade e Segurança**.

### Assinatura fixa (recomendado)

O macOS amarra as permissões à assinatura do app. Com assinatura provisória (*ad-hoc*), **cada recompilação faz o macOS "esquecer" as permissões**. Para evitar isso, crie um certificado local de assinatura uma única vez:

```bash
cat > /tmp/tbc-cert.cnf <<'EOF'
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = Touchbar Claude Local
[ ext ]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF
cd /tmp
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -keyout tbc-key.pem -out tbc-cert.pem -days 3650 -config tbc-cert.cnf
PASS=$(/usr/bin/openssl rand -hex 12)
/usr/bin/openssl pkcs12 -export -inkey tbc-key.pem -in tbc-cert.pem -name "Touchbar Claude Local" -out tbc.p12 -passout pass:$PASS
security import tbc.p12 -k ~/Library/Keychains/login.keychain-db -P "$PASS" -T /usr/bin/codesign
rm -f tbc-key.pem tbc.p12 tbc-cert.pem tbc-cert.cnf
```

O `build.sh` usa esse certificado automaticamente quando ele existe (e cai para *ad-hoc* quando não existe). O certificado fica só no seu Mac.

## Como usar

| Gesto | Onde | O que faz |
|---|---|---|
| Toque | Claudinho na Touch Bar | Vai até a sessão do Claude |
| Segurar | Claudinho na Touch Bar | Mostra modelo, contexto, uso do plano e sessão |
| 5 toques rápidos | Claudinho na Touch Bar | Dança 🕺 (toque de novo para trocar a dança) |
| Toque | Bonequinho de uma sessão | Vai até aquela sessão |
| Clique | Claudinho da barra de menus | Abre/fecha o painel |
| Botão direito | Claudinho da barra de menus | Menu (abrir o app, prévias, sair…) |
| Duplo clique | Claudinho no painel / tirinha | Abre o app da sessão (mesmo minimizado) |
| 📌 | Canto do painel (aparece com o mouse perto) | Fixa o painel; fixado, dá para arrastar |
| ⌘O | Menu | Abre a janela do app |

## O app (janela)

Abra pelo menu do Claudinho (**Abrir Claudinho…**, `⌘O`) ou abrindo o app de novo (Spotlight, Finder). Enquanto a janela está aberta, o app aparece no Dock com o ícone que segue o tema (claro/escuro).

Seções: **Início**, **Animações**, **Guarda-roupa**, **Aniversários**, **Conquistas** e **Ajustes**.

## Ajustes

- **Barra de menus**: permitir/negar pelo Claudinho, status escrito na barra de menus e tirinha flutuante (Automático / Sempre / Nunca).
- **Touch Bar** (só aparece em Macs com Touch Bar): mostrar na Touch Bar, manter na Touch Bar, um Claudinho por sessão, barrinha de uso do plano.
- **Personalidade**: dançar sozinho em datas especiais, café e almoço, cochilo, bateria, facepalm, surpresas, humor de bichinho, ritmo da música.
- **Clima**: liga/desliga e a cidade (escreva "Cidade" ou "Cidade, Estado").

## Aniversários

Ficam em `~/.claude/claudebar/aniversarios.txt` (fora do repositório). Edite pelo app (seção **Aniversários**) ou direto no arquivo:

```text
# DD/MM Nome, parentesco      (parentesco opcional)
# DD/MM/AAAA Nome              (com o ano, mostra a idade)
# "eu" como nome = o seu aniversário
15/08 Carlos, primo
03/04/1990 Fernanda
09/03 eu
```

No dia, o Claudinho põe chapéu de festa e dança de vez em quando com a mensagem.

## Datas comemorativas

São 45+ datas por ano, incluindo feriados nacionais, Carnaval, Páscoa e Corpus Christi (calculados para cada ano), Dia das Mães e dos Pais, Festa Junina, Dia das Crianças, Halloween, Natal e datas nerd (May the 4th, Dia do Programador, Dia do Sysadmin, Dia do Gamer, aniversário do Claude…). Algumas têm fantasia.

Veja todas em [`macos/Sources/Holidays.swift`](macos/Sources/Holidays.swift).

## Conquistas, níveis e XP

- **XP** = prompts × 10 + comandos × 2 + dias de uso × 25 + conquistas × 50.
- **Nível** *n* começa em 100·(*n*−1)² XP (Novato → Aprendiz → Parceiro → Veterano → Mestre → Lenda).
- **38 conquistas** de volume, sequência de dias, intensidade, nível, projetos, datas especiais e do próprio Claudinho.

As estatísticas vêm dos históricos do Claude Code em `~/.claude/projects` (então contam desde o seu primeiro uso).

## Como funciona por dentro

```
Claude Code ──hooks──▶ ~/.claude/claudebar/  ◀──lê── Claudinho.app
                        sessions/   estado de cada sessão
                        activity/   comando/arquivo em uso
                        errors/     último comando que falhou
                        requests/   pedidos de permissão (e answers/)
                        meta/       transcript, pasta e app de cada sessão
                        status/     dados da linha de status (uso do plano)
```

- **Hooks** (`macos/hooks/claudebar-hook.sh`): `SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PermissionRequest`, `Notification`, `Stop`, `SessionEnd`. Ficam em silêncio no stdout, exceto a resposta do `PermissionRequest` quando você toca em Permitir/Negar.
- **Permitir/Negar**: o hook espera até 25 s por um toque na Touch Bar (ou no painel). Sem resposta, ou ao tocar em "Ver", segue o pedido normal do Claude.
- **Linha de status** (`macos/hooks/claudebar-statusline.sh`): guarda os dados de uso do plano e não imprime nada.
- **Touch Bar**: usa a API privada `DFRFoundation` (a mesma de apps como o Pock) para ocupar a barra toda.
- **Brilho, volume e mídia**: teclas do sistema simuladas (com Acessibilidade) ou APIs privadas (`DisplayServices`, `CoreAudio`, `MediaRemote`) como alternativa.
- **Desenho**: o Claudinho é feito só de retângulos, desenhado a cada quadro (`macos/Sources/Mascot.swift`).
- **Sem limite de uso**: o hook `StopFailure` (erro `rate_limit`) avisa o app, que mostra "Sem limite de uso" e quanto falta para voltar.

## Estrutura do projeto

```
macos/                  versão Mac
Sources/
  main.swift        modelo de status, Touch Bar, app delegate, menu
  Mascot.swift      desenho e animações do Claudinho
  Controls.swift    brilho, mídia, volume e botões Permitir/Negar
  Details.swift     leitura do transcript e tela de detalhes
  Holidays.swift    datas comemorativas e aniversários
  Stats.swift       estatísticas e conquistas
  Pet.swift         XP, níveis, humor e guarda-roupa
  World.swift       clima (Open-Meteo) e música (Spotify/Música)
  Extras.swift      ajustes, bateria, erros
  MenuBar.swift     barra de menus, painel e tirinha flutuante
  AppWindow.swift   janela do app (SwiftUI)
  Animations.swift  vitrine de animações
hooks/              hooks do Claude Code
Resources/          ícones (claro e escuro)
build.sh            compila e assina o app
install.sh          instala / desinstala
windows-linux/          versão Windows e Linux (Tauri) — veja o README dela
```

## Desenvolvimento

```bash
cd macos
./build.sh             # só compila, em build/Claudinho.app
./install.sh           # compila, copia para ~/Applications e reabre
```

Depois de mudar os hooks, copie-os de novo:

```bash
cp hooks/*.sh ~/.claude/claudebar/
```

Prévias sem esperar o momento certo: menu do Claudinho ▸ **Prévia da animação**, ou a seção **Animações** do app.

## Desinstalar

```bash
cd macos && ./install.sh --uninstall
```

Remove os hooks do `settings.json`, o item de login, o app em `~/Applications` e os arquivos em `~/.claude/claudebar/`. A sua lista de aniversários é guardada em `~/.claude/aniversarios-touchbar-claude.txt`.

Para voltar a Touch Bar ao Control Strip expandido:

```bash
defaults write com.apple.touchbar.agent PresentationModeGlobal -string fullControlStrip
killall ControlStrip
```

## Problemas comuns

| Problema | Solução |
|---|---|
| O Claudinho só aparece segurando `fn` | Mude a Touch Bar para "Controles do App" (veja [Configuração recomendada](#configuração-recomendada-da-touch-bar)). |
| Brilho/volume com o aviso antigo ou sem repetir ao segurar | Falta a permissão de Acessibilidade, ou ela caiu numa recompilação: use a [assinatura fixa](#assinatura-fixa-recomendado) e religue a permissão. |
| A música não aparece | Permita o Claudinho em Privacidade e Segurança ▸ Automação ▸ Spotify/Música. |
| O clima não aparece | Ajustes ▸ Clima: escreva a cidade e clique em Salvar; a linha abaixo mostra o resultado. |
| Os botões da Touch Bar sumiram | Aconteceu uma falta de espaço; reinicie o app. |
| Permitir/Negar não aparece | Confira se o hook `PermissionRequest` está no `~/.claude/settings.json` (rode `macos/install.sh` de novo). |

## Privacidade

- Tudo fica **no seu Mac**, em `~/.claude/claudebar/` e nas preferências do app.
- A única coisa enviada para a internet é o **nome da cidade** (e as coordenadas dela) para o [Open-Meteo](https://open-meteo.com), e só se você configurar o clima.
- Os comandos que o Claude roda aparecem no painel e na Touch Bar: lembre disso ao compartilhar a tela.

## Windows e Linux

Em [`windows-linux/`](windows-linux), com [Tauri](https://tauri.app): Claudinho animado na bandeja do sistema, painel e tirinha com Permitir / Negar, a janela do app (estatísticas, conquistas, guarda-roupa, aniversários, ajustes) e a personalidade toda. Ainda precisa ser testada nesses sistemas.

Para instalar, abra o Claude Code no repositório e peça *"monta e instala o Claudinho da pasta windows-linux"*: o [`windows-linux/CLAUDE.md`](windows-linux/CLAUDE.md) tem o passo a passo. Veja também o [README de lá](windows-linux/README.md).

## Créditos

Baseado no [touchbar-claude](https://github.com/nokzon/touchbar-claude), de nokzon, que criou o mascote original na Touch Bar. O Claudinho adiciona a barra de menus, o app, os controles do sistema, a personalidade, as estatísticas, a versão Windows/Linux e a tradução para o português.
