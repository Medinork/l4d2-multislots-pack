/*  L4D2 Chat Teleport & Unstuck (8-Player Co-op Helper)
 *
 *  Comandos no chat (funcionam com / ou !):
 *    /tp, !tp, /teleport, !teleport       - Menu para teleportar ate um colega (ou /tp <nome>)
 *    /tphere, !tphere, /puxar, !puxar     - Menu para puxar um colega ate voce (ou /tphere <nome>)
 *    /tpall, !tpall, /puxartodos          - Puxa todos os sobreviventes vivos ate voce
 *    /stuck, !stuck, /desbugar            - Teleporta imediatamente para um colega vivo (desbugar)
 */
#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>

#define PLUGIN_VERSION "1.0.0"
#define L4D_TEAM_SURVIVOR 2

ConVar g_cvEnabled;
ConVar g_cvCooldown;
ConVar g_cvAllowTpAll;

float g_fLastTpTime[MAXPLAYERS + 1];

public Plugin myinfo =
{
	name        = "[L4D2] Chat Teleport & Unstuck",
	author      = "L4D2 Multislots Pack",
	description = "Comandos de chat (/tp, /tphere, /tpall, /stuck) para desbugar jogadores em partidas Co-op de 5-8 slots",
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
	return APLRes_Success;
}

public void OnPluginStart()
{
	CreateConVar("l4d2_tp_version", PLUGIN_VERSION, "Versao do plugin L4D2 Chat Teleport", FCVAR_NOTIFY | FCVAR_DONTRECORD);
	g_cvEnabled    = CreateConVar("l4d2_tp_enable", "1", "1 = ativa comandos de teleporte no chat (/tp, /tphere, /tpall, /stuck)", FCVAR_NOTIFY, true, 0.0, true, 1.0);
	g_cvCooldown   = CreateConVar("l4d2_tp_cooldown", "2.0", "Tempo minimo em segundos entre teleportes por jogador (0 = sem limite)", FCVAR_NOTIFY, true, 0.0);
	g_cvAllowTpAll = CreateConVar("l4d2_tp_allow_tpall", "1", "1 = permite qualquer sobrevivente usar /tpall e /tphere; 0 = apenas admins", FCVAR_NOTIFY, true, 0.0, true, 1.0);

	AutoExecConfig(false, "l4d2_chat_teleport");

	RegConsoleCmd("sm_tp", Command_Tp, "Teleporta ate outro sobrevivente (menu ou nome)");
	RegConsoleCmd("sm_teleport", Command_Tp, "Teleporta ate outro sobrevivente (menu ou nome)");
	RegConsoleCmd("sm_goto", Command_Tp, "Teleporta ate outro sobrevivente (menu ou nome)");

	RegConsoleCmd("sm_tphere", Command_TpHere, "Puxa um sobrevivente ate a sua posicao");
	RegConsoleCmd("sm_puxar", Command_TpHere, "Puxa um sobrevivente ate a sua posicao");
	RegConsoleCmd("sm_bring", Command_TpHere, "Puxa um sobrevivente ate a sua posicao");

	RegConsoleCmd("sm_tpall", Command_TpAll, "Puxa todos os sobreviventes vivos ate voce");
	RegConsoleCmd("sm_puxartodos", Command_TpAll, "Puxa todos os sobreviventes vivos ate voce");

	RegConsoleCmd("sm_stuck", Command_Stuck, "Teleporta rapidamente para um colega vivo para desbugar");
	RegConsoleCmd("sm_unstuck", Command_Stuck, "Teleporta rapidamente para um colega vivo para desbugar");
	RegConsoleCmd("sm_desbugar", Command_Stuck, "Teleporta rapidamente para um colega vivo para desbugar");
}

public void OnClientDisconnect(int iClient)
{
	g_fLastTpTime[iClient] = 0.0;
}

public Action Command_Tp(int iClient, int iArgs)
{
	if (!bCanUseCommand(iClient))
		return Plugin_Handled;

	if (iArgs >= 1)
	{
		char szPattern[64];
		GetCmdArg(1, szPattern, sizeof(szPattern));
		int iTarget = iFindSurvivorByName(iClient, szPattern);
		if (iTarget <= 0)
		{
			PrintToChat(iClient, "\x04[TP]\x01 Nenhum sobrevivente vivo encontrado com '\x03%s\x01'. Digite \x04/tp\x01 para abrir o menu.", szPattern);
			return Plugin_Handled;
		}
		vExecuteTeleport(iClient, iTarget, iClient);
		return Plugin_Handled;
	}

	vShowTargetMenu(iClient, false);
	return Plugin_Handled;
}

