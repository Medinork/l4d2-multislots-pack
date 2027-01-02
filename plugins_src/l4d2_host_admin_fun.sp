/*  L4D2 Host Auto-Admin & Fun Commands (8-Player Local Server Pack)
 *
 *  1) Concede Admin Root (flag z) automaticamente ao Host do Servidor Local
 *     (sem precisar editar admins_simple.ini ou salvar SteamID no Git).
 *     Isso destrava TODOS os comandos oficiais do SourceMod (!admin, !slap,
 *     !slay, !freeze, !drug, !burn, !beacon, !timebomb, !noclip, !map, !kick,
 *     !setemote, !setdance, etc.).
 *  2) Adiciona menu interativo /fun (/zoeira) e comandos divertidos de admin:
 *     /god, /heal, /revive, /infammo, /give, /spawn, /limpar (/killzombies),
 *     /danceall (/dancatodos), /speed, /grav, /color, /daradmin (/giveadmin).
 */
#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>

#define PLUGIN_VERSION "1.0.0"
#define L4D_TEAM_SURVIVOR 2
#define L4D_TEAM_INFECTED 3

native void L4D_RespawnPlayer(int client);

ConVar g_cvAutoHostAdmin;
ConVar g_cvInfiniteAmmo;

bool g_bGodMode[MAXPLAYERS + 1];

public Plugin myinfo =
{
	name        = "[L4D2] Host Auto-Admin & Fun Commands",
	author      = "L4D2 Multislots Pack",
	description = "Admin Root automatico para o Host local + menu /fun com comandos divertidos (god, heal, revive, spawn, give, danceall, speed, grav, color)",
	version     = PLUGIN_VERSION,
	url         = "https://github.com/Medinork/l4d2-multislots-pack"
};

public APLRes AskPluginLoad2(Handle myself, bool late, char[] error, int err_max)
{
	if (GetEngineVersion() != Engine_Left4Dead2)
	{
		strcopy(error, err_max, "Plugin apenas para Left 4 Dead 2.");
		return APLRes_SilentFailure;
	}
	MarkNativeAsOptional("L4D_RespawnPlayer");
	return APLRes_Success;
}

public void OnPluginStart()
{
	LoadTranslations("common.phrases");

	CreateConVar("l4d2_host_admin_fun_version", PLUGIN_VERSION, "Versao do plugin Host Auto-Admin & Fun Commands", FCVAR_NOTIFY | FCVAR_DONTRECORD);
	g_cvAutoHostAdmin = CreateConVar("l4d2_host_auto_admin", "1", "1 = concede Admin Root (z) automaticamente ao Host do servidor local", FCVAR_NOTIFY, true, 0.0, true, 1.0);
	g_cvInfiniteAmmo  = FindConVar("sv_infinite_ammo");

	AutoExecConfig(false, "l4d2_host_admin_fun");

	HookEvent("player_spawn", Event_PlayerSpawn);
	HookEvent("round_start", Event_RoundStart);

	// Menu principal de zoeira / diversao
	RegAdminCmd("sm_fun", Command_FunMenu, ADMFLAG_GENERIC, "Abre o menu de comandos divertidos do Host");
	RegAdminCmd("sm_zoeira", Command_FunMenu, ADMFLAG_GENERIC, "Abre o menu de comandos divertidos do Host");
	RegAdminCmd("sm_hostmenu", Command_FunMenu, ADMFLAG_GENERIC, "Abre o menu de comandos divertidos do Host");
	RegAdminCmd("sm_caos", Command_ChaosMenu, ADMFLAG_CHEATS, "Abre o menu de presets Modo Caos (So Melee, Chuva de Tanks, Lua+Flash)");

	// Sobrevivencia & Poderes
	RegAdminCmd("sm_god", Command_God, ADMFLAG_SLAY, "Liga/desliga Modo Deus (invencivel). Uso: /god [alvo/@all]");
	RegAdminCmd("sm_heal", Command_Heal, ADMFLAG_SLAY, "Cura 100% HP e remove tela preto-e-branco. Uso: /heal [alvo/@all]");
	RegAdminCmd("sm_curar", Command_Heal, ADMFLAG_SLAY, "Cura 100% HP e remove tela preto-e-branco. Uso: /curar [alvo/@all]");
	RegAdminCmd("sm_revive", Command_Revive, ADMFLAG_SLAY, "Revive caidos ou ressuscita mortos. Uso: /revive [alvo/@all]");
	RegAdminCmd("sm_reviver", Command_Revive, ADMFLAG_SLAY, "Revive caidos ou ressuscita mortos. Uso: /reviver [alvo/@all]");
	RegAdminCmd("sm_infammo", Command_InfAmmo, ADMFLAG_CHEATS, "Liga/desliga municao infinita para todos");
	RegAdminCmd("sm_municao", Command_InfAmmo, ADMFLAG_CHEATS, "Liga/desliga municao infinita para todos");
	RegAdminCmd("sm_speed", Command_Speed, ADMFLAG_SLAY, "Altera velocidade de movimento. Uso: /speed [valor] [alvo/@all]");
	RegAdminCmd("sm_velocidade", Command_Speed, ADMFLAG_SLAY, "Altera velocidade de movimento. Uso: /velocidade [valor] [alvo/@all]");
	RegAdminCmd("sm_grav", Command_Grav, ADMFLAG_SLAY, "Altera gravidade. Uso: /grav [valor] [alvo/@all]");
	RegAdminCmd("sm_color", Command_Color, ADMFLAG_SLAY, "Altera cor ou invisibilidade. Uso: /color [cor] [alvo/@all]");
	RegAdminCmd("sm_cor", Command_Color, ADMFLAG_SLAY, "Altera cor ou invisibilidade. Uso: /cor [cor] [alvo/@all]");

	// Itens, Infectados e Flashmob
	RegAdminCmd("sm_give", Command_Give, ADMFLAG_CHEATS, "Entrega armas ou itens. Uso: /give [item] [alvo/@all]");
	RegAdminCmd("sm_dar", Command_Give, ADMFLAG_CHEATS, "Entrega armas ou itens. Uso: /dar [item] [alvo/@all]");
	RegAdminCmd("sm_spawn", Command_Spawn, ADMFLAG_CHEATS, "Spawna infectados (tank, witch, mob, hunter...). Uso: /spawn [tipo]");
	RegAdminCmd("sm_killzombies", Command_KillZombies, ADMFLAG_SLAY, "Elimina todos os zumbis e infectados especiais vivos");
	RegAdminCmd("sm_limpar", Command_KillZombies, ADMFLAG_SLAY, "Elimina todos os zumbis e infectados especiais vivos");
	RegAdminCmd("sm_danceall", Command_DanceAll, ADMFLAG_GENERIC, "Faz todos os sobreviventes dancarem Fortnite sincronizados! Uso: /danceall [id]");
	RegAdminCmd("sm_dancatodos", Command_DanceAll, ADMFLAG_GENERIC, "Faz todos os sobreviventes dancarem Fortnite sincronizados! Uso: /dancatodos [id]");

	// Admin temporario para amigos de confianca
	RegAdminCmd("sm_giveadmin", Command_GiveAdmin, ADMFLAG_ROOT, "Concede admin temporario na sessao para um amigo. Uso: /giveadmin <nome>");
	RegAdminCmd("sm_daradmin", Command_GiveAdmin, ADMFLAG_ROOT, "Concede admin temporario na sessao para um amigo. Uso: /daradmin <nome>");

	// Late-load: garante admin para o host caso ja esteja conectado
	for (int i = 1; i <= MaxClients; i++)
	{
		if (IsClientInGame(i) && !IsFakeClient(i))
			vTryGrantHostAdmin(i, false);
	}
}

