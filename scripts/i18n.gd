extends RefCounted
## Traduções do jogo. A chave é o próprio texto em português; o código usa T("TEXTO").
## Idiomas: pt (Brasil), en (EUA), es, fr, de. Textos com %d/%s mantêm os mesmos marcadores.

const LANGS := ["pt", "en", "es", "fr", "de"]
const LANG_NAMES := {"pt": "PORTUGUÊS", "en": "ENGLISH", "es": "ESPAÑOL", "fr": "FRANÇAIS", "de": "DEUTSCH"}

# pt: [en, es, fr, de]
const STR := {
	# menus
	"JOGAR": ["PLAY", "JUGAR", "JOUER", "SPIELEN"],
	"NOVO JOGO": ["NEW GAME", "NUEVO JUEGO", "NOUVELLE PARTIE", "NEUES SPIEL"],
	"MODO CHEFES": ["BOSS RUSH", "MODO JEFES", "MODE BOSS", "BOSS-MODUS"],
	"PLACAR": ["SCORES", "RÉCORDS", "SCORES", "BESTENLISTE"],
	"OPÇÕES": ["OPTIONS", "OPCIONES", "OPTIONS", "OPTIONEN"],
	"CRÉDITOS": ["CREDITS", "CRÉDITOS", "CRÉDITS", "CREDITS"],
	"SAIR": ["QUIT", "SALIR", "QUITTER", "BEENDEN"],
	"MÚSICA": ["MUSIC", "MÚSICA", "MUSIQUE", "MUSIK"],
	"EFEITOS": ["SOUND FX", "EFECTOS", "EFFETS", "EFFEKTE"],
	"VIBRAÇÃO": ["VIBRATION", "VIBRACIÓN", "VIBRATION", "VIBRATION"],
	"IDIOMA": ["LANGUAGE", "IDIOMA", "LANGUE", "SPRACHE"],
	"VOLTAR": ["BACK", "VOLVER", "RETOUR", "ZURÜCK"],
	"CONTINUAR": ["RESUME", "CONTINUAR", "REPRENDRE", "WEITER"],
	"REINICIAR NÍVEL": ["RESTART LEVEL", "REINICIAR NIVEL", "RECOMMENCER", "LEVEL NEU STARTEN"],
	"MENU PRINCIPAL": ["MAIN MENU", "MENÚ PRINCIPAL", "MENU PRINCIPAL", "HAUPTMENÜ"],
	"JOGAR DE NOVO": ["PLAY AGAIN", "JUGAR DE NUEVO", "REJOUER", "NOCHMAL SPIELEN"],
	"Nenhuma partida ainda": ["No games yet", "Aún no hay partidas", "Aucune partie pour l'instant", "Noch keine Spiele"],
	"MODO CHEFES  %06d": ["BOSS RUSH  %06d", "MODO JEFES  %06d", "MODE BOSS  %06d", "BOSS-MODUS  %06d"],
	"   •   CHEFES %06d": ["   •   BOSSES %06d", "   •   JEFES %06d", "   •   BOSS %06d", "   •   BOSSE %06d"],
	"%dº": ["#%d", "%dº", "#%d", "%d."],
	"Efeitos sonoros: ElevenLabs": ["Sound effects: ElevenLabs", "Efectos de sonido: ElevenLabs", "Effets sonores : ElevenLabs", "Soundeffekte: ElevenLabs"],
	"Fonte: Orbitron (SIL OFL)": ["Font: Orbitron (SIL OFL)", "Fuente: Orbitron (SIL OFL)", "Police : Orbitron (SIL OFL)", "Schrift: Orbitron (SIL OFL)"],
	"Arte: assets do projeto": ["Art: project assets", "Arte: recursos del proyecto", "Art : ressources du projet", "Grafik: Projekt-Assets"],
	"Obrigado por jogar!": ["Thanks for playing!", "¡Gracias por jugar!", "Merci d'avoir joué !", "Danke fürs Spielen!"],
	# HUD e avisos
	"SCORE": ["SCORE", "PUNTOS", "SCORE", "PUNKTE"],
	"CHEFE": ["BOSS", "JEFE", "BOSS", "BOSS"],
	"NÍVEL": ["LEVEL", "NIVEL", "NIVEAU", "LEVEL"],
	"RECORDE %06d": ["BEST %06d", "RÉCORD %06d", "RECORD %06d", "REKORD %06d"],
	"SOLTE PARA LANÇAR": ["RELEASE TO LAUNCH", "SUELTA PARA LANZAR", "RELÂCHEZ POUR LANCER", "LOSLASSEN ZUM STARTEN"],
	"TOQUE PARA LANÇAR": ["TAP TO LAUNCH", "TOCA PARA LANZAR", "TOUCHEZ POUR LANCER", "TIPPEN ZUM STARTEN"],
	"arraste para mover a raquete": ["drag to move the paddle", "arrastra para mover la paleta", "glissez pour déplacer la raquette", "ziehen, um den Schläger zu bewegen"],
	"PAUSADO": ["PAUSED", "PAUSA", "PAUSE", "PAUSE"],
	"chefe %02d": ["boss %02d", "jefe %02d", "boss %02d", "Boss %02d"],
	"nível %02d": ["level %02d", "nivel %02d", "niveau %02d", "Level %02d"],
	"pontos %06d": ["score %06d", "puntos %06d", "score %06d", "Punkte %06d"],
	"CHEFE DERROTADO": ["BOSS DEFEATED", "JEFE DERROTADO", "BOSS VAINCU", "BOSS BESIEGT"],
	"toque para o chefe %02d": ["tap for boss %02d", "toca para el jefe %02d", "touchez pour le boss %02d", "tippen für Boss %02d"],
	"toque para o nível %02d": ["tap for level %02d", "toca para el nivel %02d", "touchez pour le niveau %02d", "tippen für Level %02d"],
	"NÍVEL COMPLETO": ["LEVEL COMPLETE", "NIVEL COMPLETADO", "NIVEAU TERMINÉ", "LEVEL GESCHAFFT"],
	"toque para enfrentar o chefe": ["tap to face the boss", "toca para enfrentar al jefe", "touchez pour affronter le boss", "tippen, um gegen den Boss anzutreten"],
	"toque para o próximo": ["tap for the next one", "toca para el siguiente", "touchez pour continuer", "tippen für das nächste"],
	"FIM DE JOGO": ["GAME OVER", "FIN DEL JUEGO", "FIN DE PARTIE", "SPIEL VORBEI"],
	"NOVO RECORDE!  %06d": ["NEW RECORD!  %06d", "¡NUEVO RÉCORD!  %06d", "NOUVEAU RECORD !  %06d", "NEUER REKORD!  %06d"],
	# popups
	"ARMA BÔNUS!": ["BONUS WEAPON!", "¡ARMA EXTRA!", "ARME BONUS !", "BONUSWAFFE!"],
	"BÔNUS +%d": ["BONUS +%d", "BONO +%d", "BONUS +%d", "BONUS +%d"],
	"BOLA PERDIDA": ["BALL LOST", "BOLA PERDIDA", "BALLE PERDUE", "BALL VERLOREN"],
	"-1 VIDA · FASE REINICIADA": ["-1 LIFE · LEVEL RESTARTED", "-1 VIDA · NIVEL REINICIADO", "-1 VIE · NIVEAU RELANCÉ", "-1 LEBEN · LEVEL NEU"],
	"RAQUETE %sx": ["PADDLE %sx", "PALETA %sx", "RAQUETTE %sx", "SCHLÄGER %sx"],
	" (MÁX)": [" (MAX)", " (MÁX)", " (MAX)", " (MAX)"],
	"EXPANDIR": ["EXPAND", "EXPANDIR", "AGRANDIR", "VERGRÖSSERN"],
	"ENCOLHER": ["SHRINK", "ENCOGER", "RÉTRÉCIR", "SCHRUMPFEN"],
	"TURBO! PONTOS x2": ["TURBO! POINTS x2", "¡TURBO! PUNTOS x2", "TURBO ! POINTS x2", "TURBO! PUNKTE x2"],
	"BOLA DESCONTROLADA!": ["RUNAWAY BALL!", "¡BOLA DESCONTROLADA!", "BALLE FOLLE !", "WILDER BALL!"],
	"RAQUETE CONGELADA!": ["FROZEN PADDLE!", "¡PALETA CONGELADA!", "RAQUETTE GELÉE !", "SCHLÄGER EINGEFROREN!"],
	"CÂMERA LENTA": ["SLOW MOTION", "CÁMARA LENTA", "RALENTI", "ZEITLUPE"],
	"CANHÃO PERMANENTE": ["PERMANENT CANNON", "CAÑÓN PERMANENTE", "CANON PERMANENT", "DAUERKANONE"],
	"LASER": ["LASER", "LÁSER", "LASER", "LASER"],
	"LASER DUPLO+": ["DOUBLE LASER+", "LÁSER DOBLE+", "LASER DOUBLE+", "DOPPELLASER+"],
	"LASER TRIPLO": ["TRIPLE LASER", "LÁSER TRIPLE", "LASER TRIPLE", "DREIFACHLASER"],
	"CANHÃO DE PLASMA": ["PLASMA CANNON", "CAÑÓN DE PLASMA", "CANON À PLASMA", "PLASMAKANONE"],
	"PLASMA PERDIDO": ["PLASMA LOST", "PLASMA PERDIDO", "PLASMA PERDU", "PLASMA VERLOREN"],
	"LASER PERDIDO": ["LASER LOST", "LÁSER PERDIDO", "LASER PERDU", "LASER VERLOREN"],
	"CANHÃO PERDIDO": ["CANNON LOST", "CAÑÓN PERDIDO", "CANON PERDU", "KANONE VERLOREN"],
	"RAQUETE MENOR": ["SMALLER PADDLE", "RAQUETA MÁS PEQUEÑA", "RAQUETTE RÉDUITE", "KLEINERER SCHLÄGER"],
	"BOLA DE FOGO": ["FIREBALL", "BOLA DE FUEGO", "BOULE DE FEU", "FEUERBALL"],
	"ÍMÃ": ["MAGNET", "IMÁN", "AIMANT", "MAGNET"],
	"ESCUDO": ["SHIELD", "ESCUDO", "BOUCLIER", "SCHILD"],
	"+1 VIDA": ["+1 LIFE", "+1 VIDA", "+1 VIE", "+1 LEBEN"],
	"MULTIBOLA": ["MULTIBALL", "MULTIBOLA", "MULTIBALLE", "MULTIBALL"],
	# chefes
	"TORRETA +300": ["TURRET +300", "TORRETA +300", "TOURELLE +300", "GESCHÜTZ +300"],
	"NÚCLEO EXPOSTO!": ["CORE EXPOSED!", "¡NÚCLEO EXPUESTO!", "NOYAU EXPOSÉ !", "KERN FREIGELEGT!"],
	"BLINDADO! DESTRUA AS TORRETAS": ["ARMORED! DESTROY THE TURRETS", "¡BLINDADO! DESTRUYE LAS TORRETAS", "BLINDÉ ! DÉTRUISEZ LES TOURELLES", "GEPANZERT! ZERSTÖRE DIE GESCHÜTZE"],
	"FASE %d — TORRETAS REPARADAS": ["PHASE %d — TURRETS REPAIRED", "FASE %d — TORRETAS REPARADAS", "PHASE %d — TOURELLES RÉPARÉES", "PHASE %d — GESCHÜTZE REPARIERT"],
	"FASE %d — ESCUDO ATIVADO": ["PHASE %d — SHIELD UP", "FASE %d — ESCUDO ACTIVADO", "PHASE %d — BOUCLIER ACTIVÉ", "PHASE %d — SCHILD AKTIV"],
	"CHEFE DESTRUÍDO +%d": ["BOSS DESTROYED +%d", "JEFE DESTRUIDO +%d", "BOSS DÉTRUIT +%d", "BOSS ZERSTÖRT +%d"],
	"LUTE!": ["FIGHT!", "¡LUCHA!", "COMBATTEZ !", "KÄMPFE!"],
	"⚠  ALERTA: CHEFE  ⚠": ["⚠  WARNING: BOSS  ⚠", "⚠  ALERTA: JEFE  ⚠", "⚠  ALERTE : BOSS  ⚠", "⚠  ACHTUNG: BOSS  ⚠"],
	"PREPARE-SE": ["GET READY", "PREPÁRATE", "PRÉPAREZ-VOUS", "MACH DICH BEREIT"],
	"BLINDADO": ["ARMORED", "BLINDADO", "BLINDÉ", "GEPANZERT"],
	"VULNERÁVEL": ["VULNERABLE", "VULNERABLE", "VULNÉRABLE", "VERWUNDBAR"],
	"NÚCLEO ORBITAL": ["ORBITAL CORE", "NÚCLEO ORBITAL", "NOYAU ORBITAL", "ORBITALKERN"],
	"NAVE-MÃE XEL'THAR": ["XEL'THAR MOTHERSHIP", "NAVE NODRIZA XEL'THAR", "VAISSEAU-MÈRE XEL'THAR", "XEL'THAR-MUTTERSCHIFF"],
	"CRUZADOR XEL'THAR": ["XEL'THAR CRUISER", "CRUCERO XEL'THAR", "CROISEUR XEL'THAR", "XEL'THAR-KREUZER"],
	# multijogador
	"MULTIJOGADOR": ["MULTIPLAYER", "MULTIJUGADOR", "MULTIJOUEUR", "MEHRSPIELER"],
	"CRIAR PARTIDA": ["HOST GAME", "CREAR PARTIDA", "CRÉER UNE PARTIE", "SPIEL ERSTELLEN"],
	"ENTRAR": ["JOIN", "UNIRSE", "REJOINDRE", "BEITRETEN"],
	"CANCELAR": ["CANCEL", "CANCELAR", "ANNULER", "ABBRECHEN"],
	"Mesma rede Wi-Fi": ["Same Wi-Fi network", "Misma red Wi-Fi", "Même réseau Wi-Fi", "Gleiches WLAN"],
	"PROCURANDO PARTIDAS": ["SEARCHING FOR GAMES", "BUSCANDO PARTIDAS", "RECHERCHE DE PARTIES", "SUCHE SPIELE"],
	"AGUARDANDO JOGADOR": ["WAITING FOR PLAYER", "ESPERANDO JUGADOR", "EN ATTENTE DU JOUEUR", "WARTE AUF SPIELER"],
	"SEU IP: %s": ["YOUR IP: %s", "TU IP: %s", "VOTRE IP : %s", "DEINE IP: %s"],
	"No outro aparelho: MULTIJOGADOR": ["On the other device: MULTIPLAYER", "En el otro dispositivo: MULTIJUGADOR", "Sur l'autre appareil : MULTIJOUEUR", "Am anderen Gerät: MEHRSPIELER"],
	"CONECTANDO": ["CONNECTING", "CONECTANDO", "CONNEXION", "VERBINDE"],
	"FALHA AO CONECTAR": ["CONNECTION FAILED", "ERROR DE CONEXIÓN", "ÉCHEC DE CONNEXION", "VERBINDUNG FEHLGESCHLAGEN"],
	"CONEXÃO PERDIDA": ["CONNECTION LOST", "CONEXIÓN PERDIDA", "CONNEXION PERDUE", "VERBINDUNG VERLOREN"],
	"VOCÊ": ["YOU", "TÚ", "VOUS", "DU"],
}


## Idioma do sistema (pt_BR → pt, en_US → en...). Fora dos suportados: inglês.
static func detect() -> String:
	var l := OS.get_locale_language()
	return l if l in LANGS else "en"


static func tr_str(s: String, lang: String) -> String:
	if lang == "pt" or not STR.has(s):
		return s
	return STR[s][LANGS.find(lang) - 1]
