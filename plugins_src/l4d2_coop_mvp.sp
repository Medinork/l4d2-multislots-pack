/*  L4D2 Boss HP HUD (Tank/Witch) + Chapter Co-op MVP Stats
 *
 *  - Exibe barra de vida (HUD) de Tank e Witch ao causar dano SEM alterar a vida original.
 *  - Acompanha estatisticas do capitulo para 5-8 jogadores:
 *    SI mortos, zumbis comuns mortos, dano em Tank, revives e Fogo Amigo.
 *  - Exibe resumo MVP no fim do capitulo e sob demanda via /mvp (!mvp).
 */
#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>

#define PLUGIN_VERSION "1.0.0"
#define L4D_TEAM_SURVIVOR 2
#define L4D_TEAM_INFECTED 3
#define ZOMBIECLASS_TANK  8

ConVar g_cvShowBossHud;
ConVar g_cvShowMvpEnd;

int g_iTankMaxHp[MAXPLAYERS + 1];
int g_iTankDmgByClient[MAXPLAYERS + 1][MAXPLAYERS + 1];
float g_fLastHudUpdate[MAXPLAYERS + 1];

int g_iWitchMaxHp[2049];
float g_fLastWitchHud;

int g_iStatCI[MAXPLAYERS + 1];
int g_iStatSI[MAXPLAYERS + 1];
int g_iStatTankDmg[MAXPLAYERS + 1];
int g_iStatFF[MAXPLAYERS + 1];
int g_iStatRevives[MAXPLAYERS + 1];
bool g_bMvpAnnouncedThisRound;

public Plugin myinfo =
{
	name        = "[L4D2] Boss HP HUD & Co-op MVP",
	author      = "L4D2 Multislots Pack",
	description = "Exibe barra de vida (HUD) de Tank/Witch sem alterar o HP e mostra placar MVP no fim do capitulo (/mvp)",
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
	CreateConVar("l4d2_coop_mvp_version", PLUGIN_VERSION, "Versao do plugin Boss HP HUD & Co-op MVP", FCVAR_NOTIFY | FCVAR_DONTRECORD);
	g_cvShowBossHud = CreateConVar("l4d2_boss_hp_hud", "1", "1 = exibe barra de vida HUD ao causar dano em Tank/Witch (nao altera o HP)", FCVAR_NOTIFY, true, 0.0, true, 1.0);
	g_cvShowMvpEnd  = CreateConVar("l4d2_coop_mvp_auto", "1", "1 = exibe placar MVP automaticamente no fim do capitulo", FCVAR_NOTIFY, true, 0.0, true, 1.0);

	AutoExecConfig(false, "l4d2_coop_mvp");

	HookEvent("round_start", Event_RoundStart);
	HookEvent("map_transition", Event_ChapterEnd);
	HookEvent("finale_win", Event_ChapterEnd);
	HookEvent("tank_spawn", Event_TankSpawn);
	HookEvent("witch_spawn", Event_WitchSpawn);
	HookEvent("player_hurt", Event_PlayerHurt);
	HookEvent("infected_hurt", Event_InfectedHurt);
	HookEvent("infected_death", Event_InfectedDeath);
	HookEvent("player_death", Event_PlayerDeath);
	HookEvent("revive_success", Event_ReviveSuccess);

	RegConsoleCmd("sm_mvp", Command_Mvp, "Exibe o placar MVP atual do capitulo");
	RegConsoleCmd("sm_stats", Command_Mvp, "Exibe o placar MVP atual do capitulo");
}

public void OnMapStart()
{
	vResetAllStats();
}

public void OnClientDisconnect(int iClient)
{
	vResetClientStats(iClient);
}

public void Event_RoundStart(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	vResetAllStats();
}

public void Event_ChapterEnd(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	if (!g_cvShowMvpEnd.BoolValue || g_bMvpAnnouncedThisRound)
		return;

	g_bMvpAnnouncedThisRound = true;
	vPrintMvpSummary(0);
}