public void OnClientPostAdminCheck(int iClient)
{
	vTryGrantHostAdmin(iClient, true);
}

public void OnClientDisconnect(int iClient)
{
	g_bGodMode[iClient] = false;
}

public void Event_RoundStart(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	for (int i = 1; i <= MaxClients; i++)
		g_bGodMode[i] = false;
}

public void Event_PlayerSpawn(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	int iClient = GetClientOfUserId(hEvent.GetInt("userid"));
	if (iClient > 0 && iClient <= MaxClients && IsClientInGame(iClient) && g_bGodMode[iClient])
	{
		SetEntProp(iClient, Prop_Data, "m_takedamage", 0);
	}
}

void vTryGrantHostAdmin(int iClient, bool bAnnounce)
{
	if (!g_cvAutoHostAdmin.BoolValue || IsDedicatedServer())
		return;
	if (iClient <= 0 || iClient > MaxClients || !IsClientConnected(iClient) || IsFakeClient(iClient))
		return;

	char szIp[64];
	if (!GetClientIP(iClient, szIp, sizeof(szIp), true))
		return;

	if (!StrEqual(szIp, "loopback", false) && !StrEqual(szIp, "127.0.0.1", false))
		return;

	if ((GetUserFlagBits(iClient) & ADMFLAG_ROOT) == 0)
	{
		AddUserFlags(iClient, Admin_Root);
		LogMessage("[HostAdmin] Admin Root (z) concedido automaticamente ao Host local: %N (%s)", iClient, szIp);
	}

	if (bAnnounce)
		CreateTimer(5.0, Timer_WelcomeHost, GetClientUserId(iClient), TIMER_FLAG_NO_MAPCHANGE);
}

Action Timer_WelcomeHost(Handle hTimer, any iUserId)
{
	int iClient = GetClientOfUserId(iUserId);
	if (iClient > 0 && IsClientInGame(iClient))
	{
		PrintToChat(iClient, "\x04[ADMIN]\x01 Voce e o Host — \x04Admin Root ativado\x01! Digite \x04/admin\x01 (menu completo) ou \x04/fun\x01 (comandos divertidos).");
	}
	return Plugin_Stop;
}

/*****************************************************************
			MENU INTERATIVO /fun (/zoeira)
*****************************************************************/

public Action Command_FunMenu(int iClient, int iArgs)
{
	if (!bIsValidHuman(iClient))
		return Plugin_Handled;

	vShowFunMainMenu(iClient);
	return Plugin_Handled;
}

void vShowFunMainMenu(int iClient)
{
	Menu hMenu = new Menu(MenuHandler_FunMain);
	hMenu.SetTitle("=== Comandos Divertidos (Host) ===");

	hMenu.AddItem("god_me",    g_bGodMode[iClient] ? "Modo Deus em Mim: [LIGADO]" : "Modo Deus em Mim: [DESLIGADO]");
	hMenu.AddItem("god_all",   "Modo Deus em TODOS (Alternar)");
	hMenu.AddItem("heal_all",  "Curar TODOS 100% HP");
	hMenu.AddItem("revive_all","Reviver / Ressuscitar TODOS");
	hMenu.AddItem("infammo",   (g_cvInfiniteAmmo != null && g_cvInfiniteAmmo.BoolValue) ? "Municao Infinita: [LIGADA]" : "Municao Infinita: [DESLIGADA]");
	hMenu.AddItem("danceall",  "Flashmob: TODOS Dancando Fortnite!");
	hMenu.AddItem("chaos_menu","Modo Caos (Presets 1-Clique)");
	hMenu.AddItem("spawn_menu","Spawnar Infectados (Tank/Witch/Horda...)");
	hMenu.AddItem("give_menu", "Dar Armas e Itens (M60/Motosserra...)");
	hMenu.AddItem("killz",     "Limpar Todos os Zumbis do Mapa");
	hMenu.AddItem("speed_menu","Super Velocidade");
	hMenu.AddItem("grav_menu", "Gravidade da Lua");
	hMenu.AddItem("color_menu","Cores / Invisibilidade");
	hMenu.AddItem("noclip_me", "Voar (Noclip) em Mim");
	hMenu.AddItem("sm_admin",  "Abrir Menu Oficial (!admin)");

	hMenu.ExitButton = true;
	hMenu.Display(iClient, MENU_TIME_FOREVER);
}

