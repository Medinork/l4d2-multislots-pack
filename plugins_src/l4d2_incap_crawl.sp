/*  L4D2 Incapped Crawl & Gear Transfer (8-Player Co-op QoL)
 *
 *  1) Rastejar Caido (Incapped Crawling):
 *     Permite ao sobrevivente incapacitado rastejar lentamente segurando WASD
 *     (com verificacao de colisao via TraceHull para nao atravessar paredes).
 *  2) Transferencia de Itens (Gear Transfer):
 *     Olhe para um colega proximo segurando um item (Kit, Desfibrilador,
 *     Molotov, Pipe Bomb, Bile, Pilulas, Adrenalina) e aperte R (Recarregar)
 *     ou digite /passar no chat para passar o item diretamente!
 */
#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>

#define PLUGIN_VERSION "1.0.0"
#define L4D_TEAM_SURVIVOR 2

ConVar g_cvCrawlEnable;
ConVar g_cvCrawlSpeed;
ConVar g_cvTransferEnable;
ConVar g_cvTransferRange;

float g_fLastCrawlTime[MAXPLAYERS + 1];
float g_fLastTransferTime[MAXPLAYERS + 1];

public Plugin myinfo =
{
	name        = "[L4D2] Incapped Crawl & Gear Transfer",
	author      = "L4D2 Multislots Pack",
	description = "Permite rastejar quando caido (WASD) e passar itens (Kit/Granadas/Pilulas) apertando R ou /passar",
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
	CreateConVar("l4d2_incap_crawl_version", PLUGIN_VERSION, "Versao do plugin Incapped Crawl & Gear Transfer", FCVAR_NOTIFY | FCVAR_DONTRECORD);
	g_cvCrawlEnable    = CreateConVar("l4d2_crawl_enable", "1", "1 = permite rastejar quando incapacitado segurando WASD", FCVAR_NOTIFY, true, 0.0, true, 1.0);
	g_cvCrawlSpeed     = CreateConVar("l4d2_crawl_speed", "45.0", "Velocidade de rastejo incapacitado (units/seg)", FCVAR_NOTIFY, true, 10.0, true, 150.0);
	g_cvTransferEnable = CreateConVar("l4d2_transfer_enable", "1", "1 = permite passar itens olhando para um colega e apertando R ou /passar", FCVAR_NOTIFY, true, 0.0, true, 1.0);
	g_cvTransferRange  = CreateConVar("l4d2_transfer_range", "180.0", "Distancia maxima para passar itens para um colega", FCVAR_NOTIFY, true, 60.0, true, 350.0);

	AutoExecConfig(false, "l4d2_incap_crawl");

	HookEvent("player_incapacitated", Event_PlayerIncap);

	RegConsoleCmd("sm_passar", Command_PassItem, "Passa o item atual na mao para o colega em que voce esta mirando");
	RegConsoleCmd("sm_pass", Command_PassItem, "Passa o item atual na mao para o colega em que voce esta mirando");
}

public void OnClientDisconnect(int iClient)
{
	g_fLastCrawlTime[iClient] = 0.0;
	g_fLastTransferTime[iClient] = 0.0;
}

public void Event_PlayerIncap(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	if (!g_cvCrawlEnable.BoolValue)
		return;
	int iClient = GetClientOfUserId(hEvent.GetInt("userid"));
	if (iClient > 0 && iClient <= MaxClients && IsClientInGame(iClient) && !IsFakeClient(iClient) && GetClientTeam(iClient) == L4D_TEAM_SURVIVOR)
		PrintHintText(iClient, "Voce caiu! Segure WASD para rastejar ate cobertura.");
}

public Action Command_PassItem(int iClient, int iArgs)
{
	if (!g_cvTransferEnable.BoolValue)
		return Plugin_Handled;
	if (iClient <= 0 || !IsClientInGame(iClient) || GetClientTeam(iClient) != L4D_TEAM_SURVIVOR || !IsPlayerAlive(iClient))
		return Plugin_Handled;

	if (!bTryTransferHeldItem(iClient, true))
		PrintToChat(iClient, "\x04[ITEM]\x01 Mire em um colega proximo segurando um kit, desfibrilador, arremessavel ou pilulas/adrenalina.");
	return Plugin_Handled;
}