public Action Command_TpHere(int iClient, int iArgs)
{
	if (!bCanUseCommand(iClient))
		return Plugin_Handled;

	if (!g_cvAllowTpAll.BoolValue && !bIsAdmin(iClient))
	{
		PrintToChat(iClient, "\x04[TP]\x01 Apenas administradores podem usar \x04/tphere\x01.");
		return Plugin_Handled;
	}

	if (iArgs >= 1)
	{
		char szPattern[64];
		GetCmdArg(1, szPattern, sizeof(szPattern));
		int iTarget = iFindSurvivorByName(iClient, szPattern);
		if (iTarget <= 0)
		{
			PrintToChat(iClient, "\x04[TP]\x01 Nenhum sobrevivente vivo encontrado com '\x03%s\x01'. Digite \x04/tphere\x01 para abrir o menu.", szPattern);
			return Plugin_Handled;
		}
		vExecuteTeleport(iTarget, iClient, iClient);
		return Plugin_Handled;
	}

	vShowTargetMenu(iClient, true);
	return Plugin_Handled;
}

public Action Command_TpAll(int iClient, int iArgs)
{
	if (!bCanUseCommand(iClient))
		return Plugin_Handled;

	if (!g_cvAllowTpAll.BoolValue && !bIsAdmin(iClient))
	{
		PrintToChat(iClient, "\x04[TP]\x01 Apenas administradores podem usar \x04/tpall\x01.");
		return Plugin_Handled;
	}

	if (bIsCooldownActive(iClient))
		return Plugin_Handled;

	if (bIsPlayerPinnedOrHanging(iClient))
	{
		PrintToChat(iClient, "\x04[TP]\x01 Nao e possivel puxar colegas enquanto voce estiver agarrado ou pendurado.");
		return Plugin_Handled;
	}

	float fDestPos[3], fDestAng[3];
	vGetSafeDestination(iClient, fDestPos, fDestAng);

	int iMoved = 0;
	for (int i = 1; i <= MaxClients; i++)
	{
		if (i == iClient || !bIsAliveSurvivor(i))
			continue;
		if (bIsPlayerPinnedOrHanging(i))
			continue;

		vSafeTeleportEntity(i, fDestPos, fDestAng);
		iMoved++;
	}

	if (iMoved == 0)
	{
		PrintToChat(iClient, "\x04[TP]\x01 Nenhum outro sobrevivente vivo disponivel para puxar.");
		return Plugin_Handled;
	}

	g_fLastTpTime[iClient] = GetGameTime();
	PrintToChatAll("\x04[TP]\x03 %N\x01 puxou \x04%d\x01 sobrevivente(s) para sua posicao!", iClient, iMoved);
	return Plugin_Handled;
}

public Action Command_Stuck(int iClient, int iArgs)
{
	if (!bCanUseCommand(iClient))
		return Plugin_Handled;

	int iBestTarget = 0;
	float fBestDist = 99999999.0;
	float fMyPos[3], fOtherPos[3];
	GetClientAbsOrigin(iClient, fMyPos);

	// Prioriza sobreviventes humanos vivos em pe no chao; fallback para qualquer sobrevivente vivo
	for (int iPass = 0; iPass < 2 && iBestTarget == 0; iPass++)
	{
		for (int i = 1; i <= MaxClients; i++)
		{
			if (i == iClient || !bIsAliveSurvivor(i))
				continue;
			if (bIsPlayerPinnedOrHanging(i))
				continue;

			if (iPass == 0)
			{
				if (IsFakeClient(i) || bIsIncapacitated(i) || !(GetEntityFlags(i) & FL_ONGROUND))
					continue;
			}

			GetClientAbsOrigin(i, fOtherPos);
			float fDist = GetVectorDistance(fMyPos, fOtherPos);
			if (fDist < fBestDist)
			{
				fBestDist = fDist;
				iBestTarget = i;
			}
		}
	}

	if (iBestTarget <= 0)
	{
		PrintToChat(iClient, "\x04[TP]\x01 Nenhum colega vivo disponivel para desbugar agora.");
		return Plugin_Handled;
	}

	vExecuteTeleport(iClient, iBestTarget, iClient);
	return Plugin_Handled;
}