int MenuHandler_FunMain(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szKey[32];
		hMenu.GetItem(iItem, szKey, sizeof(szKey));

		if (StrEqual(szKey, "god_me"))
		{
			vSetGod(iClient, !g_bGodMode[iClient]);
			PrintToChat(iClient, "\x04[ADMIN]\x01 Modo Deus: \x03%s\x01.", g_bGodMode[iClient] ? "LIGADO" : "DESLIGADO");
			vShowFunMainMenu(iClient);
		}
		else if (StrEqual(szKey, "god_all"))
		{
			bool bNewState = !g_bGodMode[iClient];
			for (int i = 1; i <= MaxClients; i++)
			{
				if (bIsAliveSurvivor(i))
					vSetGod(i, bNewState);
			}
			PrintToChatAll("\x04[ADMIN]\x03 %N\x01 %s o Modo Deus para TODOS os sobreviventes!", iClient, bNewState ? "ATIVOU" : "DESATIVOU");
			vShowFunMainMenu(iClient);
		}
		else if (StrEqual(szKey, "heal_all"))
		{
			vHealAll(iClient);
			vShowFunMainMenu(iClient);
		}
		else if (StrEqual(szKey, "revive_all"))
		{
			vReviveAll(iClient);
			vShowFunMainMenu(iClient);
		}
		else if (StrEqual(szKey, "infammo"))
		{
			vToggleInfAmmo(iClient);
			vShowFunMainMenu(iClient);
		}
		else if (StrEqual(szKey, "danceall"))
		{
			vRunDanceAll(iClient, 0);
			vShowFunMainMenu(iClient);
		}
		else if (StrEqual(szKey, "chaos_menu"))
			vShowChaosMenu(iClient);
		else if (StrEqual(szKey, "spawn_menu"))
			vShowSpawnMenu(iClient);
		else if (StrEqual(szKey, "give_menu"))
			vShowGiveMenu(iClient);
		else if (StrEqual(szKey, "killz"))
		{
			vKillAllZombies(iClient);
			vShowFunMainMenu(iClient);
		}
		else if (StrEqual(szKey, "speed_menu"))
			vShowSpeedMenu(iClient);
		else if (StrEqual(szKey, "grav_menu"))
			vShowGravMenu(iClient);
		else if (StrEqual(szKey, "color_menu"))
			vShowColorMenu(iClient);
		else if (StrEqual(szKey, "noclip_me"))
		{
			FakeClientCommand(iClient, "sm_noclip @me");
			vShowFunMainMenu(iClient);
		}
		else if (StrEqual(szKey, "sm_admin"))
			FakeClientCommand(iClient, "sm_admin");
	}
	else if (eAction == MenuAction_End)
		delete hMenu;
	return 0;
}

public Action Command_ChaosMenu(int iClient, int iArgs)
{
	if (!bIsValidHuman(iClient))
		return Plugin_Handled;
	vShowChaosMenu(iClient);
	return Plugin_Handled;
}

void vShowChaosMenu(int iClient)
{
	Menu hMenu = new Menu(MenuHandler_Chaos);
	hMenu.SetTitle("=== Modo Caos (Presets 1-Clique) ===");
	hMenu.AddItem("melee",      "So Melee (Katana para TODOS)");
	hMenu.AddItem("chainsaw",   "Massacre da Motosserra (TODOS)");
	hMenu.AddItem("tanks3",     "Chuva de Tanks (3 Tanks!)");
	hMenu.AddItem("moonflash",  "Lua + Flash (Grav 0.35 + Vel 2.0x + InfAmmo)");
	hMenu.AddItem("reset_all",  "Resetar Tudo ao Normal");
	hMenu.ExitBackButton = true;
	hMenu.Display(iClient, MENU_TIME_FOREVER);
}

int MenuHandler_Chaos(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szKey[32];
		hMenu.GetItem(iItem, szKey, sizeof(szKey));

		if (StrEqual(szKey, "melee"))
		{
			for (int i = 1; i <= MaxClients; i++)
			{
				if (!bIsAliveSurvivor(i)) continue;
				int iPri = GetPlayerWeaponSlot(i, 0);
				if (iPri != -1) { RemovePlayerItem(i, iPri); RemoveEntity(iPri); }
				vGiveItem(i, "katana");
			}
			PrintToChatAll("\x04[CAOS]\x03 %N\x01 ativou \x04MODO SO MELEE (Katanas)\x01 para todos!", iClient);
		}
		else if (StrEqual(szKey, "chainsaw"))
		{
			for (int i = 1; i <= MaxClients; i++)
			{
				if (!bIsAliveSurvivor(i)) continue;
				vGiveItem(i, "chainsaw");
			}
			PrintToChatAll("\x04[CAOS]\x03 %N\x01 entregou \x04MOTOSSERRAS\x01 para todo o esquadrao!", iClient);
		}
		else if (StrEqual(szKey, "tanks3"))
		{
			for (int t = 0; t < 3; t++)
				vRunCheatCommand(iClient, "z_spawn_old", "tank auto");
			PrintToChatAll("\x04[CAOS]\x03 %N\x01 ativou \x04CHUVA DE TANKS (3x)\x01! Boa sorte!", iClient);
		}
		else if (StrEqual(szKey, "moonflash"))
		{
			for (int i = 1; i <= MaxClients; i++)
			{
				if (!bIsAliveSurvivor(i)) continue;
				SetEntityGravity(i, 0.35);
				SetEntPropFloat(i, Prop_Send, "m_flLaggedMovementValue", 2.0);
			}
			if (g_cvInfiniteAmmo == null) g_cvInfiniteAmmo = FindConVar("sv_infinite_ammo");
			if (g_cvInfiniteAmmo != null) g_cvInfiniteAmmo.SetBool(true);
			PrintToChatAll("\x04[CAOS]\x03 %N\x01 ativou \x04LUA + FLASH + MUNICAO INFINITA\x01!", iClient);
		}
		else if (StrEqual(szKey, "reset_all"))
		{
			for (int i = 1; i <= MaxClients; i++)
			{
				if (!IsClientInGame(i)) continue;
				vSetGod(i, false);
				if (bIsAliveSurvivor(i))
				{
					SetEntityGravity(i, 1.0);
					SetEntPropFloat(i, Prop_Send, "m_flLaggedMovementValue", 1.0);
					vApplyColor(i, "normal");
				}
			}
			if (g_cvInfiniteAmmo == null) g_cvInfiniteAmmo = FindConVar("sv_infinite_ammo");
			if (g_cvInfiniteAmmo != null) g_cvInfiniteAmmo.SetBool(false);
			PrintToChatAll("\x04[CAOS]\x03 %N\x01 resetou velocidade, gravidade, cores, godmode e municao ao \x04NORMAL\x01.", iClient);
		}

		vShowChaosMenu(iClient);
	}
	else if (eAction == MenuAction_Cancel && iItem == MenuCancel_ExitBack)
		vShowFunMainMenu(iClient);
	else if (eAction == MenuAction_End)
		delete hMenu;
	return 0;
}