public Action OnPlayerRunCmd(int iClient, int &iButtons, int &iImpulse, float fVel[3], float fAngles[3], int &iWeapon)
{
	if (iClient <= 0 || iClient > MaxClients || !IsClientInGame(iClient) || IsFakeClient(iClient))
		return Plugin_Continue;
	if (GetClientTeam(iClient) != L4D_TEAM_SURVIVOR || !IsPlayerAlive(iClient))
		return Plugin_Continue;

	// 1) Rastejar quando incapacitado
	if (g_cvCrawlEnable.BoolValue && bCanCrawlNow(iClient))
	{
		if (iButtons & (IN_FORWARD | IN_BACK | IN_MOVELEFT | IN_MOVERIGHT))
			vProcessCrawlStep(iClient, iButtons, fAngles);
		return Plugin_Continue;
	}

	// 2) Transferir item com tecla R (Recarregar) quando segurando item de suporte (slots 2, 3 ou 4)
	if (g_cvTransferEnable.BoolValue && (iButtons & IN_RELOAD))
	{
		float fNow = GetGameTime();
		if (fNow - g_fLastTransferTime[iClient] >= 0.75)
		{
			if (bTryTransferHeldItem(iClient, false))
				g_fLastTransferTime[iClient] = fNow;
		}
	}

	return Plugin_Continue;
}

bool bCanCrawlNow(int iClient)
{
	if (!HasEntProp(iClient, Prop_Send, "m_isIncapacitated") || GetEntProp(iClient, Prop_Send, "m_isIncapacitated") == 0)
		return false;
	if (HasEntProp(iClient, Prop_Send, "m_isHangingFromLedge") && GetEntProp(iClient, Prop_Send, "m_isHangingFromLedge") != 0)
		return false;
	if (HasEntProp(iClient, Prop_Send, "m_reviveOwner") && GetEntPropEnt(iClient, Prop_Send, "m_reviveOwner") > 0)
		return false;
	if (HasEntProp(iClient, Prop_Send, "m_tongueOwner") && GetEntPropEnt(iClient, Prop_Send, "m_tongueOwner") > 0)
		return false;
	if (HasEntProp(iClient, Prop_Send, "m_pounceAttacker") && GetEntPropEnt(iClient, Prop_Send, "m_pounceAttacker") > 0)
		return false;
	if (HasEntProp(iClient, Prop_Send, "m_jockeyAttacker") && GetEntPropEnt(iClient, Prop_Send, "m_jockeyAttacker") > 0)
		return false;
	if (HasEntProp(iClient, Prop_Send, "m_pummelAttacker") && GetEntPropEnt(iClient, Prop_Send, "m_pummelAttacker") > 0)
		return false;
	if (!(GetEntityFlags(iClient) & FL_ONGROUND))
		return false;
	return true;
}

void vProcessCrawlStep(int iClient, int iButtons, const float fAngles[3])
{
	float fNow = GetGameTime();
	float fDelta = fNow - g_fLastCrawlTime[iClient];
	if (fDelta < 0.03)
		return;
	if (fDelta > 0.12)
		fDelta = 0.05;
	g_fLastCrawlTime[iClient] = fNow;

	float fYawAngles[3];
	fYawAngles[0] = 0.0;
	fYawAngles[1] = fAngles[1];
	fYawAngles[2] = 0.0;

	float fForward[3], fRight[3];
	GetAngleVectors(fYawAngles, fForward, fRight, NULL_VECTOR);

	float fMove[3] = { 0.0, 0.0, 0.0 };
	if (iButtons & IN_FORWARD)   AddVectors(fMove, fForward, fMove);
	if (iButtons & IN_BACK)      SubtractVectors(fMove, fForward, fMove);
	if (iButtons & IN_MOVERIGHT) AddVectors(fMove, fRight, fMove);
	if (iButtons & IN_MOVELEFT)  SubtractVectors(fMove, fRight, fMove);

	fMove[2] = 0.0;
	if (GetVectorLength(fMove) < 0.01)
		return;

	NormalizeVector(fMove, fMove);
	float fStepDist = g_cvCrawlSpeed.FloatValue * fDelta;
	ScaleVector(fMove, fStepDist);

	float fOrigin[3], fDest[3], fStepUp[3], fStepEnd[3];
	GetClientAbsOrigin(iClient, fOrigin);
	AddVectors(fOrigin, fMove, fDest);

	// Pequeno degrau de ate 12 units para subir calcadas/rampas, mas barrando paredes
	fStepUp = fOrigin;
	fStepUp[2] += 12.0;
	fStepEnd = fDest;
	fStepEnd[2] += 12.0;

	float fMins[3] = { -16.0, -16.0, 0.0 };
	float fMaxs[3] = {  16.0,  16.0, 36.0 };

	Handle hTrace = TR_TraceHullFilterEx(fStepUp, fStepEnd, fMins, fMaxs, MASK_PLAYERSOLID, TraceFilter_NoPlayers, iClient);
	bool bBlocked = TR_DidHit(hTrace);
	delete hTrace;
	if (bBlocked)
		return;

	// Projetar para o chao abaixo do destino (max 24 units para baixo)
	float fDownEnd[3];
	fDownEnd = fStepEnd;
	fDownEnd[2] -= 28.0;
	Handle hGround = TR_TraceHullFilterEx(fStepEnd, fDownEnd, fMins, fMaxs, MASK_PLAYERSOLID, TraceFilter_NoPlayers, iClient);
	if (TR_DidHit(hGround))
	{
		TR_GetEndPosition(fDest, hGround);
		delete hGround;
		TeleportEntity(iClient, fDest, NULL_VECTOR, NULL_VECTOR);
	}
	else
	{
		delete hGround;
	}
}

