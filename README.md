# L4D2 Multislots Plug & Play (8 Slots Co-op)

Pacote automatizado para hospedar partidas cooperativas de **Left 4 Dead 2** com **5 a 8 jogadores humanos** em **Servidor Local (Listen Server)**, onde qualquer amigo pode ser o host com 1 clique — **sem que os convidados precisem instalar nada** e **sem deixar rastros para a VAC**.

> **Governanca (ADRs D-009, D-013, D-014, D-015):** Zero binarios (`.dll`, `.so`, `.smx`, `.zip`) e zero segredos (`rcon_password`, tokens, webhooks, IPs privados) armazenados neste repositorio. Todos os binarios sao baixados diretamente das fontes oficiais com verificacao obrigatoria de integridade **SHA-256**.

---

## Stack Oficial Verificado (`manifest.json`)

| Componente | Versao | Funcao |
| :--- | :--- | :--- |
| **Metamod:Source** | `1.12.0-git1231` (Windows) | Base de carregamento de plugins no servidor local |
| **SourceMod** | `1.12.0-git7265` (Windows) | Framework de plugins (inclui `DHooks` nativo) |
| **L4DToolZ (`lakwsh`)** | `2.5.1` | Destrava limite de jogadores humanos (`sv_maxplayers 8` / `sv_force_unreserved 1`) |
| **Left 4 DHooks Direct** | `1.175` (commit pinado) | Hooks oficiais exigidos pelo MultiSlots |
| **MultiSlots + CreateSurvivorBot + Vocalize/Trigger Fix** | `2026_12_22_1314` (SM 1.12) | Gera bots extras (5o–8o jogador), kits medicos extras, `!join`, vozes reais por modelo L4D1/L4D2 e correcao de gatilhos de mapa |
| **Unique Survivors (`forgotten893`)** | `1.1.0` (plugin `1.4.0`) | Distribui automaticamente os 8 personagens unicos (**L4D1 + L4D2**: Nick, Rochelle, Coach, Ellis, Bill, Zoey, Louis, Francis) sem skins duplicadas |
| **Survivor Chat Select (`!csm`)** | `1.6.1.1` (compilado via SM 1.12) | Menu no chat dentro da partida (`!csm`, `!bill`, `!zoey`, `!nick`, etc.) para qualquer jogador escolher entre os 8 sobreviventes |
| **Survivor AFK Fix + DeadBot Fix** | `1.0.4` (Lux) + `fbef0102` | Corrige o bug de ficar preso em espectador ao ficar ausente (AFK/Idle) em partidas de 5–8 jogadores |

---

## Como Usar (Guia Plug & Play para o Host)

Apenas **quem for abrir a sala (Host)** precisa rodar estes passos. Os colegas convidados entram normalmente pelo Steam sem instalar mods.

### 1. Baixar o repositorio
Clone este repositorio ou baixe o `.zip` pelo GitHub e extraia em uma pasta local (ex.: `C:\Jogos\l4d2-multislots-pack`).

### 2. Assinar addon de Lobby 8 Slots (Steam Workshop)
No Steam Workshop do *Left 4 Dead 2*, assine um addon de **8 Player Lobby** (ex.: *8 Slots Lobby Fixed*) para que a tela de lobby do jogo permita convidar mais de 4 pessoas antes de iniciar o mapa.

### 3. Executar o instalador (apenas na primeira vez)
Clique com o botao direito em `setup_l4d2_multislots.ps1` -> **Executar com o PowerShell**, ou rode no terminal:

```powershell
powershell -ExecutionPolicy Bypass -File .\setup_l4d2_multislots.ps1
```

O script vai:
1. Detectar automaticamente sua instalacao do *Left 4 Dead 2* via Steam (`libraryfolders.vdf` / registro).
2. Baixar os pacotes oficiais do `manifest.json` e validar o hash **SHA-256** de cada um.
3. Montar a pasta isolada `l4d2_multislots_staging/` com todas as configuracoes sanitizadas (`configs/`).

### 4. Iniciar o jogo como Host (1 clique)
De duplo clique em **`Jogar_L4D2_Multislots.bat`**.
- O launcher injeta o mod na pasta `left4dead2\`, abre o jogo com `-insecure -console` (modo seguro para VAC) e aguarda o encerramento.
- No menu do jogo, crie um lobby com **Tipo de Servidor: Servidor Local** (*Local Server*) e convide seus amigos.
- Se algum amigo entrar como espectador apos o inicio, basta digitar `!join` no chat.
- Para escolher ou trocar livremente entre qualquer um dos **8 personagens (L4D1 + L4D2)** dentro do mapa, digite **`!csm`** no chat (ou diretamente `!nick`, `!rochelle`, `!coach`, `!ellis`, `!bill`, `!zoey`, `!francis`, `!louis`).

---

## Validacao no Console do Jogo (`~` ou `'`)

Com a partida aberta como Servidor Local, digite no console para confirmar:
- `plugin_print` -> deve listar `L4DToolZ` e `Metamod:Source` carregados.
- `meta list` -> deve listar `SourceMod` rodando.
- `sm plugins list` -> deve listar `Left 4 DHooks Direct`, `l4d_CreateSurvivorBot`, `l4dmultislots`, `[L4D2] Unique Survivors`, `Survivor Chat Select`, `[L4D2]Survivor_AFK_Fix`, `l4dafkfix_deadbot`, `l4d2_vocalizebasedmodel` e `l4d2_trigger_flow_fix` ativos.
- `status` -> deve exibir limite de `8` jogadores.
- *(Opcional)* `sm_uniquecheck` -> mostra o personagem e modelo atribuido a cada sobrevivente na partida.

---

## Limpeza Automatica VAC e Recuperacao Pos-Crash

Ao fechar o *Left 4 Dead 2* normalmente pelo menu, o `Jogar_L4D2_Multislots.bat` primeiro faz backup automatico dos logs de erro do SourceMod e do console em `logs_sessao/` (ignorado pelo Git) e em seguida remove todos os arquivos injetados (`metamod`, `sourcemod`, `l4dtoolz.dll`, `l4dtoolz.vdf`, `metamod.vdf`, `cfg/listenserver.cfg`, `cfg/sourcemod` e `console.log`), confirmando:

```text
[OK] Limpeza concluida! Seu L4D2 esta 100% limpo para servidores oficiais com VAC.
```

**Se o jogo travar ou o PC desligar no meio da partida:**
Execute no terminal (sem nem precisar abrir o jogo):

```bat
Jogar_L4D2_Multislots.bat --clean-only
```

Ou simplesmente abra `Jogar_L4D2_Multislots.bat` novamente e feche o jogo normalmente pelo menu.
