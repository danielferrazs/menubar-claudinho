<p align="center">
  <img src="macos/Resources/AppIcon-light.png" width="140" alt="Ícone do Claudinho">
</p>

<h1 align="center">Claudinho</h1>

<p align="center">
  Um Claude de pixel que mora na barra de menus e mostra, ao vivo, o que o Claude Code está fazendo.<br>
  Nos MacBooks com Touch Bar, ele também pode ocupar a Touch Bar.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licen%C3%A7a-MIT-D97757" alt="Licença MIT"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-1F1C1A" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Windows%20e%20Linux-beta-6B645C" alt="Windows e Linux: beta">
  <br>
  <a href="README.md">English</a> · <b>Português</b>
</p>

<p align="center">
  <img src="docs/images/claudinho-pt.gif" width="640" alt="Claudinho passando pelos estados: Pronto, Pensando, Permitir?, Feito!">
</p>

> **Projeto de fã, não oficial.** O Claudinho não é feito, afiliado nem endossado pela Anthropic.
> "Claude" e "Claude Code" são marcas da Anthropic.

| Versão | Pasta | Situação |
|---|---|---|
| **macOS** (barra de menus, Touch Bar como extra) | [`macos/`](macos) | estável |
| **Windows e Linux** (bandeja do sistema) | [`windows-linux/`](windows-linux) | beta, precisa de testes |

---

## Índice