public void Event_TankSpawn(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	int iTank = GetClientOfUserId(hEvent.GetInt("userid"));
	if (iTank <= 0 || iTank > MaxClients || !IsClientInGame(iTank))
		return;

	int iHp = GetClientHealth(iTank);
	if (iHp <= 0)
		iHp = 4000;

	g_iTankMaxHp[iTank] = iHp;
	for (int i = 1; i <= MaxClients; i++)
		g_iTankDmgByClient[iTank][i] = 0;

	if (g_cvShowBossHud.BoolValue)
		PrintToChatAll("\x04[BOSS]\x01 Um \x03Tank\x01 apareceu! (\x04%d HP\x01)", iHp);
}

public void Event_WitchSpawn(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	int iWitch = hEvent.GetInt("witchid");
	if (iWitch > 0 && iWitch < sizeof(g_iWitchMaxHp) && IsValidEntity(iWitch))
	{
		int iHp = GetEntProp(iWitch, Prop_Data, "m_iHealth");
		g_iWitchMaxHp[iWitch] = (iHp > 0) ? iHp : 1000;
	}
}

public void Event_PlayerHurt(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	int iVictim   = GetClientOfUserId(hEvent.GetInt("userid"));
	int iAttacker = GetClientOfUserId(hEvent.GetInt("attacker"));
	int iDmg      = hEvent.GetInt("dmg_health");

	if (iVictim <= 0 || iVictim > MaxClients || !IsClientInGame(iVictim) || iDmg <= 0)
		return;

	int iVictimTeam = GetClientTeam(iVictim);

	// Fogo amigo entre sobreviventes humanos
	if (iVictimTeam == L4D_TEAM_SURVIVOR && iAttacker > 0 && iAttacker <= MaxClients && iAttacker != iVictim && IsClientInGame(iAttacker))
	{
		if (GetClientTeam(iAttacker) == L4D_TEAM_SURVIVOR && !IsFakeClient(iAttacker))
			g_iStatFF[iAttacker] += iDmg;
		return;
	}

	// Dano em Tank -> atualiza stats e HUD barra de vida
	if (iVictimTeam == L4D_TEAM_INFECTED && bIsTank(iVictim))
	{
		if (iAttacker > 0 && iAttacker <= MaxClients && IsClientInGame(iAttacker) && GetClientTeam(iAttacker) == L4D_TEAM_SURVIVOR)
		{
			g_iStatTankDmg[iAttacker] += iDmg;
			g_iTankDmgByClient[iVictim][iAttacker] += iDmg;
		}

		if (g_cvShowBossHud.BoolValue)
		{
			int iCurHp = GetClientHealth(iVictim);
			if (iCurHp < 0) iCurHp = 0;
			if (g_iTankMaxHp[iVictim] < iCurHp + iDmg)
				g_iTankMaxHp[iVictim] = iCurHp + iDmg;

			float fNow = GetGameTime();
			if (fNow - g_fLastHudUpdate[iVictim] >= 0.15 || iCurHp == 0)
			{
				g_fLastHudUpdate[iVictim] = fNow;
				vShowBossBarHud("TANK", iCurHp, g_iTankMaxHp[iVictim]);
			}
		}
	}
}

public void Event_InfectedHurt(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	if (!g_cvShowBossHud.BoolValue)
		return;

	int iEnt = hEvent.GetInt("entityid");
	if (iEnt <= MaxClients || iEnt >= sizeof(g_iWitchMaxHp) || !IsValidEntity(iEnt))
		return;

	char szClass[32];
	GetEntityClassname(iEnt, szClass, sizeof(szClass));
	if (!StrEqual(szClass, "witch"))
		return;

	int iDmg = hEvent.GetInt("amount");
	int iCurHp = GetEntProp(iEnt, Prop_Data, "m_iHealth") - iDmg;
	if (iCurHp < 0) iCurHp = 0;
	if (g_iWitchMaxHp[iEnt] <= 0 || g_iWitchMaxHp[iEnt] < iCurHp + iDmg)
		g_iWitchMaxHp[iEnt] = (iCurHp + iDmg > 1000) ? (iCurHp + iDmg) : 1000;

	float fNow = GetGameTime();
	if (fNow - g_fLastWitchHud >= 0.15 || iCurHp == 0)
	{
		g_fLastWitchHud = fNow;
		vShowBossBarHud("WITCH", iCurHp, g_iWitchMaxHp[iEnt]);
	}
}