void vShowSpawnMenu(int iClient)
{
	Menu hMenu = new Menu(MenuHandler_Spawn);
	hMenu.SetTitle("=== Spawnar Infectado ===");
	hMenu.AddItem("tank",    "Tank");
	hMenu.AddItem("witch",   "Witch");
	hMenu.AddItem("mob",     "Horda de Zumbis (Mob)");
	hMenu.AddItem("hunter",  "Hunter");
	hMenu.AddItem("smoker",  "Smoker");
	hMenu.AddItem("boomer",  "Boomer");
	hMenu.AddItem("charger", "Charger");
	hMenu.AddItem("jockey",  "Jockey");
	hMenu.AddItem("spitter", "Spitter");
	hMenu.ExitBackButton = true;
	hMenu.Display(iClient, MENU_TIME_FOREVER);
}

int MenuHandler_Spawn(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szType[32];
		hMenu.GetItem(iItem, szType, sizeof(szType));
		vSpawnInfected(iClient, szType);
		vShowSpawnMenu(iClient);
	}
	else if (eAction == MenuAction_Cancel && iItem == MenuCancel_ExitBack)
		vShowFunMainMenu(iClient);
	else if (eAction == MenuAction_End)
		delete hMenu;
	return 0;
}

void vShowGiveMenu(int iClient)
{
	Menu hMenu = new Menu(MenuHandler_Give);
	hMenu.SetTitle("=== Dar Arma / Item (para voce) ===");
	hMenu.AddItem("rifle_m60",              "Metralhadora M60");
	hMenu.AddItem("grenade_launcher",       "Lanca-Granadas");
	hMenu.AddItem("chainsaw",               "Motosserra");
	hMenu.AddItem("katana",                 "Katana");
	hMenu.AddItem("first_aid_kit",          "Kit Medico");
	hMenu.AddItem("defibrillator",          "Desfibrilador");
	hMenu.AddItem("adrenaline",             "Adrenalina");
	hMenu.AddItem("molotov",                "Molotov");
	hMenu.AddItem("pipe_bomb",              "Pipe Bomb");
	hMenu.AddItem("vomitjar",               "Bile de Boomer");
	hMenu.AddItem("upgradepack_explosive",  "Municao Explosiva");
	hMenu.AddItem("upgradepack_incendiary", "Municao Incendiaria");
	hMenu.AddItem("gnome",                  "Gnomo Chompski");
	hMenu.AddItem("ammo",                   "Recarregar Municao");
	hMenu.ExitBackButton = true;
	hMenu.Display(iClient, MENU_TIME_FOREVER);
}

int MenuHandler_Give(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szItem[48];
		hMenu.GetItem(iItem, szItem, sizeof(szItem));
		vGiveItem(iClient, szItem);
		PrintToChat(iClient, "\x04[ADMIN]\x01 Item entregue: \x03%s\x01.", szItem);
		vShowGiveMenu(iClient);
	}
	else if (eAction == MenuAction_Cancel && iItem == MenuCancel_ExitBack)
		vShowFunMainMenu(iClient);
	else if (eAction == MenuAction_End)
		delete hMenu;
	return 0;
}

void vShowSpeedMenu(int iClient)
{
	Menu hMenu = new Menu(MenuHandler_Speed);
	hMenu.SetTitle("=== Super Velocidade (Todos) ===");
	hMenu.AddItem("1.0", "Normal (1.0x)");
	hMenu.AddItem("1.5", "Rapido (1.5x)");
	hMenu.AddItem("2.2", "Flash / Turbo (2.2x)");
	hMenu.AddItem("3.0", "Caos Total (3.0x)");
	hMenu.AddItem("0.5", "Tartaruga (0.5x)");
	hMenu.ExitBackButton = true;
	hMenu.Display(iClient, MENU_TIME_FOREVER);
}

int MenuHandler_Speed(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szVal[16];
		hMenu.GetItem(iItem, szVal, sizeof(szVal));
		float fSpeed = StringToFloat(szVal);
		for (int i = 1; i <= MaxClients; i++)
		{
			if (bIsAliveSurvivor(i))
				SetEntPropFloat(i, Prop_Send, "m_flLaggedMovementValue", fSpeed);
		}
		PrintToChatAll("\x04[ADMIN]\x03 %N\x01 definiu a velocidade de TODOS para \x04%.1fx\x01!", iClient, fSpeed);
		vShowSpeedMenu(iClient);
	}
	else if (eAction == MenuAction_Cancel && iItem == MenuCancel_ExitBack)
		vShowFunMainMenu(iClient);
	else if (eAction == MenuAction_End)
		delete hMenu;
	return 0;
}