void vShowTargetMenu(int iClient, bool bBringMode)
{
	Menu hMenu = new Menu(bBringMode ? MenuHandler_TpHere : MenuHandler_TpTo);
	hMenu.SetTitle(bBringMode ? "Puxar qual sobrevivente ate voce?" : "Teleportar ate qual sobrevivente?");

	int iCount = 0;
	for (int i = 1; i <= MaxClients; i++)
	{
		if (i == iClient || !bIsAliveSurvivor(i))
			continue;

		char szUserId[16], szLabel[96];
		IntToString(GetClientUserId(i), szUserId, sizeof(szUserId));
		FormatEx(szLabel, sizeof(szLabel), "%N%s", i, IsFakeClient(i) ? " [BOT]" : "");
		hMenu.AddItem(szUserId, szLabel);
		iCount++;
	}

	if (iCount == 0)
	{
		delete hMenu;
		PrintToChat(iClient, "\x04[TP]\x01 Nenhum outro sobrevivente vivo encontrado.");
		return;
	}

	hMenu.ExitButton = true;
	hMenu.Display(iClient, 20);
}

int MenuHandler_TpTo(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szUserId[16];
		if (hMenu.GetItem(iItem, szUserId, sizeof(szUserId)))
		{
			int iTarget = GetClientOfUserId(StringToInt(szUserId));
			if (bIsAliveSurvivor(iTarget))
				vExecuteTeleport(iClient, iTarget, iClient);
			else
				PrintToChat(iClient, "\x04[TP]\x01 Esse sobrevivente nao esta mais disponivel.");
		}
	}
	else if (eAction == MenuAction_End)
	{
		delete hMenu;
	}
	return 0;
}

int MenuHandler_TpHere(Menu hMenu, MenuAction eAction, int iClient, int iItem)
{
	if (eAction == MenuAction_Select)
	{
		char szUserId[16];
		if (hMenu.GetItem(iItem, szUserId, sizeof(szUserId)))
		{
			int iTarget = GetClientOfUserId(StringToInt(szUserId));
			if (bIsAliveSurvivor(iTarget))
				vExecuteTeleport(iTarget, iClient, iClient);
			else
				PrintToChat(iClient, "\x04[TP]\x01 Esse sobrevivente nao esta mais disponivel.");
		}
	}
	else if (eAction == MenuAction_End)
	{
		delete hMenu;
	}
	return 0;
}

void vExecuteTeleport(int iMover, int iDestination, int iCaller)
{
	if (!bIsAliveSurvivor(iMover) || !bIsAliveSurvivor(iDestination))
		return;

	if (bIsCooldownActive(iCaller))
		return;

	if (bIsPlayerPinnedOrHanging(iMover))
	{
		PrintToChat(iCaller, "\x04[TP]\x01 Nao e possivel teleportar \x03%N\x01 enquanto estiver agarrado ou pendurado.", iMover);
		return;
	}

	if (bIsPlayerPinnedOrHanging(iDestination))
	{
		PrintToChat(iCaller, "\x04[TP]\x01 Nao e possivel usar \x03%N\x01 como destino enquanto estiver agarrado ou pendurado.", iDestination);
		return;
	}

	float fDestPos[3], fDestAng[3];
	vGetSafeDestination(iDestination, fDestPos, fDestAng);
	vSafeTeleportEntity(iMover, fDestPos, fDestAng);

	g_fLastTpTime[iCaller] = GetGameTime();

	if (iMover == iCaller)
		PrintToChatAll("\x04[TP]\x03 %N\x01 teleportou ate\x03 %N\x01.", iMover, iDestination);
	else
		PrintToChatAll("\x04[TP]\x03 %N\x01 puxou\x03 %N\x01 para sua posicao.", iCaller, iMover);
}

void vGetSafeDestination(int iDestination, float fPos[3], float fAng[3])
{
	GetClientAbsOrigin(iDestination, fPos);
	GetClientEyeAngles(iDestination, fAng);
	fAng[0] = 0.0;
	fAng[2] = 0.0;
	fPos[2] += 8.0;
}