public void Event_InfectedDeath(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	int iAttacker = GetClientOfUserId(hEvent.GetInt("attacker"));
	if (iAttacker > 0 && iAttacker <= MaxClients && IsClientInGame(iAttacker) && GetClientTeam(iAttacker) == L4D_TEAM_SURVIVOR)
		g_iStatCI[iAttacker]++;
}

public void Event_PlayerDeath(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	int iVictim   = GetClientOfUserId(hEvent.GetInt("userid"));
	int iAttacker = GetClientOfUserId(hEvent.GetInt("attacker"));

	if (iVictim <= 0 || iVictim > MaxClients || !IsClientInGame(iVictim))
		return;

	if (GetClientTeam(iVictim) == L4D_TEAM_INFECTED)
	{
		if (iAttacker > 0 && iAttacker <= MaxClients && IsClientInGame(iAttacker) && GetClientTeam(iAttacker) == L4D_TEAM_SURVIVOR)
			g_iStatSI[iAttacker]++;

		if (bIsTank(iVictim))
			vAnnounceTankKiller(iVictim);
	}
}

public void Event_ReviveSuccess(Event hEvent, const char[] sName, bool bDontBroadcast)
{
	int iReviver = GetClientOfUserId(hEvent.GetInt("userid"));
	if (iReviver > 0 && iReviver <= MaxClients && IsClientInGame(iReviver) && GetClientTeam(iReviver) == L4D_TEAM_SURVIVOR)
		g_iStatRevives[iReviver]++;
}

public Action Command_Mvp(int iClient, int iArgs)
{
	vPrintMvpSummary(iClient);
	return Plugin_Handled;
}

void vShowBossBarHud(const char[] szBossName, int iCurHp, int iMaxHp)
{
	if (iMaxHp <= 0) iMaxHp = 1;
	float fPct = float(iCurHp) / float(iMaxHp);
	if (fPct < 0.0) fPct = 0.0;
	if (fPct > 1.0) fPct = 1.0;

	int iFilled = RoundToNearest(fPct * 20.0);
	char szBar[64];
	int iPos = 0;
	for (int i = 0; i < 20; i++)
		szBar[iPos++] = (i < iFilled) ? '|' : '.';
	szBar[iPos] = '\0';

	int iPctInt = RoundToNearest(fPct * 100.0);
	for (int i = 1; i <= MaxClients; i++)
	{
		if (IsClientInGame(i) && !IsFakeClient(i) && GetClientTeam(i) == L4D_TEAM_SURVIVOR)
			PrintHintText(i, "%s [%s] %d / %d HP (%d%%)", szBossName, szBar, iCurHp, iMaxHp, iPctInt);
	}
}

void vAnnounceTankKiller(int iTank)
{
	int iTopClient = 0;
	int iTopDmg = 0;
	int iTotalDmg = 0;

	for (int i = 1; i <= MaxClients; i++)
	{
		int d = g_iTankDmgByClient[iTank][i];
		iTotalDmg += d;
		if (d > iTopDmg && IsClientInGame(i))
		{
			iTopDmg = d;
			iTopClient = i;
		}
		g_iTankDmgByClient[iTank][i] = 0;
	}

	if (iTopClient > 0 && iTotalDmg > 0)
	{
		int iPct = RoundToNearest((float(iTopDmg) / float(iTotalDmg)) * 100.0);
		PrintToChatAll("\x04[TANK]\x01 Eliminado! Maior dano: \x03%N\x01 (\x04%d dmg\x01 / \x04%d%%\x01)", iTopClient, iTopDmg, iPct);
	}
	g_iTankMaxHp[iTank] = 0;
}

