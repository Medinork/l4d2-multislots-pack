# L4D2 Multislots Plug & Play (8 Slots Co-op + Emotes Estilo Fortnite)

Pacote automatizado para hospedar partidas cooperativas de **Left 4 Dead 2** com **5 a 8 jogadores humanos** em **Servidor Local (Listen Server)** e **84 Emotes/Dancinhas estilo Fortnite com 3 Rodas de Selecao (`V`, `B`, `N`)**, onde qualquer amigo pode ser o host com 1 clique — **sem instalar Python**, **sem colar comandos no PowerShell** e **sem deixar rastros para a VAC**.

> **Download rapido (ZIP direto):** clique no botao verde **`<> Code` -> `Download ZIP`** ou baixe direto em:
> https://github.com/Medinork/l4d2-multislots-pack/archive/refs/heads/main.zip

> **Governanca (ADRs D-009, D-013, D-014, D-015):** Zero binarios (`.dll`, `.so`, `.smx`, `.vpk`, `.zip`) e zero segredos (`rcon_password`, tokens, webhooks, IPs privados) armazenados neste repositorio. Todos os binarios sao baixados diretamente das fontes oficiais com verificacao obrigatoria de integridade **SHA-256**.

---

## Stack Oficial Verificado (`manifest.json`)

| Componente | Versao | Funcao |
| :--- | :--- | :--- |
| **Metamod:Source** | `1.12.0-git1231` (Windows) | Base de carregamento de plugins no servidor local |
| **SourceMod** | `1.12.0-git7265` (Windows) | Framework de plugins (inclui `DHooks` nativo) |
| **L4DToolZ (`lakwsh`)** | `2.5.1` | Destrava limite de jogadores humanos (`sv_maxplayers 8` / `sv_force_unreserved 1`) |
| **Left 4 DHooks Direct** | `1.175` (commit pinado) | Hooks oficiais exigidos pelo MultiSlots |
| **MultiSlots + Fixes 5-8p + Tank HP Sprite** | `2026_12_29_1749` (SM 1.12) | Bots extras (5-8p), kits extras, `!join`, vozes L4D1/L4D2, caixas de municao especial para 8p (`l4d_both_fixUpgradePack`), veiculo de resgate 5-8p (`l4d2_rescue_vehicle_multi`) e sprite de barra de vida no Tank (`hp_tank_show`, sem alterar o HP) |
| **Unique Survivors (`forgotten893`)** | `1.1.0` (plugin `1.4.0`) | Distribui automaticamente os 8 personagens unicos (**L4D1 + L4D2**: Nick, Rochelle, Coach, Ellis, Bill, Zoey, Louis, Francis) sem skins duplicadas |
| **Survivor Chat Select (`!csm`)** | `1.6.1.1` (compilado via SM 1.12) | Menu no chat dentro da partida (`!csm`, `!bill`, `!zoey`, `!nick`, etc.) para qualquer jogador escolher entre os 8 sobreviventes |
| **Survivor AFK Fix + DeadBot Fix** | `1.0.4` (Lux) + `fbef0102` | Corrige o bug de ficar preso em espectador ao ficar ausente (AFK/Idle) em partidas de 5–8 jogadores |
| **InputKill Block (`blueblur`)** | `1.3` (DHooks SM 1.12) | Impede que gatilhos de mapa, transicoes ou entidades parentadas expulsem jogadores com `Kicked by Console : CBaseEntity::InputKill()` |
| **Chat Teleport & Unstuck** | `1.0.0` (compilado via SM 1.12) | Comandos de chat (`/tp`, `/tphere`, `/tpall`, `/stuck` / `/desbugar`) para resgatar jogadores que nascem bugados fora do mapa |
| **Host Auto-Admin & Fun Commands** | `1.0.0` (compilado via SM 1.12) | Admin Root automatico para o Host (`!admin`) + menu `/fun` (`/god`, `/heal`, `/revive`, `/infammo`, `/give`, `/spawn`, `/limpar`, `/danceall`, `/caos`, `/speed`, `/grav`, `/color`, `/daradmin`) |
| **Boss HP HUD & Co-op MVP** | `1.0.0` (compilado via SM 1.12) | Barra de vida HUD de Tank/Witch (sem alterar HP original) + placar MVP no fim do capitulo (`/mvp`: Especiais, Zumbis, Dano em Tank, Revives e Fogo Amigo) |
| **Incapped Crawl & Gear Transfer** | `1.0.0` (compilado via SM 1.12) | Permite rastejar incapacitado (`WASD`) e passar itens (Kit/Desfib/Granadas/Pilulas) mirando no colega e apertando `R` ou `/passar` |
| **Fortnite Emotes Extended + Roda Radial** | `1.7.0` (AoC-Gamers + patch SM 1.12) | 36 emotes, 48 dancinhas estilo Fortnite, 60 musicas, suporte masculino/feminino (`_F` para Zoey e Rochelle), comando `/emote` e 3 Rodas Radiais (`V`, `B`, `N`) |
| **SharpZipLib (NuGet, apenas no setup)** | `1.4.2` | Usado temporariamente durante a instalacao para descomprimir os audios `.mp3.bz2` e validar CRC32 do VPK em PowerShell nativo (zero Python) |