void vShowGravMenu(int iClient)
{
	Menu hMenu = new Menu(MenuHandler_Grav);
	hMenu.SetTitle("=== Gravidade (Todos) ===");
	hMenu.AddItem("1.0",  "Normal (1.0)");
	hMenu.AddItem("0.35", "Lua (0.35)");
	hMenu.AddItem("0.15", "Espaco / Flutuando (0.15)");
	hMenu.AddItem("2.0",  "Pesado (2.0)");
	hMenu.ExitBackButton = true;
	hMenu.Display(iClient, MENU_TIME_FOREVER);
}

int MenuHandler_Grav(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szVal[16];
		hMenu.GetItem(iItem, szVal, sizeof(szVal));
		float fGrav = StringToFloat(szVal);
		for (int i = 1; i <= MaxClients; i++)
		{
			if (bIsAliveSurvivor(i))
				SetEntityGravity(i, fGrav);
		}
		PrintToChatAll("\x04[ADMIN]\x03 %N\x01 definiu a gravidade de TODOS para \x04%.2f\x01!", iClient, fGrav);
		vShowGravMenu(iClient);
	}
	else if (eAction == MenuAction_Cancel && iItem == MenuCancel_ExitBack)
		vShowFunMainMenu(iClient);
	else if (eAction == MenuAction_End)
		delete hMenu;
	return 0;
}

void vShowColorMenu(int iClient)
{
	Menu hMenu = new Menu(MenuHandler_Color);
	hMenu.SetTitle("=== Cor / Invisibilidade (em voce) ===");
	hMenu.AddItem("normal",    "Normal");
	hMenu.AddItem("vermelho",  "Vermelho");
	hMenu.AddItem("azul",      "Azul");
	hMenu.AddItem("verde",     "Verde");
	hMenu.AddItem("amarelo",   "Amarelo");
	hMenu.AddItem("roxo",      "Roxo");
	hMenu.AddItem("invisivel", "Invisivel (Fantasma)");
	hMenu.ExitBackButton = true;
	hMenu.Display(iClient, MENU_TIME_FOREVER);
}

int MenuHandler_Color(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szColor[24];
		hMenu.GetItem(iItem, szColor, sizeof(szColor));
		vApplyColor(iClient, szColor);
		PrintToChat(iClient, "\x04[ADMIN]\x01 Cor alterada para: \x03%s\x01.", szColor);
		vShowColorMenu(iClient);
	}
	else if (eAction == MenuAction_Cancel && iItem == MenuCancel_ExitBack)
		vShowFunMainMenu(iClient);
	else if (eAction == MenuAction_End)
		delete hMenu;
	return 0;
}

/*****************************************************************
			COMANDOS DIRETOS NO CHAT / CONSOLE
*****************************************************************/

public Action Command_God(int iClient, int iArgs)
{
	if (iArgs == 0)
	{
		if (!bIsAliveSurvivor(iClient))
			return Plugin_Handled;
		vSetGod(iClient, !g_bGodMode[iClient]);
		PrintToChat(iClient, "\x04[ADMIN]\x01 Modo Deus: \x03%s\x01.", g_bGodMode[iClient] ? "LIGADO" : "DESLIGADO");
		return Plugin_Handled;
	}

	char szTarget[64];
	GetCmdArg(1, szTarget, sizeof(szTarget));
	int aTargets[MAXPLAYERS], iCount;
	char szTargetName[MAX_TARGET_LENGTH];
	bool bIsMl;
	if ((iCount = ProcessTargetString(szTarget, iClient, aTargets, MAXPLAYERS, COMMAND_FILTER_ALIVE, szTargetName, sizeof(szTargetName), bIsMl)) <= 0)
	{
		ReplyToTargetError(iClient, iCount);
		return Plugin_Handled;
	}

	bool bNewState = !g_bGodMode[aTargets[0]];
	for (int i = 0; i < iCount; i++)
		vSetGod(aTargets[i], bNewState);

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 %s o Modo Deus em \x04%s\x01!", iClient, bNewState ? "ATIVOU" : "DESATIVOU", szTargetName);
	return Plugin_Handled;
}

public Action Command_Heal(int iClient, int iArgs)
{
	if (iArgs == 0)
	{
		if (bIsAliveSurvivor(iClient))
		{
			vHealPlayer(iClient);
			PrintToChat(iClient, "\x04[ADMIN]\x01 Voce foi curado para 100%% HP!");
		}
		return Plugin_Handled;
	}

	char szTarget[64];
	GetCmdArg(1, szTarget, sizeof(szTarget));
	if (StrEqual(szTarget, "@all", false) || StrEqual(szTarget, "todos", false))
	{
		vHealAll(iClient);
		return Plugin_Handled;
	}

	int aTargets[MAXPLAYERS], iCount;
	char szTargetName[MAX_TARGET_LENGTH];
	bool bIsMl;
	if ((iCount = ProcessTargetString(szTarget, iClient, aTargets, MAXPLAYERS, COMMAND_FILTER_ALIVE, szTargetName, sizeof(szTargetName), bIsMl)) <= 0)
	{
		ReplyToTargetError(iClient, iCount);
		return Plugin_Handled;
	}

	for (int i = 0; i < iCount; i++)
		vHealPlayer(aTargets[i]);

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 curou \x04%s\x01 para 100%% HP!", iClient, szTargetName);
	return Plugin_Handled;
}