void vPrintMvpSummary(int iTargetClient)
{
	int iBestSI = 0, iBestCI = 0, iBestTank = 0, iBestRev = 0, iWorstFF = 0;

	for (int i = 1; i <= MaxClients; i++)
	{
		if (!IsClientInGame(i) || IsFakeClient(i))
			continue;
		if (g_iStatSI[i] > 0 && (iBestSI == 0 || g_iStatSI[i] > g_iStatSI[iBestSI]))
			iBestSI = i;
		if (g_iStatCI[i] > 0 && (iBestCI == 0 || g_iStatCI[i] > g_iStatCI[iBestCI]))
			iBestCI = i;
		if (g_iStatTankDmg[i] > 0 && (iBestTank == 0 || g_iStatTankDmg[i] > g_iStatTankDmg[iBestTank]))
			iBestTank = i;
		if (g_iStatRevives[i] > 0 && (iBestRev == 0 || g_iStatRevives[i] > g_iStatRevives[iBestRev]))
			iBestRev = i;
		if (g_iStatFF[i] > 0 && (iWorstFF == 0 || g_iStatFF[i] > g_iStatFF[iWorstFF]))
			iWorstFF = i;
	}

	vSendLine(iTargetClient, "\x04========== [ PLACAR MVP DO CAPITULO ] ==========");
	if (iBestSI > 0)
		vSendLine(iTargetClient, "\x04[MVP Especiais]\x03 %N\x01 - \x04%d\x01 infectados especiais", iBestSI, g_iStatSI[iBestSI]);
	if (iBestCI > 0)
		vSendLine(iTargetClient, "\x04[MVP Zumbis]\x03 %N\x01 - \x04%d\x01 zumbis comuns", iBestCI, g_iStatCI[iBestCI]);
	if (iBestTank > 0)
		vSendLine(iTargetClient, "\x04[Matador de Tank]\x03 %N\x01 - \x04%d\x01 de dano em Tank", iBestTank, g_iStatTankDmg[iBestTank]);
	if (iBestRev > 0)
		vSendLine(iTargetClient, "\x04[Anjo da Guarda]\x03 %N\x01 - \x04%d\x01 colegas revividos", iBestRev, g_iStatRevives[iBestRev]);
	if (iWorstFF > 0)
		vSendLine(iTargetClient, "\x04[Trofeu Fogo Amigo]\x03 %N\x01 - \x04%d\x01 de dano nos colegas!", iWorstFF, g_iStatFF[iWorstFF]);
	if (iBestSI == 0 && iBestCI == 0 && iBestTank == 0 && iBestRev == 0 && iWorstFF == 0)
		vSendLine(iTargetClient, "\x01Nenhuma estatistica registrada ainda neste capitulo.");
	vSendLine(iTargetClient, "\x04================================================");
}

void vSendLine(int iClient, const char[] szFmt, any ...)
{
	char szBuf[256];
	VFormat(szBuf, sizeof(szBuf), szFmt, 3);
	if (iClient == 0)
		PrintToChatAll("%s", szBuf);
	else if (IsClientInGame(iClient))
		PrintToChat(iClient, "%s", szBuf);
}

void vResetAllStats()
{
	g_bMvpAnnouncedThisRound = false;
	for (int i = 1; i <= MaxClients; i++)
		vResetClientStats(i);
	for (int i = 0; i < sizeof(g_iWitchMaxHp); i++)
		g_iWitchMaxHp[i] = 0;
}

void vResetClientStats(int iClient)
{
	g_iStatCI[iClient] = 0;
	g_iStatSI[iClient] = 0;
	g_iStatTankDmg[iClient] = 0;
	g_iStatFF[iClient] = 0;
	g_iStatRevives[iClient] = 0;
	g_iTankMaxHp[iClient] = 0;
	g_fLastHudUpdate[iClient] = 0.0;
	for (int j = 1; j <= MaxClients; j++)
		g_iTankDmgByClient[iClient][j] = 0;
}

bool bIsTank(int iClient)
{
	return (HasEntProp(iClient, Prop_Send, "m_zombieClass") && GetEntProp(iClient, Prop_Send, "m_zombieClass") == ZOMBIECLASS_TANK);
}