- [O que é](#o-que-é)
- [Funcionalidades](#funcionalidades)
- [Telas](#telas)
- [Instalação](#instalação)
- [Primeira vez e permissões](#primeira-vez-e-permissões)
- [O que o instalador muda](#o-que-o-instalador-muda)
- [Como usar](#como-usar)
- [Ajustes e idioma](#ajustes-e-idioma)
- [Aniversários](#aniversários)
- [Datas especiais](#datas-especiais)
- [Conquistas, níveis e XP](#conquistas-níveis-e-xp)
- [Como funciona](#como-funciona)
- [Estrutura do projeto](#estrutura-do-projeto)
- [Desenvolvimento](#desenvolvimento)
- [Desinstalar](#desinstalar)
- [Problemas comuns](#problemas-comuns)
- [Privacidade](#privacidade)
- [Windows e Linux](#windows-e-linux)
- [Créditos e licença](#créditos-e-licença)

## O que é

O **Claudinho** é um mascote em pixel art que reage ao Claude Code em tempo real. Martela tijolinhos enquanto o Claude trabalha, dá de ombros quando precisa da sua permissão e comemora com confete quando termina. Também cochila quando está tudo parado e até dança com a sua música.

Ele aparece:

- **na barra de menus**, animado, com um painel translúcido ao clicar (com Permitir / Negar);
- **numa tirinha flutuante** opcional, por cima das janelas;
- **numa janela própria**, com estatísticas, conquistas, guarda-roupa, aniversários e ajustes;
- **na Touch Bar** (nos MacBooks que têm), ocupando a barra toda, com brilho, mídia e volume ao lado.

Ele fala **português e inglês**, seguindo o idioma do sistema (ou o que você escolher).

## Funcionalidades

### Barra de menus e telas externas

- **Claudinho animado** na barra de menus, com o status escrito ao lado quando a Touch Bar não está à vista.
- **Clique**: painel translúcido com o Claudinho e o status (+ Permitir / Negar quando o Claude pede).
- **📌 Fixar**: o painel fica aberto e pode ser arrastado para qualquer lugar.
- **Dois cliques no Claudinho**: traz o app da sessão (mesmo minimizado).
- **Tirinha flutuante**, opcional, por cima das janelas.
- **Automático**: percebe quando o Mac está fechado (tela interna desligada) ou não tem Touch Bar.

### Na Touch Bar (MacBooks com Touch Bar)

Liga e desliga em **Ajustes ▸ Touch Bar ▸ Mostrar na Touch Bar**.

<p><img src="docs/images/touchbar-working-pt.png" alt="Touch Bar: Claudinho trabalhando, com o comando em execução e os botões de brilho, mídia e volume"></p>
<p><img src="docs/images/touchbar-ask-pt.png" alt="Touch Bar: pedido de permissão com Permitir, Negar e Ver"></p>

| | |
|---|---|
| **Status ao vivo** | Pronto, Trabalhando (com palavras como *Pensando*, *Claudeando*…), Precisa de você, Feito! |
| **O que está rodando** | Mostra o comando (`$ npm test`), o arquivo (`Editando main.swift`), a busca, o site… |
| **Prévia da resposta** | No "Feito!", a primeira frase da última resposta do Claude |
| **Permitir / Negar / Ver** | Responda pedidos de permissão direto na Touch Bar |
| **Controles do sistema** | Brilho, mídia (⏮ ⏯ ⏭) e volume (🔇 🔉 🔊), com repetição ao segurar e o indicador nativo do macOS |
| **Botões dinâmicos** | Os botões encolhem ou crescem para o texto do Claudinho sempre caber |
| **Um Claudinho por sessão** | Com 2+ sessões em ação, cada uma ganha seu bonequinho; toque num para ir até ela |
| **Barra de uso** | Uma linha fina com o uso do limite de 5 horas do seu plano |
| **Detalhes** | Toque no Claudinho: modelo, contexto, uso do plano e sessão (toque de novo para voltar) |

### Personalidade

- **5 danças** (Balanço, Robô, Polichinelo, Moonwalk, Disco): toque 5 vezes rápido no Claudinho; toque de novo durante a dança para trocar.
- **Surpresas**: de vez em quando, parado, ele apronta alguma.
- **Cochilos** com "zzz" depois de um tempo sem atividade.
- Lembretes de **café e almoço** às 10h, 12h e 15h.
- **Bateria**: sua frio com bateria baixa e "come um raio" quando você liga o carregador.
- **Facepalm** quando um comando falha.
- **Humor de bichinho (Tamagotchi)**: seus prompts alimentam o Claudinho; um dia sem eles e ele sente sua falta.
- **Clima**: guarda-chuva na chuva, óculos escuros no sol forte, cachecol no frio.
- **Música**: dança com o Spotify ou o Apple Music e mostra o nome da música.
- **Fantasias em datas especiais**: gorro de Papai Noel no Natal, chapéu de bruxa no Halloween, chapéu de festa em aniversários…

### Na janela do app

- **Início**: nível e XP, sequência 🔥, humor e energia, prompts, comandos, horas que o Claude trabalhou, calendário de uso de 12 meses, sua semana, a próxima data especial e um botão para compartilhar uma imagem do seu progresso.
- **Animações**: todas as animações rodando ao vivo, com o botão "Ver no Claudinho".
- **Guarda-roupa**: boné, gorro, fone, florzinha, óculos escuros, óculos de nerd, cachecol e gravata-borboleta, liberados por níveis e conquistas.
- **Aniversários**: adicionar, editar e remover.
- **Conquistas**: 38 conquistas, com a data em que você liberou cada uma.
- **Ajustes**: idioma e um liga/desliga para cada comportamento.

## Telas

Dados de exemplo (não é uma conta real):

| | |
|---|---|
| <img src="docs/images/window-home-pt.png" alt="Início: nível, estatísticas, calendário de uso de 12 meses"> | <img src="docs/images/window-achievements-pt.png" alt="Conquistas"> |
| <img src="docs/images/window-wardrobe-pt.png" alt="Guarda-roupa"> | <img src="docs/images/window-animations-pt.png" alt="Galeria de animações"> |

## Instalação

Requisitos: **macOS 13 (Ventura) ou mais novo**, Apple silicon ou Intel, e o **Claude Code** (a CLI, o app Claude para desktop ou as extensões de IDE: os hooks funcionam em todos). A Touch Bar é opcional.

### Download (mais fácil)

1. Baixe o `Claudinho-<versão>-macOS.zip` da [última versão](https://github.com/danielferrazs/menubar-claudinho/releases/latest) e descompacte.
2. Abra o Terminal na pasta descompactada e rode:

   ```bash
   ./install.sh
   ```

   (Para abrir ao ligar o Mac, ative **Abrir ao iniciar** nos Ajustes do app.)

3. O Claudinho não é notarizado pela Apple (isso exige uma conta de desenvolvedor paga), então na primeira vez o macOS pode dizer que não consegue verificar o desenvolvedor. Abra **Ajustes do Sistema ▸ Privacidade e Segurança**, role até o fim e clique em **Abrir Mesmo Assim**.

### Pelo código-fonte

Precisa do Swift (Xcode ou as Command Line Tools: `xcode-select --install`).

```bash
git clone https://github.com/danielferrazs/menubar-claudinho.git
cd menubar-claudinho/macos
./install.sh
```

> Depois de instalado, o app não precisa mais da pasta baixada. Para atualizar, rode `./install.sh` de novo a partir de uma versão mais nova.

### Configuração recomendada da Touch Bar (só se for usar a Touch Bar)

Para o Claudinho ficar sempre visível na Touch Bar (sem segurar `fn`):

**Ajustes do Sistema ▸ Teclado ▸ Ajustes da Touch Bar…**

- **A Touch Bar mostra:** Controles do App
- **Mostrar Control Strip:** desligado
- **Pressionar e manter fn para:** Mostrar Control Strip Expandida

Ou no Terminal:

```bash
defaults write com.apple.touchbar.agent PresentationModeGlobal -string app
defaults write com.apple.touchbar.agent PresentationModeFnModes -dict app fullControlStrip
killall ControlStrip
```

## Primeira vez e permissões

| Permissão | Para quê | Quando é pedida |
|---|---|---|
| **Acessibilidade** | Brilho e volume com o indicador nativo do macOS; trazer de volta janelas minimizadas | Ao abrir o app |
| **Automação (Spotify / Música)** | Saber qual música está tocando | Na primeira vez que algo toca |

Ligue em **Ajustes do Sistema ▸ Privacidade e Segurança**. As duas são opcionais: sem elas, o Claudinho continua mostrando o status do Claude Code.

### Assinatura fixa (se você compila pelo código)

O macOS amarra as permissões à assinatura do app. Com uma assinatura temporária (*ad-hoc*), **cada recompilação faz o macOS "esquecer" as permissões**. Para evitar isso, crie uma vez um certificado de assinatura local:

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

O `build.sh` usa esse certificado sozinho quando ele existe (e volta para o *ad-hoc* quando não existe). O certificado fica só no seu Mac.

## O que o instalador muda

Antes de rodar, aqui está tudo o que o `install.sh` mexe:

1. Copia o app para `~/Applications/Claudinho.app` (para o Spotlight, o Raycast e o Launchpad acharem).
2. Copia dois scripts pequenos (os hooks) para `~/.claude/claudebar/`.
3. Adiciona esses hooks, e uma status line se você não tiver uma, ao `~/.claude/settings.json`, depois de salvar um backup em `settings.json.claudebar-backup`. Seus outros ajustes ficam intactos.
4. Para abrir o Claudinho ao ligar o Mac, ative **Abrir ao iniciar** nos Ajustes do app.

Os hooks só escrevem pequenos arquivos de status. Não imprimem nada, a não ser a resposta a um pedido de permissão quando você toca em **Permitir** ou **Negar**. Se você não responder em 25 segundos, ou tocar em **Ver**, o Claude Code pergunta como de costume. `./install.sh --uninstall` desfaz tudo.

## Como usar

| Gesto | Onde | O que faz |
|---|---|---|
| Clique | Claudinho da barra de menus | Abre / fecha o painel |
| Clique direito | Claudinho da barra de menus | Menu (abrir o app, prévias, sair…) |
| Dois cliques | Claudinho no painel / tirinha | Traz o app da sessão (mesmo minimizado) |
| 📌 | Canto do painel (aparece com o ponteiro perto) | Fixa o painel; fixado, dá para arrastar |
| Toque | Claudinho na Touch Bar | Alterna entre o Claudinho e os detalhes (modelo, contexto, uso do plano e sessão) |
| Dois toques | Claudinho na Touch Bar | Vai para a sessão do Claude |
| 5 toques rápidos | Claudinho (Touch Bar ou painel) | Dança 🕺 (toque de novo para trocar) |
| Toque | Bonequinho de uma sessão | Vai para essa sessão |
| ⌘O | Menu | Abre a janela do app |

## Ajustes e idioma

- **Idioma**: Automático (segue o macOS), Português ou English. Troca na hora.
- **Barra de menus**: permitir/negar pelo Claudinho, texto do status na barra de menus e tirinha flutuante (Automático / Sempre / Nunca).
- **Touch Bar** (só em Macs com Touch Bar): mostrar na Touch Bar, manter na Touch Bar, um Claudinho por sessão, barra de uso do plano.
- **Personalidade**: dançar em datas especiais, café e almoço, cochilos, bateria, facepalm, surpresas, humor de bichinho, dançar com a música.
- **Clima**: liga/desliga e sua cidade ("Cidade" ou "Cidade, Estado").

## Aniversários

Ficam em `~/.claude/claudebar/aniversarios.txt`, só no seu Mac. Edite no app (**Aniversários**) ou direto no arquivo:

```text
# DD/MM Nome, relação         (relação é opcional)
# DD/MM/AAAA Nome             (com o ano, mostra a idade)
# "eu" como nome = o seu aniversário
15/08 Carlos, primo
03/04/1990 Fernanda
09/03 eu
```

No dia, o Claudinho põe chapéu de festa e dança de vez em quando com uma mensagem.

## Datas especiais

Os **textos** seguem o idioma do app. **Quais datas** aparecem depende da região do seu Mac:

- **Em todo lugar**: Ano Novo, Dia da Mulher, aniversário do Claude (Dia do π), Dia da Mentira, Dia da Terra, May the 4th, Dia do Orgulho Nerd, Dia das Mães, Páscoa, Dia do Sysadmin, Dia do Programador, Halloween, Black Friday, Natal, Réveillon…
- **No Brasil**: Carnaval, festas juninas, feriados nacionais, Dia dos Namorados (12/06), Dia dos Pais em agosto, Dia das Crianças, Dia do Saci no Halloween e mais.
- **Fora do Brasil**: Valentine's Day (14/02), St. Patrick's Day, Dia Internacional do Café, Dia dos Pais em junho. **Nos EUA**, também Independence Day e Thanksgiving.

Várias vêm com fantasia. Veja todas em [`macos/Sources/Holidays.swift`](macos/Sources/Holidays.swift).

## Conquistas, níveis e XP

- **XP** = prompts × 10 + comandos × 2 + dias de uso × 25 + conquistas × 50.
- **Nível** *n* começa em 100·(*n*−1)² XP (Novato → Aprendiz → Parceiro → Veterano → Mestre → Lenda).
- **38 conquistas** de volume, sequência, intensidade, níveis, projetos, datas especiais e do próprio Claudinho.

As estatísticas vêm do histórico do próprio Claude Code em `~/.claude/projects`, então contam desde a sua primeira sessão.

## Como funciona

```
Claude Code ──hooks──▶ ~/.claude/claudebar/  ◀──lê── Claudinho.app
                        sessions/   estado de cada sessão
                        activity/   comando / arquivo em uso
                        errors/     último comando que falhou
                        requests/   pedidos de permissão (e answers/)
                        meta/       transcript, pasta e app de cada sessão
                        status/     dados da status line (uso do plano)
```

- **Hooks** (`macos/hooks/claudebar-hook.sh`): `SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PermissionRequest`, `Notification`, `Stop`, `StopFailure`, `SessionEnd`.
- **Permitir / Negar**: o hook espera até 25 s por um toque na Touch Bar (ou no painel). Sem resposta, ou depois de tocar em "Ver", a pergunta normal do Claude continua.
- **Status line** (`macos/hooks/claudebar-statusline.sh`): guarda os dados de uso do plano e não imprime nada.
- **Touch Bar**: usa a API privada `DFRFoundation` (a mesma de apps como o Pock) para ocupar a barra toda.
- **Brilho, volume e mídia**: teclas de sistema simuladas (com Acessibilidade), ou APIs privadas (`DisplayServices`, `CoreAudio`, `MediaRemote`) como alternativa.
- **Desenho**: o Claudinho é feito só de retângulos, desenhados a cada quadro (`macos/Sources/Mascot.swift`).
- **Limite de uso atingido**: o hook `StopFailure` (erro `rate_limit`) avisa o app, que mostra quando você volta.

## Estrutura do projeto

```
macos/                  versão Mac
  Sources/
    main.swift          modelo de status, Touch Bar, app delegate, menu
    Mascot.swift        desenho e animações do Claudinho
    Controls.swift      brilho, mídia, volume e botões Permitir / Negar
    Details.swift       leitura do transcript e a tela de detalhes
    Holidays.swift      datas especiais e aniversários
    Stats.swift         estatísticas e conquistas
    Pet.swift           XP, níveis, humor e guarda-roupa
    World.swift         clima (Open-Meteo) e música (Spotify / Música)
    Extras.swift        ajustes, idioma, bateria, erros
    MenuBar.swift       barra de menus, painel e tirinha flutuante
    AppWindow.swift     janela do app (SwiftUI)
    Animations.swift    galeria de animações
  hooks/                hooks do Claude Code
  Resources/            ícones (claro e escuro)
  build.sh              compila e assina o app
  install.sh            instala / desinstala
  release.sh            monta o pacote para download
windows-linux/          versão Windows e Linux (Tauri): veja o README dela
docs/images/            imagens do README
```

## Desenvolvimento

```bash
cd macos
./build.sh             # só compila, em build/Claudinho.app
./install.sh           # compila, copia para ~/Applications e reabre
./release.sh           # pacote universal (Apple silicon + Intel) em build/
```

Depois de mexer nos hooks, copie de novo:

```bash
cp hooks/*.sh ~/.claude/claudebar/
```

Prévias sem esperar a hora certa: menu do Claudinho ▸ **Prévia da animação**, ou a seção **Animações** no app.

Issues e pull requests são bem-vindos, em português ou inglês.

## Desinstalar

Da pasta do código ou do pacote baixado:

```bash
./install.sh --uninstall
```

Remove os hooks do `settings.json`, o item de login, o app em `~/Applications` e os arquivos em `~/.claude/claudebar/`. Sua lista de aniversários fica guardada em `~/.claude/aniversarios-touchbar-claude.txt`.

Para a Touch Bar voltar à Control Strip expandida:

```bash
defaults write com.apple.touchbar.agent PresentationModeGlobal -string fullControlStrip
killall ControlStrip
```

## Problemas comuns

| Problema | Solução |
|---|---|
| O macOS diz que não consegue verificar o desenvolvedor | **Ajustes do Sistema ▸ Privacidade e Segurança ▸ Abrir Mesmo Assim** (veja [Instalação](#instalação)). |
| O Claudinho só aparece na Touch Bar segurando `fn` | Deixe a Touch Bar em "Controles do App" (veja a [configuração recomendada](#configuração-recomendada-da-touch-bar-só-se-for-usar-a-touch-bar)). |
| Brilho / volume com o indicador antigo, ou sem repetir ao segurar | Falta a permissão de Acessibilidade, ou ela caiu numa recompilação: use uma [assinatura fixa](#assinatura-fixa-se-você-compila-pelo-código) e ligue de novo. |
| A música não aparece | Libere o Claudinho em Privacidade e Segurança ▸ Automação ▸ Spotify / Música. |
| O clima não aparece | Ajustes ▸ Clima: digite sua cidade e clique em Salvar; a linha de baixo mostra o resultado. |
| Os botões da Touch Bar sumiram | Faltou espaço; reinicie o app. |
| Permitir / Negar não aparece | Confira se o hook `PermissionRequest` está no `~/.claude/settings.json` (rode o `install.sh` de novo). |

## Privacidade

- Tudo fica **no seu Mac**, em `~/.claude/claudebar/` e nas preferências do app. Sem analytics, sem contas.
- A única coisa enviada para a internet é o **nome da sua cidade** (e as coordenadas dela) para o [Open-Meteo](https://open-meteo.com), e só se você configurar o clima.
- Os comandos que o Claude roda aparecem no painel e na Touch Bar: lembre disso ao compartilhar a tela.

## Windows e Linux

Em [`windows-linux/`](windows-linux), feito com [Tauri](https://tauri.app): Claudinho animado na bandeja do sistema, painel e tirinha com Permitir / Negar, a janela do app (estatísticas, conquistas, guarda-roupa, aniversários, ajustes) e toda a personalidade. **É beta e ainda precisa ser testado nesses sistemas**, então relatos são muito bem-vindos.

Para instalar, abra o Claude Code no repositório e peça *"compile e instale o Claudinho da pasta windows-linux"*: o [`windows-linux/CLAUDE.md`](windows-linux/CLAUDE.md) tem o passo a passo. Veja também o [README dela](windows-linux/README.pt-BR.md).

## Créditos e licença

O Claudinho nasceu do [touchbar-claude](https://github.com/nokzon/touchbar-claude), de nokzon (Janelle Tan), que criou o mascote original da Touch Bar. O Claudinho acrescenta a barra de menus, a janela do app, os controles do sistema, a personalidade, as estatísticas, a versão Windows/Linux e a tradução para inglês e português. Obrigado!

Distribuído sob a [Licença MIT](LICENSE), que mantém o aviso de copyright do projeto original.

Não afiliado à Anthropic. "Claude" e "Claude Code" são marcas da Anthropic.