---

## Como Usar (Guia Plug & Play para o Host)

Apenas **quem for abrir a sala (Host)** precisa rodar os passos 1 a 4 abaixo. Os colegas convidados entram normalmente pelo Steam para jogar com 5–8 pessoas (e, para ver as animacoes, ouvir as musicas e usar a Roda de Emotes `V`/`B`/`N`, usam o instalador 1-clique do passo 5).

### 1. Baixar o repositorio (.zip direto do GitHub)
Baixe o `.zip` direto pelo link abaixo (ou pelo botao verde **`Code -> Download ZIP`**) e **extraia toda a pasta** em um local simples (ex.: `C:\Jogos\l4d2-multislots-pack`):
- https://github.com/Medinork/l4d2-multislots-pack/archive/refs/heads/main.zip

### 2. Assinar addon de Lobby 8 Slots (Steam Workshop)
No Steam Workshop do *Left 4 Dead 2*, assine um addon de **8 Player Lobby** (ex.: *8 Slots Lobby Fixed*) para que a tela de lobby do jogo permita convidar mais de 4 pessoas antes de iniciar o mapa.

### 3. Executar o instalador (apenas na primeira vez — 1 clique)
Abra a pasta extraida e de **duplo clique em `Instalar_Host.bat`**.
- **Nao** copie nem cole o texto do `.ps1` no PowerShell! Basta dar duplo clique no `Instalar_Host.bat`.
- Nao precisa instalar Python nem nenhuma ferramenta extra (funciona 100% nativo no Windows 10/11).

*(Opcionalmente, via terminal dentro da pasta do projeto: `powershell -ExecutionPolicy Bypass -File .\setup_l4d2_multislots.ps1`)*

O script vai:
1. Detectar automaticamente sua instalacao do *Left 4 Dead 2* via Steam (`libraryfolders.vdf` / registro).
2. Baixar os 15 pacotes oficiais do `manifest.json` e validar o hash **SHA-256** de cada um.
3. Descomprimir as 60 musicas, compilar os plugins em SourceMod 1.12, gerar o VPK validado por CRC32 e montar `l4d2_multislots_staging/` e `addons_amigos/`.