public Action Command_Revive(int iClient, int iArgs)
{
	if (iArgs == 0)
	{
		vReviveAll(iClient);
		return Plugin_Handled;
	}

	char szTarget[64];
	GetCmdArg(1, szTarget, sizeof(szTarget));
	if (StrEqual(szTarget, "@all", false) || StrEqual(szTarget, "todos", false))
	{
		vReviveAll(iClient);
		return Plugin_Handled;
	}

	int aTargets[MAXPLAYERS], iCount;
	char szTargetName[MAX_TARGET_LENGTH];
	bool bIsMl;
	if ((iCount = ProcessTargetString(szTarget, iClient, aTargets, MAXPLAYERS, 0, szTargetName, sizeof(szTargetName), bIsMl)) <= 0)
	{
		ReplyToTargetError(iClient, iCount);
		return Plugin_Handled;
	}

	for (int i = 0; i < iCount; i++)
		vReviveOrRespawn(aTargets[i], iClient);

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 reviveu/ressuscitou \x04%s\x01!", iClient, szTargetName);
	return Plugin_Handled;
}

public Action Command_InfAmmo(int iClient, int iArgs)
{
	vToggleInfAmmo(iClient);
	return Plugin_Handled;
}

public Action Command_Speed(int iClient, int iArgs)
{
	if (iArgs == 0)
	{
		if (bIsValidHuman(iClient))
			vShowSpeedMenu(iClient);
		return Plugin_Handled;
	}

	char szVal[16];
	GetCmdArg(1, szVal, sizeof(szVal));
	float fSpeed = StringToFloat(szVal);
	if (fSpeed < 0.1) fSpeed = 0.1;
	if (fSpeed > 5.0) fSpeed = 5.0;

	if (iArgs == 1)
	{
		if (bIsAliveSurvivor(iClient))
		{
			SetEntPropFloat(iClient, Prop_Send, "m_flLaggedMovementValue", fSpeed);
			PrintToChat(iClient, "\x04[ADMIN]\x01 Sua velocidade foi definida para \x03%.2fx\x01.", fSpeed);
		}
		return Plugin_Handled;
	}

	char szTarget[64];
	GetCmdArg(2, szTarget, sizeof(szTarget));
	int aTargets[MAXPLAYERS], iCount;
	char szTargetName[MAX_TARGET_LENGTH];
	bool bIsMl;
	if ((iCount = ProcessTargetString(szTarget, iClient, aTargets, MAXPLAYERS, COMMAND_FILTER_ALIVE, szTargetName, sizeof(szTargetName), bIsMl)) <= 0)
	{
		ReplyToTargetError(iClient, iCount);
		return Plugin_Handled;
	}
	for (int i = 0; i < iCount; i++)
		SetEntPropFloat(aTargets[i], Prop_Send, "m_flLaggedMovementValue", fSpeed);

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 definiu a velocidade de \x04%s\x01 para \x04%.2fx\x01!", iClient, szTargetName, fSpeed);
	return Plugin_Handled;
}

public Action Command_Grav(int iClient, int iArgs)
{
	if (iArgs == 0)
	{
		if (bIsValidHuman(iClient))
			vShowGravMenu(iClient);
		return Plugin_Handled;
	}

	char szVal[16];
	GetCmdArg(1, szVal, sizeof(szVal));
	float fGrav = StringToFloat(szVal);
	if (fGrav < 0.05) fGrav = 0.05;
	if (fGrav > 4.0) fGrav = 4.0;

	if (iArgs == 1)
	{
		if (bIsAliveSurvivor(iClient))
		{
			SetEntityGravity(iClient, fGrav);
			PrintToChat(iClient, "\x04[ADMIN]\x01 Sua gravidade foi definida para \x03%.2f\x01.", fGrav);
		}
		return Plugin_Handled;
	}

	char szTarget[64];
	GetCmdArg(2, szTarget, sizeof(szTarget));
	int aTargets[MAXPLAYERS], iCount;
	char szTargetName[MAX_TARGET_LENGTH];
	bool bIsMl;
	if ((iCount = ProcessTargetString(szTarget, iClient, aTargets, MAXPLAYERS, COMMAND_FILTER_ALIVE, szTargetName, sizeof(szTargetName), bIsMl)) <= 0)
	{
		ReplyToTargetError(iClient, iCount);
		return Plugin_Handled;
	}
	for (int i = 0; i < iCount; i++)
		SetEntityGravity(aTargets[i], fGrav);

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 definiu a gravidade de \x04%s\x01 para \x04%.2f\x01!", iClient, szTargetName, fGrav);
	return Plugin_Handled;
}

public Action Command_Color(int iClient, int iArgs)
{
	if (iArgs == 0)
	{
		if (bIsValidHuman(iClient))
			vShowColorMenu(iClient);
		return Plugin_Handled;
	}

	char szColor[24];
	GetCmdArg(1, szColor, sizeof(szColor));

	if (iArgs == 1)
	{
		if (bIsAliveSurvivor(iClient))
		{
			vApplyColor(iClient, szColor);
			PrintToChat(iClient, "\x04[ADMIN]\x01 Sua cor foi alterada para \x03%s\x01.", szColor);
		}
		return Plugin_Handled;
	}

	char szTarget[64];
	GetCmdArg(2, szTarget, sizeof(szTarget));
	int aTargets[MAXPLAYERS], iCount;
	char szTargetName[MAX_TARGET_LENGTH];
	bool bIsMl;
	if ((iCount = ProcessTargetString(szTarget, iClient, aTargets, MAXPLAYERS, COMMAND_FILTER_ALIVE, szTargetName, sizeof(szTargetName), bIsMl)) <= 0)
	{
		ReplyToTargetError(iClient, iCount);
		return Plugin_Handled;
	}
	for (int i = 0; i < iCount; i++)
		vApplyColor(aTargets[i], szColor);

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 alterou a cor de \x04%s\x01 para \x04%s\x01!", iClient, szTargetName, szColor);
	return Plugin_Handled;
}