void vSafeTeleportEntity(int iClient, const float fPos[3], const float fAng[3])
{
	// Garante desparentamento seguro caso o jogador estivesse em emote/entidade parentada
	if (GetEntPropEnt(iClient, Prop_Data, "m_hMoveParent") != -1)
	{
		AcceptEntityInput(iClient, "ClearParent");
		SetEntProp(iClient, Prop_Send, "m_fEffects", 0);
		SetEntityMoveType(iClient, MOVETYPE_WALK);
	}

	// Zera velocidade de queda para evitar morte por dano de queda ao resgatar alguem fora do mapa
	if (HasEntProp(iClient, Prop_Send, "m_flFallVelocity"))
		SetEntPropFloat(iClient, Prop_Send, "m_flFallVelocity", 0.0);

	float fZeroVel[3] = { 0.0, 0.0, 0.0 };
	TeleportEntity(iClient, fPos, fAng, fZeroVel);
}

int iFindSurvivorByName(int iExcludeClient, const char[] szPattern)
{
	char szName[MAX_NAME_LENGTH];
	for (int i = 1; i <= MaxClients; i++)
	{
		if (i == iExcludeClient || !bIsAliveSurvivor(i))
			continue;
		GetClientName(i, szName, sizeof(szName));
		if (StrContains(szName, szPattern, false) != -1)
			return i;
	}
	return 0;
}

bool bCanUseCommand(int iClient)
{
	if (!g_cvEnabled.BoolValue)
		return false;

	if (iClient <= 0 || iClient > MaxClients || !IsClientInGame(iClient))
		return false;

	if (GetClientTeam(iClient) != L4D_TEAM_SURVIVOR || !IsPlayerAlive(iClient))
	{
		PrintToChat(iClient, "\x04[TP]\x01 Voce precisa estar vivo como sobrevivente para usar teleporte.");
		return false;
	}
	return true;
}

bool bIsCooldownActive(int iClient)
{
	float fCd = g_cvCooldown.FloatValue;
	if (fCd <= 0.0)
		return false;

	float fElapsed = GetGameTime() - g_fLastTpTime[iClient];
	if (g_fLastTpTime[iClient] > 0.0 && fElapsed < fCd)
	{
		PrintToChat(iClient, "\x04[TP]\x01 Aguarde \x03%.1fs\x01 antes do proximo teleporte.", fCd - fElapsed);
		return true;
	}
	return false;
}

bool bIsAliveSurvivor(int iClient)
{
	return (iClient > 0 && iClient <= MaxClients && IsClientInGame(iClient) && GetClientTeam(iClient) == L4D_TEAM_SURVIVOR && IsPlayerAlive(iClient));
}

bool bIsIncapacitated(int iClient)
{
	return (HasEntProp(iClient, Prop_Send, "m_isIncapacitated") && GetEntProp(iClient, Prop_Send, "m_isIncapacitated") != 0);
}

bool bIsPlayerPinnedOrHanging(int iClient)
{
	if (HasEntProp(iClient, Prop_Send, "m_isHangingFromLedge") && GetEntProp(iClient, Prop_Send, "m_isHangingFromLedge") != 0)
		return true;
	if (HasEntProp(iClient, Prop_Send, "m_tongueOwner") && GetEntPropEnt(iClient, Prop_Send, "m_tongueOwner") > 0)
		return true;
	if (HasEntProp(iClient, Prop_Send, "m_pounceAttacker") && GetEntPropEnt(iClient, Prop_Send, "m_pounceAttacker") > 0)
		return true;
	if (HasEntProp(iClient, Prop_Send, "m_jockeyAttacker") && GetEntPropEnt(iClient, Prop_Send, "m_jockeyAttacker") > 0)
		return true;
	if (HasEntProp(iClient, Prop_Send, "m_pummelAttacker") && GetEntPropEnt(iClient, Prop_Send, "m_pummelAttacker") > 0)
		return true;
	if (HasEntProp(iClient, Prop_Send, "m_carryAttacker") && GetEntPropEnt(iClient, Prop_Send, "m_carryAttacker") > 0)
		return true;
	return false;
}

bool bIsAdmin(int iClient)
{
	int iFlags = GetUserFlagBits(iClient);
	return ((iFlags & ADMFLAG_ROOT) != 0 || (iFlags & ADMFLAG_GENERIC) != 0);
}