### 4. Iniciar o jogo como Host (1 clique)
De duplo clique em **`Jogar_L4D2_Multislots.bat`**.
- O launcher injeta o mod na pasta `left4dead2\`, abre o jogo com `-insecure -console` (modo seguro para VAC) e aguarda o encerramento.
- No menu do jogo, crie um lobby com **Tipo de Servidor: Servidor Local** (*Local Server*) e convide seus amigos.
- Se algum amigo entrar como espectador apos o inicio, basta digitar `!join` no chat.
- Para escolher ou trocar livremente entre qualquer um dos **8 personagens (L4D1 + L4D2)** dentro do mapa, digite **`!csm`** no chat (ou diretamente `!nick`, `!rochelle`, `!coach`, `!ellis`, `!bill`, `!zoey`, `!francis`, `!louis`).
- **Emotes estilo Fortnite (`/emote` e Roda de Selecao):**
  - No chat: digite **`/emote`**, **`!emote`**, **`/dance`** ou **`!dance`** para abrir o menu completo com os **84 emotes e dancinhas** em terceira pessoa com musica.
  - **Roda de Selecao (Radial Wheel):** segure **`V`** (Dancinhas: *Dance Moves, Floss, Take The L, Orange Justice, Electro Shuffle, Fresh, Best Mates, Hype*), **`B`** (Emotes: *Risada, Chug, Salt, Chuva de Dinheiro, Facepalm, Finger Guns, Continencia, Beijo*) ou **`N`** (Dancinhas Extras: *Infinite Dab, Robot, Breakdance, Capoeira, Guitarra, Worm, T-Rex, Galinha*), aponte com o mouse e solte!
  - Para parar qualquer emote na hora: pule (`Espaco`), atire ou agache.
- **Teleporte e Desbugar no chat (`/tp`, `/stuck`, `/tphere`, `/tpall`):**
  - **`/stuck`** ou **`!desbugar`**: teleporta voce na hora para o colega vivo mais proximo (zera velocidade de queda para nao morrer ao sair do vazio).
  - **`/tp`** ou **`!tp`** (ou **`/tp nome`**): abre o menu para escolher ate qual sobrevivente teleportar.
  - **`/tphere`** ou **`!puxar`** (ou **`/puxar nome`**): abre o menu para puxar um colega bugado ate voce.
  - **`/tpall`** ou **`!puxartodos`**: puxa todos os sobreviventes vivos de uma vez para a sua posicao.
- **Admin Automatico do Host & Comandos Divertidos (`/admin` e `/fun`):**
  - Quem abrir a sala recebe **Admin Root (`z`) automaticamente** (sem configurar SteamID).
  - **`/admin`** ou **`!admin`**: menu oficial do SourceMod (Kick, Slay, Slap, Freeze, Drug/Bebado, Burn, Beacon, Timebomb, Noclip, Mudar Mapa, Votacoes, Forcar Emote em jogador).
  - **`/fun`** ou **`!zoeira`**: menu rapido em PT-BR com **`/god`** (invencivel), **`/heal`** (curar 100%), **`/revive`** (reviver/ressuscitar), **`/infammo`** (municao infinita), **`/give`** (M60, Motosserra, Lanca-Granadas, Katana, Gnomo...), **`/spawn`** (Tank, Witch, Horda, Especiais), **`/limpar`** (mata todos os zumbis), **`/danceall`** (Flashmob com todos dancando Fortnite sincronizados!), **`/caos`** (presets 1-clique: So Melee, Motosserras, 3 Tanks, Lua+Flash), **`/speed`**, **`/grav`**, **`/color`** e **`/daradmin <nome>`**.
- **HUD de Vida de Boss, Placar MVP, Rastejar Caido e Transferencia de Itens:**
  - **Barra de Vida (Tank/Witch):** sprite verde->vermelho sobre o Tank + barra HUD na tela ao acertar Tank ou Witch (sem alterar a vida original do jogo).
  - **Placar MVP (`/mvp`):** exibido automaticamente ao concluir cada capitulo (mais Especiais, Zumbis, Dano em Tank, Revives e Trofeu Fogo Amigo).
  - **Rastejar Caido:** segure **`WASD`** quando incapacitado para se arrastar ate cobertura.
  - **Passar Itens:** mire em um colega proximo segurando Kit Medico, Desfibrilador, Molotov, Pipe Bomb, Bile, Pilulas ou Adrenalina e aperte **`R`** (ou digite **`/passar`**).
- **Atualizar o Pack em 1 clique:** sempre que sair versao nova no GitHub, basta dar duplo clique em **`Atualizar_Pack.bat`** (baixa as novidades, preserva `l4d2_path.txt` e recompila automaticamente).

### 5. Para os amigos verem os Emotes e usarem a Roda Radial
Como servidores locais do L4D2 nao enviam modelos e musicas customizados automaticamente pela rede, existem duas formas simples (100% seguras para VAC):
- **Download direto pelo GitHub Releases (1 clique):** baixe `addons_amigos.zip` na pagina de [Releases](https://github.com/Medinork/l4d2-multislots-pack/releases/latest), extraia e de duplo clique em **`Instalar_Emotes_Amigo.bat`**.
- **Ou pela pasta local `addons_amigos/`** gerada pelo instalador do Host (`Instalar_Emotes_Amigo.bat` + `l4d2_fortnite_emotes_wheel.vpk` + `emotes_wheel.cfg`).

---

## Validacao no Console do Jogo (`~` ou `'`)

Com a partida aberta como Servidor Local, digite no console para confirmar:
- `plugin_print` -> deve listar `L4DToolZ` e `Metamod:Source` carregados.
- `meta list` -> deve listar `SourceMod` rodando.
- `sm plugins list` -> deve listar `Left 4 DHooks Direct`, `l4d_CreateSurvivorBot`, `l4dmultislots`, `[L4D2] Unique Survivors`, `Survivor Chat Select`, `[L4D2]Survivor_AFK_Fix`, `l4dafkfix_deadbot`, `[L4D2] InputKill Block`, `[L4D2] Chat Teleport & Unstuck`, `[L4D2] Host Auto-Admin & Fun Commands`, `l4d2_vocalizebasedmodel`, `l4d2_trigger_flow_fix` e `SM Fortnite Emotes Extended - L4D Version` ativos.
- `status` -> deve exibir limite de `8` jogadores.
- *(Opcional)* `sm_uniquecheck` -> mostra o personagem e modelo atribuido a cada sobrevivente na partida.

---

## Limpeza Automatica VAC e Recuperacao Pos-Crash

Ao fechar o *Left 4 Dead 2* normalmente pelo menu, o `Jogar_L4D2_Multislots.bat` primeiro faz backup automatico dos logs de erro do SourceMod e do console em `logs_sessao/` (ignorado pelo Git) e em seguida remove todos os arquivos injetados (`metamod`, `sourcemod`, `l4dtoolz.dll`, `l4dtoolz.vdf`, `metamod.vdf`, `l4d2_fortnite_emotes_wheel.vpk`, `models/fortnite_emotes`, `sound/fortnite_emotes`, `cfg/listenserver.cfg`, `cfg/emotes_wheel.cfg`, `cfg/sourcemod` e `console.log`), confirmando:

```text
[OK] Limpeza concluida! Seu L4D2 esta 100% limpo para servidores oficiais com VAC.
```

**Se o jogo travar ou o PC desligar no meio da partida:**
Execute no terminal (sem nem precisar abrir o jogo):

```bat
Jogar_L4D2_Multislots.bat --clean-only
```

Ou simplesmente abra `Jogar_L4D2_Multislots.bat` novamente e feche o jogo normalmente pelo menu.