public Action Command_Give(int iClient, int iArgs)
{
	if (iArgs == 0)
	{
		if (bIsValidHuman(iClient))
			vShowGiveMenu(iClient);
		return Plugin_Handled;
	}

	char szItem[48];
	GetCmdArg(1, szItem, sizeof(szItem));

	if (iArgs == 1)
	{
		if (bIsAliveSurvivor(iClient))
		{
			vGiveItem(iClient, szItem);
			PrintToChat(iClient, "\x04[ADMIN]\x01 Item entregue: \x03%s\x01.", szItem);
		}
		return Plugin_Handled;
	}

	char szTarget[64];
	GetCmdArg(2, szTarget, sizeof(szTarget));
	int aTargets[MAXPLAYERS], iCount;
	char szTargetName[MAX_TARGET_LENGTH];
	bool bIsMl;
	if ((iCount = ProcessTargetString(szTarget, iClient, aTargets, MAXPLAYERS, COMMAND_FILTER_ALIVE, szTargetName, sizeof(szTargetName), bIsMl)) <= 0)
	{
		ReplyToTargetError(iClient, iCount);
		return Plugin_Handled;
	}
	for (int i = 0; i < iCount; i++)
		vGiveItem(aTargets[i], szItem);

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 entregou \x04%s\x01 para \x04%s\x01!", iClient, szItem, szTargetName);
	return Plugin_Handled;
}

public Action Command_Spawn(int iClient, int iArgs)
{
	if (!bIsValidHuman(iClient))
		return Plugin_Handled;

	if (iArgs == 0)
	{
		vShowSpawnMenu(iClient);
		return Plugin_Handled;
	}

	char szType[32];
	GetCmdArg(1, szType, sizeof(szType));
	if (StrEqual(szType, "horda", false))
		strcopy(szType, sizeof(szType), "mob");

	vSpawnInfected(iClient, szType);
	return Plugin_Handled;
}

public Action Command_KillZombies(int iClient, int iArgs)
{
	vKillAllZombies(iClient);
	return Plugin_Handled;
}

public Action Command_DanceAll(int iClient, int iArgs)
{
	int iDanceId = 0;
	if (iArgs >= 1)
		iDanceId = GetCmdArgInt(1);

	vRunDanceAll(iClient, iDanceId);
	return Plugin_Handled;
}

public Action Command_GiveAdmin(int iClient, int iArgs)
{
	if (iArgs < 1)
	{
		ReplyToCommand(iClient, "[ADMIN] Uso: /daradmin <nome>");
		return Plugin_Handled;
	}

	char szTarget[64];
	GetCmdArg(1, szTarget, sizeof(szTarget));
	int aTargets[MAXPLAYERS], iCount;
	char szTargetName[MAX_TARGET_LENGTH];
	bool bIsMl;
	if ((iCount = ProcessTargetString(szTarget, iClient, aTargets, MAXPLAYERS, COMMAND_FILTER_NO_BOTS, szTargetName, sizeof(szTargetName), bIsMl)) <= 0)
	{
		ReplyToTargetError(iClient, iCount);
		return Plugin_Handled;
	}

	for (int i = 0; i < iCount; i++)
	{
		AddUserFlags(aTargets[i], Admin_Generic, Admin_Kick, Admin_Slay, Admin_Changemap, Admin_Cheats, Admin_Custom1);
		PrintToChat(aTargets[i], "\x04[ADMIN]\x01 Voce recebeu \x04Admin temporario\x01 nesta sessao! Digite \x04/admin\x01 ou \x04/fun\x01.");
	}
	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 concedeu Admin temporario para \x04%s\x01!", iClient, szTargetName);
	return Plugin_Handled;
}

/*****************************************************************
			FUNCOES AUXILIARES
*****************************************************************/

void vSetGod(int iTarget, bool bEnable)
{
	g_bGodMode[iTarget] = bEnable;
	if (IsClientInGame(iTarget) && IsPlayerAlive(iTarget))
		SetEntProp(iTarget, Prop_Data, "m_takedamage", bEnable ? 0 : 2);
}

void vHealPlayer(int iTarget)
{
	if (!bIsAliveSurvivor(iTarget))
		return;

	vRunCheatCommand(iTarget, "give", "health");
	if (HasEntProp(iTarget, Prop_Send, "m_currentReviveCount"))
		SetEntProp(iTarget, Prop_Send, "m_currentReviveCount", 0);
	if (HasEntProp(iTarget, Prop_Send, "m_bIsOnThirdStrike"))
		SetEntProp(iTarget, Prop_Send, "m_bIsOnThirdStrike", 0);
	if (HasEntProp(iTarget, Prop_Send, "m_isGoingToDie"))
		SetEntProp(iTarget, Prop_Send, "m_isGoingToDie", 0);
	if (HasEntProp(iTarget, Prop_Send, "m_healthBuffer"))
		SetEntPropFloat(iTarget, Prop_Send, "m_healthBuffer", 0.0);
	SetEntityHealth(iTarget, 100);
}

void vHealAll(int iCaller)
{
	for (int i = 1; i <= MaxClients; i++)
	{
		if (bIsAliveSurvivor(i))
			vHealPlayer(i);
	}
	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 curou TODOS os sobreviventes para 100%% HP!", iCaller);
}

void vReviveOrRespawn(int iTarget, int iAnchor)
{
	if (iTarget <= 0 || iTarget > MaxClients || !IsClientInGame(iTarget) || GetClientTeam(iTarget) != L4D_TEAM_SURVIVOR)
		return;

	if (IsPlayerAlive(iTarget))
	{
		vHealPlayer(iTarget);
		return;
	}

	if (GetFeatureStatus(FeatureType_Native, "L4D_RespawnPlayer") == FeatureStatus_Available)
	{
		L4D_RespawnPlayer(iTarget);
		if (iAnchor > 0 && IsClientInGame(iAnchor) && IsPlayerAlive(iAnchor))
		{
			float fPos[3], fAng[3];
			GetClientAbsOrigin(iAnchor, fPos);
			GetClientEyeAngles(iAnchor, fAng);
			fPos[2] += 10.0;
			TeleportEntity(iTarget, fPos, fAng, NULL_VECTOR);
		}
		vHealPlayer(iTarget);
	}
}