public bool TraceFilter_NoPlayers(int iEntity, int iContentsMask, any iIgnoreClient)
{
	if (iEntity == iIgnoreClient)
		return false;
	if (iEntity > 0 && iEntity <= MaxClients)
		return false;
	return true;
}

bool bTryTransferHeldItem(int iClient, bool bVerbose)
{
	int iWeapon = GetEntPropEnt(iClient, Prop_Send, "m_hActiveWeapon");
	if (iWeapon <= MaxClients || !IsValidEntity(iWeapon))
		return false;

	int iSlot = -1;
	for (int s = 2; s <= 4; s++)
	{
		if (GetPlayerWeaponSlot(iClient, s) == iWeapon)
		{
			iSlot = s;
			break;
		}
	}
	if (iSlot == -1)
		return false;

	int iTarget = GetClientAimTarget(iClient, true);
	if (iTarget <= 0 || iTarget > MaxClients || iTarget == iClient || !IsClientInGame(iTarget))
		return false;
	if (GetClientTeam(iTarget) != L4D_TEAM_SURVIVOR || !IsPlayerAlive(iTarget))
		return false;

	float fPos1[3], fPos2[3];
	GetClientAbsOrigin(iClient, fPos1);
	GetClientAbsOrigin(iTarget, fPos2);
	if (GetVectorDistance(fPos1, fPos2) > g_cvTransferRange.FloatValue)
		return false;

	if (GetPlayerWeaponSlot(iTarget, iSlot) != -1)
	{
		if (bVerbose)
			PrintToChat(iClient, "\x04[ITEM]\x03 %N\x01 ja esta carregando um item nesse slot.", iTarget);
		return false;
	}

	char szClass[64], szNice[48];
	GetEntityClassname(iWeapon, szClass, sizeof(szClass));
	if (!bFormatItemName(szClass, szNice, sizeof(szNice)))
		return false;

	int iNewItem = GivePlayerItem(iTarget, szClass);
	if (iNewItem <= 0)
		return false;

	RemovePlayerItem(iClient, iWeapon);
	RemoveEntity(iWeapon);

	PrintToChat(iClient, "\x04[ITEM]\x01 Voce passou \x04%s\x01 para \x03%N\x01!", szNice, iTarget);
	if (!IsFakeClient(iTarget))
		PrintToChat(iTarget, "\x04[ITEM]\x03 %N\x01 passou \x04%s\x01 para voce!", iClient, szNice);

	return true;
}

bool bFormatItemName(const char[] szClass, char[] szOut, int iMaxLen)
{
	if (StrEqual(szClass, "weapon_first_aid_kit"))                { strcopy(szOut, iMaxLen, "Kit Medico"); return true; }
	if (StrEqual(szClass, "weapon_defibrillator"))                { strcopy(szOut, iMaxLen, "Desfibrilador"); return true; }
	if (StrEqual(szClass, "weapon_upgradepack_explosive"))        { strcopy(szOut, iMaxLen, "Municao Explosiva"); return true; }
	if (StrEqual(szClass, "weapon_upgradepack_incendiary"))       { strcopy(szOut, iMaxLen, "Municao Incendiaria"); return true; }
	if (StrEqual(szClass, "weapon_molotov"))                      { strcopy(szOut, iMaxLen, "Molotov"); return true; }
	if (StrEqual(szClass, "weapon_pipe_bomb"))                    { strcopy(szOut, iMaxLen, "Pipe Bomb"); return true; }
	if (StrEqual(szClass, "weapon_vomitjar"))                     { strcopy(szOut, iMaxLen, "Bile de Boomer"); return true; }
	if (StrEqual(szClass, "weapon_pain_pills"))                   { strcopy(szOut, iMaxLen, "Pilulas"); return true; }
	if (StrEqual(szClass, "weapon_adrenaline"))                   { strcopy(szOut, iMaxLen, "Adrenalina"); return true; }
	return false;
}