void vReviveAll(int iCaller)
{
	int iCount = 0;
	for (int i = 1; i <= MaxClients; i++)
	{
		if (!IsClientInGame(i) || GetClientTeam(i) != L4D_TEAM_SURVIVOR)
			continue;
		bool bIncap = (HasEntProp(i, Prop_Send, "m_isIncapacitated") && GetEntProp(i, Prop_Send, "m_isIncapacitated") != 0);
		if (!IsPlayerAlive(i) || bIncap)
		{
			vReviveOrRespawn(i, iCaller);
			iCount++;
		}
	}

	if (iCount > 0)
		PrintToChatAll("\x04[ADMIN]\x03 %N\x01 reviveu/ressuscitou \x04%d\x01 sobrevivente(s)!", iCaller, iCount);
	else
		PrintToChat(iCaller, "\x04[ADMIN]\x01 Nenhum sobrevivente caido ou morto no momento.");
}

void vToggleInfAmmo(int iCaller)
{
	if (g_cvInfiniteAmmo == null)
		g_cvInfiniteAmmo = FindConVar("sv_infinite_ammo");
	if (g_cvInfiniteAmmo == null)
		return;

	bool bNew = !g_cvInfiniteAmmo.BoolValue;
	g_cvInfiniteAmmo.SetBool(bNew);
	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 %s a Municao Infinita!", iCaller, bNew ? "ATIVOU" : "DESATIVOU");
}

void vGiveItem(int iTarget, const char[] szItem)
{
	if (!bIsAliveSurvivor(iTarget))
		return;
	vRunCheatCommand(iTarget, "give", szItem);
}

void vSpawnInfected(int iCaller, const char[] szType)
{
	if (!bIsValidHuman(iCaller))
		return;
	char szArgs[64];
	FormatEx(szArgs, sizeof(szArgs), "%s auto", szType);
	vRunCheatCommand(iCaller, "z_spawn_old", szArgs);
	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 spawnou: \x04%s\x01!", iCaller, szType);
}

void vKillAllZombies(int iCaller)
{
	int iKilled = 0;

	for (int i = 1; i <= MaxClients; i++)
	{
		if (IsClientInGame(i) && GetClientTeam(i) == L4D_TEAM_INFECTED && IsPlayerAlive(i))
		{
			ForcePlayerSuicide(i);
			iKilled++;
		}
	}

	int iEnt = -1;
	while ((iEnt = FindEntityByClassname(iEnt, "infected")) != -1)
	{
		AcceptEntityInput(iEnt, "Kill");
		iKilled++;
	}

	iEnt = -1;
	while ((iEnt = FindEntityByClassname(iEnt, "witch")) != -1)
	{
		AcceptEntityInput(iEnt, "Kill");
		iKilled++;
	}

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 limpou o mapa (\x04%d\x01 infectados eliminados)!", iCaller, iKilled);
}

void vRunDanceAll(int iCaller, int iDanceId)
{
	if (iDanceId < 1 || iDanceId > 48)
		iDanceId = GetRandomInt(1, 48);

	int iDancers = 0;
	for (int i = 1; i <= MaxClients; i++)
	{
		if (!bIsAliveSurvivor(i) || IsFakeClient(i))
			continue;
		if (!(GetEntityFlags(i) & FL_ONGROUND))
			continue;
		FakeClientCommand(i, "sm_dance %d", iDanceId);
		iDancers++;
	}

	PrintToChatAll("\x04[ADMIN]\x03 %N\x01 iniciou um FLASHMOB Fortnite (#%d) com \x04%d\x01 jogador(es)!", iCaller, iDanceId, iDancers);
}

void vApplyColor(int iTarget, const char[] szColor)
{
	if (!IsClientInGame(iTarget))
		return;

	SetEntityRenderMode(iTarget, RENDER_TRANSCOLOR);
	if (StrEqual(szColor, "vermelho", false) || StrEqual(szColor, "red", false))
		SetEntityRenderColor(iTarget, 255, 40, 40, 255);
	else if (StrEqual(szColor, "azul", false) || StrEqual(szColor, "blue", false))
		SetEntityRenderColor(iTarget, 40, 120, 255, 255);
	else if (StrEqual(szColor, "verde", false) || StrEqual(szColor, "green", false))
		SetEntityRenderColor(iTarget, 40, 255, 80, 255);
	else if (StrEqual(szColor, "amarelo", false) || StrEqual(szColor, "yellow", false))
		SetEntityRenderColor(iTarget, 255, 230, 40, 255);
	else if (StrEqual(szColor, "roxo", false) || StrEqual(szColor, "purple", false))
		SetEntityRenderColor(iTarget, 190, 60, 255, 255);
	else if (StrEqual(szColor, "invisivel", false) || StrEqual(szColor, "invis", false))
		SetEntityRenderColor(iTarget, 255, 255, 255, 35);
	else
	{
		SetEntityRenderMode(iTarget, RENDER_NORMAL);
		SetEntityRenderColor(iTarget, 255, 255, 255, 255);
	}
}

void vRunCheatCommand(int iClient, const char[] szCmd, const char[] szArgs = "")
{
	int iFlags = GetCommandFlags(szCmd);
	if (iFlags == INVALID_FCVAR_FLAGS)
		return;

	SetCommandFlags(szCmd, iFlags & ~FCVAR_CHEAT);
	if (szArgs[0] != '\0')
		FakeClientCommand(iClient, "%s %s", szCmd, szArgs);
	else
		FakeClientCommand(iClient, "%s", szCmd);
	SetCommandFlags(szCmd, iFlags);
}

bool bIsValidHuman(int iClient)
{
	return (iClient > 0 && iClient <= MaxClients && IsClientInGame(iClient) && !IsFakeClient(iClient));
}

bool bIsAliveSurvivor(int iClient)
{
	return (iClient > 0 && iClient <= MaxClients && IsClientInGame(iClient) && GetClientTeam(iClient) == L4D_TEAM_SURVIVOR && IsPlayerAlive(iClient));
}
