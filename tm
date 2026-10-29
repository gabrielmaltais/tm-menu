#!/usr/bin/env bash
# tm - Menu tmux visuel pour Claude Code
#      Sessions et fenêtres en tableau, navigation avec les flèches ou le numéro.
#      Chaque session / fenêtre créée démarre automatiquement :
#          claude --remote-control "<projet>-<n>"
#
# Installation :
#   cp tm /usr/local/bin/tm && chmod +x /usr/local/bin/tm
#   Au premier lancement, tm demande où sont les projets (réglage dans ~/.config/tm/config).
# Raccourci (menu plein écran par-dessus ta session) :
#   lance "tm", puis appuie sur "t" pour installer Ctrl+b m

# ---------- Réglages ----------
CLAUDE_BIN="claude"      # commande de Claude Code
CLAUDE_OPTS="--remote-control"   # le nom "<projet>-<n>" est ajouté après

# ---------- Configuration (créée au premier lancement, modifiable avec la touche c) ----------
CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tm"
CONF_TM="$CONF_DIR/config"          # contient PROJETS_DIR (et peut redéfinir CLAUDE_BIN / CLAUDE_OPTS)
REGISTRE="$CONF_DIR/sessions"       # "session|dossier" : sessions à rouvrir après une coupure
PROJETS_DIR=""
VEILLE="oui"                        # oui | non : popup quand une autre fenêtre demande une approbation
BARRE="oui"                         # oui | non : barre d'onglets en haut (fenêtres de toutes les sessions)
REMOTE_MODE="toujours"              # toujours | jamais | demander (Remote Control à la création)
[ -f "$CONF_TM" ] && . "$CONF_TM"
PROJETS_DIR="${TM_PROJETS:-$PROJETS_DIR}"
[ -n "$FUSEAU" ] && export TZ="$FUSEAU"   # ex. FUSEAU=America/Toronto dans la config (sinon fuseau du système)

# ---------- Locale UTF-8 (alignement correct du tableau) ----------
case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in
    *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) ;;
    *) export LC_CTYPE=C.UTF-8 ;;
esac

# ---------- Couleurs ----------
RST=$'\e[0m'; BOLD=$'\e[1m'; DIM=$'\e[2m'; REV=$'\e[7m'
VERT=$'\e[32m'; JAUNE=$'\e[33m'; ROUGE=$'\e[31m'; CYAN=$'\e[36m'; GRIS=$'\e[90m'

# ---------- Langue : LANGUE=fr|en dans la config (défaut : d'après la locale) ----------
shopt -u patsub_replacement 2>/dev/null
[ -n "$LANGUE" ] || case "${LC_ALL:-$LANG}" in fr*) LANGUE=fr ;; *) LANGUE=en ;; esac
# t <texte français> [args…] : texte dans la langue choisie ; {1} {2}… sont remplacés par les arguments
declare -A EN=(
    ['  %s:%s — Claude ne tourne pas, rien à sauvegarder.\n']='  %s:%s — Claude is not running, nothing to save.\n'
    ['  %s:%s — consigne envoyée à Claude…\n']='  %s:%s — instructions sent to Claude…\n'
    ['  %sChaque session/fenêtre créée ici lance : %s %s <projet>-<n>%s\n']='  %sEach session/window created here runs: %s %s <project>-<n>%s\n'
    ['  %sRappel : appuie sur Ctrl+b, RELÂCHE, puis sur la touche suivante.%s\n']='  %sReminder: press Ctrl+b, RELEASE, then press the next key.%s\n'
    ['  '\''{1}'\'' n'\''existe pas. Le créer ? (o/N) ']='  '\''{1}'\'' does not exist. Create it? (y/N) '
    ['  Configuration annulée.']='  Setup cancelled.'
    ['  Dossier des projets (vide = annuler) : ']='  Projects folder (empty = cancel): '
    ['  Fiche · q = revenir · ↑↓ = défiler']='  Details · q = back · ↑↓ = scroll'
    ['  Nom (vide = annuler) : ']='  Name (empty = cancel): '
    ['  Nouveau nom de la fenêtre (vide = annuler) : ']='  New window name (empty = cancel): '
    ['  Nouveau nom de la session (vide = annuler) : ']='  New session name (empty = cancel): '
    ['  Numéro : {1}{2}{3}  (Entrée pour valider)']='  Number: {1}{2}{3}  (Enter to confirm)'
    ['  {1}Aucune session active. Appuie sur n pour en créer une.{2}']='  {1}No active session. Press n to create one.{2}'
    ['  {1}Aucune session active. n = nouvelle · r = rouvrir les {2} session(s) précédente(s).{3}']='  {1}No active session. n = new · r = reopen the {2} previous session(s).{3}'
    ['  {1}{2}◆ Claude · tmux{3}   {4}{5} session(s) · {6} fenêtre(s) · Remote : {7}{8}']='  {1}{2}◆ Claude · tmux{3}   {4}{5} session(s) · {6} window(s) · Remote: {7}{8}'
    ['  {1}{2}⚠ {3} demande(s) en attente de réponse{4} {5}— curseur sur la fenêtre : {6}{7}{8}a{9}{10} approuver · {11}{12}{13}d{14}{15} refuser · {16}{17}{18}↵{19}{20} y aller{21}']='  {1}{2}⚠ {3} request(s) waiting for an answer{4} {5}— cursor on the window: {6}{7}{8}a{9}{10} approve · {11}{12}{13}d{14}{15} deny · {16}{17}{18}↵{19}{20} go there{21}'
    ['  {1}… et {2} autre(s){3}']='  {1}… and {2} more{3}'
    ['  {1}▲ {2} de plus au-dessus{3}']='  {1}▲ {2} more above{3}'
    ['  {1}▼ {2} de plus en dessous{3}']='  {1}▼ {2} more below{3}'
    [' (c'\''est ta session actuelle)']=' (this is your current session)'
    [' (tmux < 3.2 : le menu s'\''ouvre dans une fenêtre dédiée)']=' (tmux < 3.2: the menu opens in a dedicated window)'
    [' (~{1} % de 200 k, estimation)']=' (~{1} % of 200 k, estimate)'
    [' Numéro : {1}{2}{3}']=' Number: {1}{2}{3}'
    [' {1}Aucune session. n = nouvelle{2}']=' {1}No session. n = new{2}'
    [' {1}{2}Fermer :{3} {4}']=' {1}{2}Close:{3} {4}'
    [' {1}{2}⚠ {3} en attente{4} {5}a oui · d non{6}']=' {1}{2}⚠ {3} waiting{4} {5}a yes · d no{6}'
    ['+ Nouveau projet']='+ New project'
    ['+ fenêtre']='+ window'
    ['+ session']='+ session'
    ['ACTIVITÉ']='ACTIVITY'
    ['Abandonné : fenêtre {1}:{2} laissée ouverte.']='Aborted: window {1}:{2} left open.'
    ['Activité']='Activity'
    ['Agrandir / réduire le panneau']='Zoom / unzoom the pane'
    ['Aide']='Help'
    ['Aide-mémoire tmux']='tmux cheat sheet'
    ['Alertes d'\''approbation : activées (popup quand une autre fenêtre demande une réponse).']='Approval alerts: on (popup when another window asks for an answer).'
    ['Alertes d'\''approbation : désactivées.']='Approval alerts: off.'
    ['Aller à la fenêtre n°']='Go to window no.'
    ['Annulé.']='Cancelled.'
    ['Approuvé dans {1}.']='Approved in {1}.'
    ['Arbre de toutes les sessions et fenêtres']='Tree of all sessions and windows'
    ['Aucune demande en attente dans {1}.']='No pending request in {1}.'
    ['Aucune session : crée-en une avec n.']='No session: create one with n.'
    ['Avec Remote Control']='With Remote Control'
    ['Barre d'\''onglets : activée. Ctrl+b puis le n° de l'\''onglet (1-9, 0 = 10) saute à la fenêtre, même dans une autre session.']='Tab bar: on. Ctrl+b then the tab number (1-9, 0 = 10) jumps to that window, even in another session.'
    ['Barre d'\''onglets : désactivée (réglages tmux d'\''origine remis).']='Tab bar: off (original tmux settings restored).'
    ['Bloc incomplet dans {1} (marqueur de fin absent) : corrige-le à la main.']='Incomplete block in {1} (end marker missing): fix it by hand.'
    ['CONVERSATION (la plus récente du dossier)']='CONVERSATION (most recent in the folder)'
    ['Caractères interdits dans un nom : . : |']='Characters not allowed in a name: . : |'
    ['Changer de panneau']='Switch pane'
    ['Choisir une conversation']='Pick a conversation'
    ['Choisis un projet']='Pick a project'
    ['Claude tourne déjà ici ({1}) : continuer le déconnecterait']='Claude is already running here ({1}): continuing would disconnect it'
    ['Claude travaille encore dans {1}:{2} : attends qu'\''il ait fini.']='Claude is still working in {1}:{2}: wait until it is done.'
    ['Commande inconnue '\''{1}'\'' dans {2}:{3} : fenêtre laissée ouverte.']='Unknown command '\''{1}'\'' in {2}:{3}: window left open.'
    ['Commit + push du projet de '\''{1}'\'' ?']='Commit + push the '\''{1}'\'' project?'
    ['Commit fait mais pas poussé ({1}) : fenêtre laissée ouverte.']='Committed but not pushed ({1}): window left open.'
    ['Continuer la conversation']='Continue the conversation'
    ['Créée']='Created'
    ['Ctrl+b  0 à 9']='Ctrl+b  0 to 9'
    ['Ctrl+b  flèches']='Ctrl+b  arrows'
    ['Demande non reconnue dans {1} : réponds directement dans la fenêtre (Entrée).']='Request not recognised in {1}: answer directly in the window (Enter).'
    ['Des fichiers ne sont pas commités dans {1} : fenêtre laissée ouverte.']='Uncommitted files in {1}: window left open.'
    ['Dossier']='Folder'
    ['Dossier des projets']='Projects folder'
    ['Dossier des projets : {1}']='Projects folder: {1}'
    ['Dossier introuvable : {1}']='Folder not found: {1}'
    ['Détacher (tout continue en arrière-plan)']='Detach (everything keeps running in the background)'
    ['FENÊTRES']='WINDOWS'
    ['Fais un commit de tout le travail en cours avec un message clair, puis git push. {1} Si le push échoue, explique pourquoi. Réponds FINI.']='Commit all the current work with a clear message, then git push. {1} If the push fails, explain why. Reply DONE.'
    ['Fait pour la session '\''{1}'\''.']='Done for session '\''{1}'\''.'
    ['Fait pour {1}:{2}.']='Done for {1}:{2}.'
    ['Fenêtre']='Window'
    ['Fenêtre '\''{1}'\'' déjà fermée.']='Window '\''{1}'\'' already closed.'
    ['Fenêtre '\''{1}'\'' fermée.']='Window '\''{1}'\'' closed.'
    ['Fenêtre : notes + push']='Window: notes + push'
    ['Fenêtre : notes seules']='Window: notes only'
    ['Fenêtre : sans sauver']='Window: without saving'
    ['Fenêtre renommée en '\''{1}'\''.']='Window renamed to '\''{1}'\''.'
    ['Fenêtre suivante / précédente']='Next / previous window'
    ['Fermer']='Close'
    ['  Espace = épingler / retirer la fenêtre dans la barre (★) · • = session']='  Space = pin / unpin the window in the bar (★) · • = session'
    ['Session '\''{1}'\'' : fenêtres retirées de la barre.']='Session '\''{1}'\'': windows removed from the bar.'
    ['Session '\''{1}'\'' : fenêtres épinglées dans la barre.']='Session '\''{1}'\'': windows pinned to the bar.'
    ['Fenêtre '\''{1}'\'' retirée de la barre.']='Window '\''{1}'\'' removed from the bar.'
    ['Fenêtre '\''{1}'\'' épinglée dans la barre.']='Window '\''{1}'\'' pinned to the bar.'
    ['Fermer fenêtre : notes seules']='Close window: notes only'
    ['Fermer fenêtre : notes + push']='Close window: notes + push'
    ['Fermer fenêtre : sans sauver']='Close window: without saving'
    ['Fermer session : notes + push']='Close session: notes + push'
    ['Fermer session : sans sauver']='Close session: without saving'
    ['Fermer tout']='Close everything'
    ['Fermeture de {1} lancée : elle se déroule dans la fenêtre, tu peux continuer ailleurs.']='Closing {1} started: it runs in the window, you can keep working elsewhere.'
    ['Fermeture déjà en cours pour {1}.']='Closing already in progress for {1}.'
    ['Fermer : fenêtre {1} (session {2})']='Close: window {1} (session {2})'
    ['Fermer : session {1} ({2} fenêtre(s))']='Close: session {1} ({2} window(s))'
    ['Fermer la fenêtre '\''{1}'\'' de la session '\''{2}'\'' ?']='Close window '\''{1}'\'' of session '\''{2}'\''?'
    ['Fermer la fenêtre courante']='Close the current window'
    ['Fermer la session '\''{1}'\'' et tout ce qui y tourne{2} ?']='Close session '\''{1}'\'' and everything running in it{2}?'
    ['Fermer le panneau']='Close the pane'
    ['Fermer…']='Close…'
    ['Impossible d'\''écrire dans {1}']='Cannot write to {1}'
    ['Infos']='Info'
    ['Infos (fiche)']='Info (details)'
    ['Installé, mais erreur au rechargement : {1}']='Installed, but error on reload: {1}'
    ['La session '\''{1}'\'' existe déjà.']='Session '\''{1}'\'' already exists.'
    ['La session va être fermée. 1) Écris (ou mets à jour) le fichier {1}/NOTES.md avec l'\''essentiel pour reprendre plus tard : fait, reste à faire, décisions, fichiers touchés, points d'\''attention. 2) Fais un commit de tout le travail en cours avec un message clair, puis git push. {2} Si le push échoue, explique pourquoi. Réponds FINI quand tout est fait.']='The session is about to be closed. 1) Write (or update) the file {1}/NOTES.md with what is needed to resume later: done, to do, decisions, files touched, things to watch. 2) Commit all the current work with a clear message, then git push. {2} If the push fails, explain why. Reply DONE when everything is finished.'
    ['La session va être fermée. Écris (ou mets à jour) le fichier {1}/NOTES.md avec l'\''essentiel pour reprendre plus tard : ce qui est fait, ce qui reste à faire, décisions prises, fichiers touchés, points d'\''attention. Réponds FINI quand c'\''est écrit.']='The session is about to be closed. Write (or update) the file {1}/NOTES.md with what is needed to resume later: what is done, what is left, decisions made, files touched, things to watch. Reply DONE when it is written.'
    ['Le projet '\''{1}'\'' existe déjà.']='Project '\''{1}'\'' already exists.'
    ['Liste des sessions (flèches + Entrée)']='Session list (arrows + Enter)'
    ['Modèle']='Model'
    ['NOTES.md n'\''a pas été écrit dans {1} : fenêtre laissée ouverte.']='NOTES.md was not written in {1}: window left open.'
    ['Ne commite jamais de secrets (.env, clés, jetons).']='Never commit secrets (.env, keys, tokens).'
    ['Nom']='Name'
    ['Nom de projet : lettres, chiffres, - et _ seulement.']='Project name: letters, digits, - and _ only.'
    ['Nouvelle conversation']='New conversation'
    ['Nouvelle fenêtre']='New window'
    ['Nouvelle fenêtre (sans Claude)']='New window (without Claude)'
    ['Nouvelle session']='New session'
    ['Ouvrir ce menu (à installer avec t)']='Open this menu (install with t)'
    ['PROJET']='PROJECT'
    ['Pas de fenêtre n° {1}']='No window no. {1}'
    ['Pas de fin détectée dans {1}:{2} (délai ou permission en attente) : fenêtre laissée ouverte.']='No end detected in {1}:{2} (timeout or permission pending): window left open.'
    ['Piloter à distance (téléphone, claude.ai)']='Control remotely (phone, claude.ai)'
    ['Place le curseur sur la fenêtre qui attend (ligne ├ └).']='Put the cursor on the waiting window (├ └ line).'
    ['Place le curseur sur une fenêtre (ligne ├ └) pour la rejoindre.']='Put the cursor on a window (├ └ line) to join it.'
    ['Plus aucune demande en attente dans {1}.']='No more pending request in {1}.'
    ['Période']='Period'
    ['Quitter']='Quit'
    ['Raccourci Ctrl+b m installé et actif.']='Ctrl+b m shortcut installed and active.'
    ['Raccourci installé (actif au prochain démarrage de tmux).']='Shortcut installed (active at the next tmux start).'
    ['Refuser (Échap) ?']='Deny (Esc)?'
    ['Refusé dans {1}.']='Denied in {1}.'
    ['Rejoindre']='Join'
    ['Rejoindre / n°']='Join / no.'
    ['Remote Control : {1} (appliqué aux prochaines sessions/fenêtres).']='Remote Control: {1} (applies to the next sessions/windows).'
    ['Renommer la fenêtre courante']='Rename the current window'
    ['Renommer la session courante']='Rename the current session'
    ['Rien à rouvrir.']='Nothing to reopen.'
    ['Rouvrir précédentes']='Reopen previous'
    ['Réglages']='Settings'
    ['Réglages…']='Settings…'
    ['Réponse envoyée dans {1}, mais la demande est toujours affichée.']='Answer sent in {1}, but the request is still displayed.'
    ['SESSION']='SESSION'
    ['SESSION / FENÊTRE']='SESSION / WINDOW'
    ['Sans Remote Control']='Without Remote Control'
    ['Sans sauver']='Without saving'
    ['Sauvegardé et fermé : fenêtre '\''{1}'\''.']='Saved and closed: window '\''{1}'\''.'
    ['Sauvegardé et fermé : session '\''{1}'\''.']='Saved and closed: session '\''{1}'\''.'
    ['Session '\''{1}'\'' fermée.']='Session '\''{1}'\'' closed.'
    ['Session : notes + push']='Session: notes + push'
    ['Session : sans sauver']='Session: without saving'
    ['Session précédente / suivante']='Previous / next session'
    ['Session renommée en '\''{1}'\''.']='Session renamed to '\''{1}'\''.'
    ['Touchez un réglage pour le changer']='Tap a setting to change it'
    ['Touchez une ligne · Échap = annuler']='Tap a line · Esc = cancel'
    ['Tout fermer']='Close all'
    ['Tout fermer : TOUTES les sessions et tout ce qui y tourne (Claude inclus) ?']='Close all: ALL sessions and everything running in them (Claude included)?'
    ['Toutes les sessions ont été fermées.']='All sessions have been closed.'
    ['UTILISATION GLOBALE (toutes les conversations)']='GLOBAL USAGE (all conversations)'
    ['Une conversation existe déjà dans ce dossier']='A conversation already exists in this folder'
    ['Une demande d'\''approbation attend une réponse dans {1}:{2} : réponds-y d'\''abord.']='An approval request is waiting for an answer in {1}:{2}: answer it first.'
    ['[non installé]']='[not installed]'
    ['[✔ installé]']='[✔ installed]'
    ['[✔ installé] t = mettre à jour']='[✔ installed] t = update'
    ['[✔ installé] à recharger']='[✔ installed] needs reload'
    ['\e[2J\e[H\n  %sBienvenue dans tm !%s Première utilisation : un seul réglage à faire.\n']='\e[2J\e[H\n  %sWelcome to tm!%s First run: just one setting to make.\n'
    ['\e[2J\e[H\n  %sNouveau projet%s\n\n']='\e[2J\e[H\n  %sNew project%s\n\n'
    ['\e[2J\e[H\n  %s⚠ Demande en attente%s  %s%s%s (session %s)\n\n']='\e[2J\e[H\n  %s⚠ Request waiting%s  %s%s%s (session %s)\n\n'
    ['\e[?25h\n  Où sont tes projets ? Chaque sous-dossier sera listé comme un projet.\n']='\e[?25h\n  Where are your projects? Each subfolder will be listed as a project.\n'
    ['\e[?25l\n  %s⚠ Approbation demandée%s  %s%s%s (session %s)\n\n']='\e[?25l\n  %s⚠ Approval requested%s  %s%s%s (session %s)\n\n'
    ['\n  %s=== Aide-mémoire tmux ===%s\n']='\n  %s=== tmux cheat sheet ===%s\n'
    ['\n  %sArrêt de Claude…%s\n']='\n  %sStopping Claude…%s\n'
    ['\n  %sFenêtre de contexte%s  %s %% utilisé\n  %s\n  %s%s sur %s jetons%s\n']='\n  %sContext window%s  %s %% used\n  %s\n  %s%s of %s tokens%s\n'
    ['\n  %sLimite hebdomadaire%s  %s %% utilisé\n  %s\n  %sRéinitialisation : %s %s%s\n']='\n  %sWeekly limit%s  %s %% used\n  %s\n  %sResets: %s %s%s\n'
    ['\n  %sSession actuelle : pas encore de données (apparaît après la prochaine réponse de Claude).%s\n']='\n  %sCurrent session: no data yet (appears after the next Claude reply).%s\n'
    ['\n  %sSession actuelle%s  %s %% utilisé\n  %s\n  %sRéinitialisation dans %d h %02d min%s\n']='\n  %sCurrent session%s  %s %% used\n  %s\n  %sResets in %d h %02d min%s\n'
    ['\n  %sSélectionne une fenêtre (ligne ├ └) puis i pour les détails de sa conversation.%s\n']='\n  %sSelect a window (├ └ line) then i for its conversation details.%s\n'
    ['\n  %s[ p ] Plus de détails%s    %s[ q ] Fermer%s\n']='\n  %s[ p ] More details%s    %s[ q ] Close%s\n'
    ['\n  %s◆ Fiche · fenêtre %s%s%s (session %s)%s\n']='\n  %s◆ Details · window %s%s%s (session %s)%s\n'
    ['\n  %s◆ Fiche · session %s%s\n']='\n  %s◆ Details · session %s%s\n'
    ['\n  Appuie sur une touche pour revenir au menu...']='\n  Press any key to return to the menu...'
    ['\n  Appuie sur une touche… ']='\n  Press any key… '
    ['\r  %s⏳ Réponse possible dans %s s — les touches sont ignorées%s\e[K']='\r  %s⏳ Answer possible in %s s — keys are ignored%s\e[K'
    ['\r  Claude travaille… %ss  (Échap = abandonner)\e[K']='\r  Claude is working… %ss  (Esc = abort)\e[K'
    ['\r\e[K  %sa%s approuver · %sd%s refuser · %s↵%s aller dans la fenêtre · %sÉchap%s ignorer ']='\r\e[K  %sa%s approve · %sd%s deny · %s↵%s go to the window · %sEsc%s dismiss '
    ['attachée']='attached'
    ['aucune conversation enregistrée']='no recorded conversation'
    ['branche {1} · {2} fichier(s) modifié(s)/non suivi(s){3}']='branch {1} · {2} modified/untracked file(s){3}'
    ['conseillé']='recommended'
    ['dossier vide']='empty folder'
    ['détachée']='detached'
    ['le {1} · {2} fenêtre(s) · {3} client(s) attaché(s)']='on {1} · {2} window(s) · {3} attached client(s)'
    ['pas un dépôt git']='not a git repository'
    ['pid {1} · démarré il y a {2} · mémoire {3} Mo']='pid {1} · started {2} ago · memory {3} MB'
    ['présent (modifié le {1})']='present (modified {1})'
    ['sans fermer']='without closing'
    ['session {1}']='session {1}'
    ['toutes les sessions']='all sessions'
    ['{1} message(s) · {2} appel(s) au modèle']='{1} message(s) · {2} model call(s)'
    ['{1} n'\''est pas un dépôt git.']='{1} is not a git repository.'
    ['{1} session(s) rouverte(s).']='{1} session(s) reopened.'
    ['{1} tokens{2} · sorties cumulées {3}']='{1} tokens{2} · cumulative output {3}'
    ['{1} · créée le {2} · {3} fenêtre(s) · {4} client(s)']='{1} · created {2} · {3} window(s) · {4} client(s)'
    ['{1} · session {2}']='{1} · session {2}'
    ['{1}[✔ installé]{2}{3} t = mettre à jour{4}']='{1}[✔ installed]{2}{3} t = update{4}'
    ['{1}[✔ installé]{2}{3} à recharger{4}']='{1}[✔ installed]{2}{3} needs reload{4}'
    ['{1}tmux n'\''est pas installé.{2} Installe-le avec : apt install tmux']='{1}tmux is not installed.{2} Install it with: apt install tmux'
    ['ÉTAT']='STATE'
    ['Échanges']='Exchanges'
    ['Échap']='Esc'
    ['Échec de la création de la fenêtre.']='Failed to create the window.'
    ['Échec de la création de la session.']='Failed to create the session.'
    ['Échec du renommage.']='Rename failed.'
    ['État']='State'
    ['↑↓ choisir · ↵ valider · touche = raccourci · Échap = annuler']='↑↓ choose · ↵ confirm · key = shortcut · Esc = cancel'
    ['● ici']='● here'
    ['✎ Idées, sans projet']='✎ Ideas, no project'
    ['travaille']='working'
    ['attente']='waiting'
    ['approbation']='approval'
    ['La session va être fermée. 1) Écris (ou mets à jour) le fichier {1}/NOTES.md avec l'\''essentiel pour reprendre plus tard : fait, reste à faire, décisions, fichiers touchés, points d'\''attention. 2) Fais un commit de tout le travail avec un message clair, puis git push. {2} Si le push échoue, explique pourquoi. Réponds FINI.']='The session is about to be closed. 1) Write (or update) the file {1}/NOTES.md with what is needed to resume later: done, to do, decisions, files touched, things to watch. 2) Commit all the work with a clear message, then git push. {2} If the push fails, explain why. Reply DONE.'
    ['toujours']='always'
    ['jamais']='never'
    ['demander']='ask'
    ['oui']='yes'
    ['non']='no'
    ['Notes seules']='Notes only'
    ['Notes + push']='Notes + push'
    ['Retour']='Back'
    ['Commit+push']='Commit+push'
    ['Commit+push seul']='Commit+push only'
    ['Renommer']='Rename'
    ['Rouvrir']='Reopen'
    ['Approuver (option 1 : Yes) ?']='Approve (option 1: Yes)?'
    ['Raccourci Ctrl+b m']='Ctrl+b m shortcut'
    ['Barre d'\''onglets']='Tab bar'
    ['Alertes d'\''approbation']='Approval alerts'
    ['Commit + push seul']='Commit + push only'
    ['sans conversation']='no conversation'
    ['j']='d'
    ['f']='w'
    ['Sem']='Week'
    ['onglet']='tab'
    ['fen']='win'
    ['en attente']='waiting'
    ['Langue / Language']='Langue / Language'
    ['Langue changée : {1}']='Language changed: {1}'
    ['Dernier commit']='Last commit'
    ['Commande']='Command'
    ['Titre']='Title'
    ['Remplissage']='Fill'
    ['Outils']='Tools'
    ['Processus']='Process'
    ['aucun']='none'
    ['absent']='missing'
    ['n° {1} · {2} · {3} panneau(x) · {4}']='no. {1} · {2} · {3} pane(s) · {4}'
    ['il y a {1}']='{1} ago'
    ['\e[2J\e[H\n  %s◆ Utilisation%s\n']='\e[2J\e[H\n  %s◆ Usage%s\n'
    ['PANNEAUX']='PANES'
    ['Diviser gauche / droite']='Split left / right'
    ['Diviser haut / bas']='Split top / bottom'
    ['Contexte']='Context'
)
t() {
    local s="$1" i=1 a
    shift
    [ "$LANGUE" = en ] && s="${EN[$s]:-$s}"
    for a; do s="${s//\{$i\}/$a}"; i=$((i + 1)); done
    printf '%s' "$s"
}

# ---------- Constantes ----------
SCRIPT="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "$0")"
CONF="$HOME/.tmux.conf"
M_DEBUT="# >>> tm-menu >>>"
M_FIN="# <<< tm-menu <<<"

if ! command -v tmux >/dev/null 2>&1; then
    echo "$(t '{1}tmux n'\''est pas installé.{2} Installe-le avec : apt install tmux' "${ROUGE}" "${RST}")"
    exit 1
fi

trap 'printf "\e[?25h\e[?1000l\e[?1006l"' EXIT
trap 'exit 130' INT TERM

# ---------- État global ----------
APPR=()         # demandes d'approbation en attente : "session|index|fenêtre|texte"
declare -gA BTNROW=()   # ligne d'écran -> touches des 3 boutons du panneau (clic de souris)
declare -ga ROWLN=()    # ligne d'écran de chaque ligne du tableau
BTN_C1=0; BTN_X0=4
ITEMS=()        # "session|index|nom|fenêtre_active|clients_attachés"
declare -A PINNED   # "session:index" -> 1 : fenêtres épinglées dans la barre (option tmux @epingle)
CUR_S=""        # session où l'on se trouve (si lancé depuis tmux)
CUR_I=""        # fenêtre où l'on se trouve
SEL=0           # ligne sélectionnée
NUMBUF=""       # numéro en cours de saisie
MSG=""          # message affiché une fois sous le menu
ETAT_RAC=""     # texte de l'état du raccourci (mis en cache)
ETAT_PLAIN=""   # même texte, sans couleurs (pour calculer la largeur)
CELL=""
FIRST=1
MODE=""         # "" = menu normal ; "fermer" = le panneau du bas montre les options de fermeture
KEY=""
PAD=""
REP=""

# ---------- Utilitaires d'affichage ----------
LN=0            # n° de la ligne d'écran en cours de dessin (sert à savoir où l'on clique)
lg() { printf '%s\e[K\n' "$1"; LN=$(( LN + 1 )); }

# rep "─" 5  -> REP = "─────"
rep() { local s="" i; for ((i = 0; i < $2; i++)); do s+="$1"; done; REP="$s"; }

# padr "texte" largeur -> PAD = texte tronqué (avec …) ou complété d'espaces
padr() {
    local t="$1" w="$2"
    if (( ${#t} > w )); then t="${t:0:w-1}…"; fi
    printf -v PAD '%s%*s' "$t" $(( w - ${#t} )) ''
}

# acell <couleur> <touche> <libellé> <largeur> -> CELL = " [t] libellé" complété à la largeur
acell() {
    printf -v CELL ' %s[%s]%s %s%*s' "$1" "$2" "$RST" "$3" $(( $4 - ${#2} - 4 - ${#3} )) ''
}

# ---------- Données ----------
# etat_claude <session> <index> <commande_du_panneau> -> travaille | attente | —
# approbation_visible : stdin = contenu du panneau ; succès si un dialogue de permission est affiché EN BAS de l'écran
#   structure exigée : « 1. Yes » suivi (dans les 4 lignes) d'une option « N. No » — évite de confondre avec du texte cité
approbation_visible() {
    sed -E 's/[│┃]//g; s/^[[:space:]]+//; s/[[:space:]]+$//' | awk 'NF' | tail -n 15 | awk '
        /^(❯ *)?1\. (Yes|Oui)/ { f = NR }
        f && NR > f && NR <= f + 4 && /^(❯ *)?[0-9]\. (No|Non)/ { ok = 1 }
        END { exit !ok }'
}

etat_claude() {
    local txt
    case "$3" in
        claude|node|[0-9]*)   # Claude tourne
            txt=$(tmux capture-pane -p -t "=$1:$2" 2>/dev/null | grep -v '^[[:space:]]*$')   # sans lignes vides : le bas de l'écran peut être vide
            if approbation_visible <<< "$txt"; then
                echo approbation                                  # une demande attend une réponse
            elif tail -n 12 <<< "$txt" | grep -q 'esc to interrupt'; then
                echo travaille
            else echo attente; fi ;;
        *) echo "—" ;;
    esac
}

# extrait_lignes <session> <index> : les lignes de la demande en attente (sans cadres), une par ligne
extrait_lignes() {
    tmux capture-pane -p -t "=$1:$2" 2>/dev/null | grep -v '^[[:space:]]*$' | tail -n 30 | sed -E 's/[│╭╮╰╯─┃]//g; s/^[[:space:]]+//; s/[[:space:]]+$//' | awk 'NF {a[++n]=$0} /^(Do you want|Would you like)/ {q=n} /^(❯ *)?1\. (Yes|Oui)/ {o=n} END { m = q ? q : o; if (!m) m=n-5; s=m-3; if (s<1) s=1; e=m+6; if (e>n) e=n; for (i=s;i<=e;i++) print a[i] }'
}

# age_txt <secondes> -> "<1 min" | "5 min" | "3 h" | "2 j"
age_txt() {
    local d=$1
    if   (( d < 60 ));    then echo "<1 min"
    elif (( d < 3600 ));  then echo "$((d / 60)) min"
    elif (( d < 86400 )); then echo "$((d / 3600)) h"
    else echo "$((d / 86400)) $(t j)"; fi
}

# Ajoute la ligne « session » (résumé) puis ses fenêtres à ITEMS
# Format : session|index|fenêtre|active|attachée|activité|claude|type(S=session, W=fenêtre)
_vider_session() {
    [ -n "$_PS" ] || return
    ITEMS+=("$_PS|$_PI|$_PW|1|$_PAT|$(age_txt $(( _NOW - _PMAX )))|$_PCL|S")
    ITEMS+=("${_WL[@]}")
    _WL=()
}

charger() {
    ITEMS=(); APPR=(); PINNED=()
    local s i w a at ac cmd cl ex ep
    _WL=(); _PS=""; _NOW=$(date +%s)
    while IFS='|' read -r s i w a at ac cmd ep; do
        [ -n "$s" ] || continue
        [ -n "$ep" ] && PINNED["$s:$i"]=1
        ac=${ac:-$_NOW}
        if [ "$s" != "$_PS" ]; then
            _vider_session
            _PS="$s"; _PMAX=0; _PCL="—"; _PI=$i; _PW=$w
        fi
        (( ac > _PMAX )) && _PMAX=$ac
        [ "$a" = 1 ] && { _PI=$i; _PW=$w; }
        _PAT=$at
        cl=$(etat_claude "$s" "$i" "$cmd")
        case "$cl" in
            approbation) _PCL="approbation"
                ex=$(extrait_lignes "$s" "$i" | paste -sd' ' | sed 's/  */ /g')
                APPR+=("$s|$i|$w|$ex") ;;
            travaille) [ "$_PCL" = "approbation" ] || _PCL="travaille" ;;
            attente) case "$_PCL" in approbation|travaille) ;; *) _PCL="attente" ;; esac ;;
        esac
        _WL+=("$s|$i|$w|$a|$at|$(age_txt $(( _NOW - ac )))|$cl|W")
    done < <(tmux list-windows -a -F '#{session_name}|#{window_index}|#{window_name}|#{window_active}|#{session_attached}|#{window_activity}|#{pane_current_command}|#{@epingle}' 2>/dev/null)
    _vider_session

    CUR_S=""; CUR_I=""
    if [ -n "$TM_CUR" ]; then                       # imposé par le clic sur la barre : tmux ne sait pas quel client a cliqué
        IFS='|' read -r CUR_S CUR_I <<< "$TM_CUR"
    elif [ -n "$TMUX" ]; then
        IFS='|' read -r CUR_S CUR_I < <(tmux display-message -p '#{session_name}|#{window_index}' 2>/dev/null)
    fi
}

# Prochain nom de fenêtre pour une session : <session>-<n+1>
prochain_nom() {
    local s="$1" max=0 n suf
    while IFS= read -r n; do
        if [[ "$n" == "$s"-* ]]; then
            suf="${n#"$s"-}"
            if [[ "$suf" =~ ^[0-9]+$ ]] && (( 10#$suf > max )); then
                max=$((10#$suf))
            fi
        fi
    done < <(tmux list-windows -t "=$s" -F '#{window_name}' 2>/dev/null)
    echo "$s-$((max + 1))"
}

# Démarre Claude (avec Remote Control) dans une fenêtre : lancer_claude <id_fenêtre> <nom> [--continue|--resume]
# Le texte est tapé dans le shell de la fenêtre : si Claude se ferme, la fenêtre reste utilisable.
lancer_claude() {
    local cmd remote=1
    case "$REMOTE_MODE" in
        jamais) remote=0 ;;
        demander)
            if [ -z "$4" ]; then       # $4 non vide = pas de question (réouverture en lot)
                CH_K=(o n); CH_L=("$(t 'Avec Remote Control')" "$(t 'Sans Remote Control')"); CH_D=("" ""); CH_C=("" ""); CH_DEF=0
                dialogue "Remote Control ?" "$(t 'Piloter à distance (téléphone, claude.ai)')" || REPONSE=n
                [ "$REPONSE" = o ] || remote=0
            fi ;;
    esac
    # Sans --name, Claude invente un nom du genre « idees-6b » (session tmux + hasard). --name impose notre nom
    # (fenêtre + date/heure), visible dans le terminal, le sélecteur /resume et claude.ai : évite les doublons avec d'anciennes sessions mortes.
    local label
    label="$2 ($(date '+%d/%m %Hh%M'))"
    if (( remote )); then
        printf -v cmd '%s%s --name %q %s %q' "$CLAUDE_BIN" "${3:+ $3}" "$label" "$CLAUDE_OPTS" "$label"
    else
        printf -v cmd '%s%s --name %q' "$CLAUDE_BIN" "${3:+ $3}" "$label"
    fi
    tmux send-keys -t "$1" "$cmd" Enter
}

# Dossier où Claude range les conversations d'un projet
dossier_claude() { echo "$HOME/.claude/projects/${1//[^A-Za-z0-9]/-}"; }
a_conversation() { compgen -G "$(dossier_claude "$1")/*.jsonl" >/dev/null; }

# Sessions tmux où Claude tourne déjà dans ce dossier (« a, b » ou vide)
claude_ouvert_dans() {
    local s pth cmd out=""
    while IFS='|' read -r s pth cmd; do
        [ "$pth" = "$1" ] || continue
        case "$cmd" in claude|node|[0-9]*) out+="${out:+, }$s" ;; esac
    done < <(tmux list-panes -a -F '#{session_name}|#{pane_current_path}|#{pane_current_command}' 2>/dev/null)
    echo "$out"
}

# dialogue <titre> <note> : boîte de choix plein écran, au clavier (touche, flèches + Entrée) ET au toucher/souris (un appui sur
# la ligne = choix). Données : CH_K (clés) CH_L (libellés) CH_D (détail à droite) CH_C (couleur du détail) CH_DEF (ligne présélectionnée).
# Résultat : REPONSE = clé choisie ; code 1 = annulé (Échap).
dialogue() {
    local titre="$1" note="$2" n=${#CH_K[@]} sel=${CH_DEF:-0} start=0 rows cols w x0 A vis i pad iw lw lab det key left fill out rc=1
    local buf="" m b x y j hit ex cnt first aide wd
    local -a RL=()
    REPONSE=""
    printf '\e[?25l\e[?1000h\e[?1006h'
    while true; do
        read -r rows cols < <(stty size 2>/dev/null)
        [[ "$rows" =~ ^[0-9]+$ ]] || rows=24; [[ "$cols" =~ ^[0-9]+$ ]] || cols=80
        w=$(( cols - 2 )); (( w > 64 )) && w=64; (( w < 24 )) && w=24
        x0=$(( (cols - w) / 2 )); (( x0 < 0 )) && x0=0
        iw=$(( w - 4 ))
        A=$(( rows - 7 )); (( A < 2 )) && A=2
        vis=$n; (( vis > A )) && vis=$A
        (( sel < start )) && start=$sel
        (( sel >= start + vis )) && start=$(( sel - vis + 1 ))
        printf -v pad '%*s' "$x0" ''
        printf '\e[2J\e[H'; LN=0; RL=()
        rep "─" $(( w - ${#titre} - 5 )); lg "${pad}${CYAN}╭─${RST} ${BOLD}${CH_TC}${titre}${RST} ${CYAN}${REP}╮${RST}"
        padr "$note" $iw; lg "${pad}${CYAN}│${RST} ${DIM}${PAD}${RST} ${CYAN}│${RST}"
        padr "" $iw;      lg "${pad}${CYAN}│${RST} ${PAD} ${CYAN}│${RST}"
        for (( i = start; i < start + vis; i++ )); do
            key="[${CH_K[$i]}]"; det="${CH_D[$i]}"
            lw=$(( iw - 2 - ${#key} - 2 - ${#det} - (${#det} > 0 ? 1 : 0) )); (( lw < 4 )) && lw=4
            padr "${CH_L[$i]}" $lw; lab="$PAD"
            [ -n "${CH_LC[$i]}" ] && { wd="${lab%% *}"; lab="${CH_LC[$i]}${wd}${RST}${lab#"$wd"}"; }   # seul le 1er mot (Fermer) est coloré
            RL[$i]=$(( LN + 1 ))
            if (( i == sel )); then
                lg "${pad}${CYAN}│${RST} ${REV}${BOLD}▶ ${key}  ${lab//$RST/$RST$REV$BOLD}${det:+ $det}${RST} ${CYAN}│${RST}"
            else
                lg "${pad}${CYAN}│${RST}   ${VERT}${key}${RST}  ${lab}${det:+ ${CH_C[$i]}$det${RST}} ${CYAN}│${RST}"
            fi
        done
        padr "" $iw; lg "${pad}${CYAN}│${RST} ${PAD} ${CYAN}│${RST}"
        rep "─" $(( w - 2 )); lg "${pad}${CYAN}╰${REP}╯${RST}"
        if (( cols < 76 )); then aide="$(t 'Touchez une ligne · Échap = annuler')"; else aide="$(t '↑↓ choisir · ↵ valider · touche = raccourci · Échap = annuler')"; fi
        lg "${pad} ${DIM}${aide:0:w - 2}${RST}"
        printf '\e[J'
        lire_touche
        case "$KEY" in
            $'\e[A'|$'\eOA') sel=$(( (sel - 1 + n) % n )); buf="" ;;
            $'\e[B'|$'\eOB') sel=$(( (sel + 1) % n )); buf="" ;;
            "") REPONSE="${CH_K[$sel]}"; rc=0; break ;;
            $'\e'|q) rc=1; break ;;
            MOUSE:*)
                m="${KEY#MOUSE:}"; IFS=';' read -r b x y <<< "${m%[Mm]}"
                [[ "$m" == *M ]] || continue
                case "$b" in
                    64) sel=$(( (sel - 1 + n) % n )) ;;
                    65) sel=$(( (sel + 1) % n )) ;;
                    0) for (( j = start; j < start + vis; j++ )); do
                           [ "${RL[$j]}" = "$y" ] && { REPONSE="${CH_K[$j]}"; rc=0; break 2; }
                       done ;;
                esac ;;
            *)
                if [[ "$KEY" =~ ^[0-9]$ ]]; then              # numéros à 1 ou 2 chiffres : saut dès que c'est sans ambiguïté
                    buf+="$KEY"; ex=-1; cnt=0; first=-1
                    for (( j = 0; j < n; j++ )); do
                        [[ "${CH_K[$j]}" == "$buf"* ]] && { cnt=$(( cnt + 1 )); (( first < 0 )) && first=$j; }
                        [ "${CH_K[$j]}" = "$buf" ] && ex=$j
                    done
                    if (( cnt == 0 )); then buf="$KEY"
                        for (( j = 0; j < n; j++ )); do [ "${CH_K[$j]}" = "$buf" ] && { ex=$j; first=$j; cnt=1; }; done
                        (( cnt == 0 )) && buf=""
                    fi
                    (( first >= 0 )) && sel=$first
                    (( ex >= 0 && cnt == 1 )) && { REPONSE="${CH_K[$ex]}"; rc=0; break; }
                else
                    for (( j = 0; j < n; j++ )); do [ "${CH_K[$j]}" = "$KEY" ] && { REPONSE="$KEY"; rc=0; break 2; }; done
                fi ;;
        esac
    done
    CH_LC=(); CH_TC=""
    printf '\e[?1000l\e[?1006l\e[2J\e[H'
    return $rc
}

# choisir_reprise <dossier> <défaut> -> RESUME = "" | --continue | --resume ; code 1 = annulé
choisir_reprise() {
    RESUME=""
    a_conversation "$1" || return 0
    local occ note; occ=$(claude_ouvert_dans "$1")
    CH_K=(); CH_L=(); CH_D=(); CH_C=()
    if [ -n "$occ" ]; then
        # Deux Claude sur la même conversation : le second débranche le Remote Control du premier
        note="$(t 'Claude tourne déjà ici ({1}) : continuer le déconnecterait' "$occ")"
        CH_K=(n r); CH_L=("$(t 'Nouvelle conversation')" "$(t 'Choisir une conversation')"); CH_D=("$(t 'conseillé')" ""); CH_C=("$VERT" ""); CH_DEF=0
    else
        note="$(t 'Une conversation existe déjà dans ce dossier')"
        CH_K=(c r n); CH_L=("$(t 'Continuer la conversation')" "$(t 'Choisir une conversation')" "$(t 'Nouvelle conversation')"); CH_D=("" "" ""); CH_C=("" "" "")
        if [ -n "$2" ]; then CH_DEF=0; else CH_DEF=2; fi
    fi
    dialogue "Reprendre ?" "$note" || return 1
    case "$REPONSE" in c) RESUME="--continue" ;; r) RESUME="--resume" ;; esac
    return 0
}

# Registre des sessions créées ici : permet de les rouvrir après une coupure (touche r)
reg_retirer() { [ -f "$REGISTRE" ] || return 0; awk -F'|' -v s="$1" '$1 != s' "$REGISTRE" > "$REGISTRE.tmp"; mv "$REGISTRE.tmp" "$REGISTRE"; }
reg_ajouter() { mkdir -p "$CONF_DIR"; reg_retirer "$1"; printf '%s|%s\n' "$1" "$2" >> "$REGISTRE"; }

# Projets triés par dernière conversation Claude (le plus récent en premier)
projets_tries() {
    local d t
    for d in "$PROJETS_DIR"/*/; do
        d="${d%/}"; [ -d "$d" ] || continue
        [[ "${d##*/}" == _* ]] && continue
        t=$(stat -c %Y "$(dossier_claude "$d")"/*.jsonl 2>/dev/null | sort -rn | head -n1)
        printf '%s\t%s\n' "${t:-0}" "$d"
    done | sort -t$'\t' -k1,1rn -k2,2 | cut -f2-
}

# sauver_reglage CLE VALEUR : écrit/remplace une ligne CLE=VALEUR dans le fichier de config
sauver_reglage() {
    mkdir -p "$CONF_DIR"
    { grep -v "^$1=" "$CONF_TM" 2>/dev/null; printf '%s=%q\n' "$1" "$2"; } > "$CONF_TM.tmp" && mv "$CONF_TM.tmp" "$CONF_TM"
}

# Demande où sont les projets et l'enregistre ; code 1 = annulé
configurer_projets() {
    local def="$PROJETS_DIR" p c rp
    if [ -z "$def" ]; then
        for c in "$HOME/projets" "$HOME/Projets" "$HOME/projects" "$HOME/dev" "$HOME/src" "$HOME/code"; do
            [ -d "$c" ] && { def="$c"; break; }
        done
        : "${def:=$HOME/projets}"
    fi
    printf "$(t '\e[?25h\n  Où sont tes projets ? Chaque sous-dossier sera listé comme un projet.\n')"
    while true; do
        read -e -r -p "$(t '  Dossier des projets (vide = annuler) : ')" -i "$def" p
        if [ -z "$p" ]; then printf '\e[?25l'; return 1; fi
        p="${p/#\~/$HOME}"; p="${p%/}"
        [ -d "$p" ] && break
        read -r -p "$(t '  '\''{1}'\'' n'\''existe pas. Le créer ? (o/N) ' "$p")" rp
        [[ "$rp" =~ ^[oOyY]$ ]] && mkdir -p "$p" && break
    done
    sauver_reglage PROJETS_DIR "$p"
    PROJETS_DIR="$p"; printf '\e[?25l'
}

# ---------- Navigation vers une fenêtre ----------
rejoindre() {
    local s="$1" i="$2"
    tmux select-window -t "=$s:$i" 2>/dev/null
    if [ -n "$TMUX" ]; then
        tmux switch-client -t "=$s"
        exit 0                         # ferme le popup / la fenêtre du menu
    else
        tmux attach-session -t "=$s"   # au retour (détachement), on revient au menu
    fi
}

aller() {
    local s i ty
    IFS='|' read -r s i _ _ _ _ _ ty <<< "${ITEMS[$1]}"
    if [ "$ty" = S ]; then MSG="$(t 'Place le curseur sur une fenêtre (ligne ├ └) pour la rejoindre.')"; return; fi
    rejoindre "$s" "$i"
}

# ---------- Raccourci Ctrl+b m ----------
raccourci_installe() { [ -f "$CONF" ] && grep -qxF "$M_DEBUT" "$CONF"; }
raccourci_a_jour()   { grep -qF -- '--demarrer' "$CONF" 2>/dev/null; }     # le bloc démarre la veille avec tmux
raccourci_charge()   { tmux list-keys -T prefix 2>/dev/null | grep -F "$SCRIPT" | grep -q ' m '; }

maj_etat_raccourci() {
    if raccourci_installe; then
        if ! raccourci_a_jour; then
            ETAT_PLAIN="$(t '[✔ installé] t = mettre à jour')"; ETAT_RAC="$(t '{1}[✔ installé]{2}{3} t = mettre à jour{4}' "${VERT}" "${RST}" "${JAUNE}" "${RST}")"
        elif raccourci_charge; then
            ETAT_PLAIN="$(t '[✔ installé]')"; ETAT_RAC="${VERT}${ETAT_PLAIN}${RST}"
        else
            ETAT_PLAIN="$(t '[✔ installé] à recharger')"; ETAT_RAC="$(t '{1}[✔ installé]{2}{3} à recharger{4}' "${VERT}" "${RST}" "${JAUNE}" "${RST}")"
        fi
    else
        ETAT_PLAIN="$(t '[non installé]')"; ETAT_RAC="${JAUNE}${ETAT_PLAIN}${RST}"
    fi
}

tmux_supporte_popup() {
    local v
    v=$(tmux -V 2>/dev/null | sed -E 's/[^0-9.]//g')
    [ -n "$v" ] || return 1
    [ "$(printf '%s\n%s\n' "3.2" "$v" | sort -V | head -n1)" = "3.2" ]
}

installer_raccourci() {
    local popup=1 err
    tmux_supporte_popup || popup=0

    touch "$CONF" 2>/dev/null || { MSG="$(t 'Impossible d'\''écrire dans {1}' "$CONF")"; return; }

    # Retirer un ancien bloc géré par ce script (réinstallation propre)
    if grep -qxF "$M_DEBUT" "$CONF"; then
        if grep -qxF "$M_FIN" "$CONF"; then
            sed -i '/^# >>> tm-menu >>>$/,/^# <<< tm-menu <<<$/d' "$CONF"
        else
            MSG="$(t 'Bloc incomplet dans {1} (marqueur de fin absent) : corrige-le à la main.' "$CONF")"
            return
        fi
    fi
    # Retirer d'anciennes lignes ajoutées à la main
    sed -i -e '/^bind m display-popup -E -w 80% -h 80% tm$/d' \
           -e '/^bind m new-window -n menu tm$/d' "$CONF"

    # S'assurer que le fichier se termine par un saut de ligne
    if [ -s "$CONF" ] && [ -n "$(tail -c1 "$CONF")" ]; then echo >> "$CONF"; fi

    {
        echo "$M_DEBUT"
        if (( popup )); then
            echo "bind m display-popup -E -w 100% -h 100% -d \"#{pane_current_path}\" \"$SCRIPT\""
        else
            echo "bind m new-window -c \"#{pane_current_path}\" -n menu \"$SCRIPT\""
        fi
        echo "run-shell -b \"\\\"$SCRIPT\\\" --demarrer\""
        echo "$M_FIN"
    } >> "$CONF"

    if tmux list-sessions >/dev/null 2>&1; then
        if err=$(tmux source-file "$CONF" 2>&1); then
            MSG="$(t 'Raccourci Ctrl+b m installé et actif.')"
        else
            MSG="$(t 'Installé, mais erreur au rechargement : {1}' "$err")"
        fi
    else
        MSG="$(t 'Raccourci installé (actif au prochain démarrage de tmux).')"
    fi
    (( popup )) || MSG+="$(t ' (tmux < 3.2 : le menu s'\''ouvre dans une fenêtre dédiée)')"
    maj_etat_raccourci
}

# ---------- Affichage ----------
# draw_etroit <lignes> <colonnes> : menu pour écran étroit (téléphone) — liste simple, boutons sur 2 colonnes, rien de plus large que l'écran
draw_etroit() {
    local rows="$1" cols="$2" n=${#ITEMS[@]} k s i w a at ac cl ty dot lbl nump g nx LW A start=0 end=${#ITEMS[@]}
    local pend=0 na=${#APPR[@]} groupes=0 nw=0 cnt=0 cw2 plines ts tw pi pw pt pn=0 r1 r2
    local -a numrow=()
    for (( k = 0; k < n; k++ )); do
        if [[ "${ITEMS[$k]}" == *"|W" ]]; then cnt=$(( cnt + 1 )); numrow[$k]=$cnt; else numrow[$k]=""; groupes=$(( groupes + 1 )); fi
    done
    nw=$cnt; cw2=$(( cols / 2 ))
    (( na )) && pend=$(( 1 + (na > 2 ? 2 : na) ))
    if [ "$MODE" = fermer ]; then plines=4; else plines=5; fi
    A=$(( rows - 3 - plines - pend )); (( A < 3 )) && A=3
    if (( n > A )); then
        start=$(( SEL - A / 2 )); (( start > n - A )) && start=$(( n - A )); (( start < 0 )) && start=0
        end=$(( start + A ))
    fi
    printf '\e[?25l\e[H'
    LN=0; ROWLN=(); BTNROW=()
    lg " ${BOLD}${CYAN}◆ tmux${RST} ${DIM}${groupes}s · ${nw}$(t f) · Remote $(t "$REMOTE_MODE")${RST}"
    LW=$(( cols - 8 ))
    if (( n == 0 )); then lg "$(t ' {1}Aucune session. n = nouvelle{2}' "${JAUNE}" "${RST}")"; fi
    for (( k = start; k < end; k++ )); do
        IFS='|' read -r s i w a at ac cl ty <<< "${ITEMS[$k]}"
        if [ "$ty" = S ]; then
            lbl="▾ $s"; nump=" • "
        else
            g="└"
            if (( k + 1 < n )); then IFS='|' read -r _ _ _ _ _ _ _ nx <<< "${ITEMS[$((k + 1))]}"; [ "$nx" = W ] && g="├"; fi
            lbl="$g $w"; printf -v nump '%2d' "${numrow[$k]}"; [ -n "${PINNED[$s:$i]}" ] && nump+="★" || nump+=" "
        fi
        padr "$lbl" $LW
        ROWLN[$k]=$(( LN + 1 ))
        if (( k == SEL )); then
            case "$cl" in approbation) dot="⚠" ;; *"—"*|"") dot="○" ;; *) dot="●" ;; esac
            [ "$cl" = "—" ] && dot="○"
            lg "${CYAN}${BOLD}▶${RST}${REV}${nump} ${PAD} ${dot}${RST}"
        else
            case "$cl" in approbation) dot="${ROUGE}${BOLD}⚠${RST}" ;; travaille) dot="${JAUNE}●${RST}" ;; attente) dot="${VERT}●${RST}" ;; *) dot="${GRIS}○${RST}" ;; esac
            [ "$ty" = S ] && PAD="${BOLD}${PAD}${RST}"
            if [ "$ty" = W ] && [ "$s" = "$CUR_S" ] && [ "$i" = "$CUR_I" ]; then nump="${CYAN}${BOLD}${nump}${RST}"; fi
            lg " ${nump} ${PAD} ${dot}"
        fi
    done
    if (( na )); then
        lg "$(t ' {1}{2}⚠ {3} en attente{4} {5}a oui · d non{6}' "${ROUGE}" "${BOLD}" "${na}" "${RST}" "${DIM}" "${RST}")"
        for pi in "${APPR[@]}"; do
            (( ++pn > 2 )) && break
            IFS='|' read -r _ _ pw pt <<< "$pi"
            lg " ${BOLD}${pw}${RST} ${GRIS}${pt:0:cols - ${#pw} - 4}${RST}"
        done
    fi
    BTN_X0=1; BTN_C1=$cw2
    if [ "$MODE" = fermer ]; then
        IFS='|' read -r ts _ tw _ _ _ _ ty <<< "${ITEMS[$SEL]}"
        if [ "$ty" = S ]; then padr "$(t 'session {1}' "$ts")" $(( cols - 10 )); else padr "$tw" $(( cols - 10 )); fi
        lg "$(t ' {1}{2}Fermer :{3} {4}' "${BOLD}" "${ROUGE}" "${RST}" "${PAD}")"
        acell "$VERT" 1 "$(t 'Notes seules')" $cw2; r1="$CELL"; acell "$VERT" 2 "$(t 'Notes + push')" $cw2; r2="$CELL"
        BTNROW[$(( LN + 1 ))]="1 2"; lg "${r1}${r2}"
        acell "$ROUGE" 3 "$(t 'Sans sauver')" $cw2; r1="$CELL"; acell "$VERT" g "$(t 'Commit+push')" $cw2; r2="$CELL"
        BTNROW[$(( LN + 1 ))]="3 g"; lg "${r1}${r2}"
        acell "$ROUGE" Z "$(t 'Tout fermer')" $cw2; r1="$CELL"; acell "$CYAN$BOLD" "$(t 'Échap')" "$(t 'Retour')" $cw2; r2="$CELL"
        BTNROW[$(( LN + 1 ))]="Z ESC"; lg "${r1}${r2}"
    else
        acell "$CYAN$BOLD" "↵" "$(t 'Rejoindre')" $cw2; r1="$CELL"; acell "$VERT" n "$(t '+ session')" $cw2; r2="$CELL"
        BTNROW[$(( LN + 1 ))]="ENTER n"; lg "${r1}${r2}"
        acell "$VERT" w "$(t '+ fenêtre')" $cw2; r1="$CELL"; acell "$ROUGE" f "$(t 'Fermer')" $cw2; r2="$CELL"
        BTNROW[$(( LN + 1 ))]="w f"; lg "${r1}${r2}"
        acell "$VERT" e "$(t 'Renommer')" $cw2; r1="$CELL"; acell "$VERT" r "$(t 'Rouvrir')" $cw2; r2="$CELL"
        BTNROW[$(( LN + 1 ))]="e r"; lg "${r1}${r2}"
        acell "$VERT" i "$(t 'Infos')" $cw2; r1="$CELL"; acell "$VERT" o "$(t 'Réglages')" $cw2; r2="$CELL"
        BTNROW[$(( LN + 1 ))]="i o"; lg "${r1}${r2}"
        acell "$VERT" h "$(t 'Aide')" $cw2; r1="$CELL"; acell "$VERT" q "$(t 'Quitter')" $cw2; r2="$CELL"
        BTNROW[$(( LN + 1 ))]="h q"; lg "${r1}${r2}"
    fi
    if [ -n "$MSG" ]; then
        lg " ${JAUNE}${MSG:0:cols - 2}${RST}"; LASTMSG="$MSG"; MSG=""
    elif [ -n "$NUMBUF" ]; then
        lg "$(t ' Numéro : {1}{2}{3}' "${BOLD}" "${NUMBUF}" "${RST}")"
    else
        lg ""
    fi
    printf '\e[J'
}

draw() {
    local n=${#ITEMS[@]} k it s i w a at ac cl ty nx prev="" st col nump lbl np_ g nw
    local NW=3 MW=20 TW=10 AW=8 CW=11 b1 b2 b3 b4 b5 sp tp ap cp cc nv
    local rows groupes=0 A needed vis=0 start=0 end=$n scroll=0 IW c1 c3 hb

    local tcols
    read -r rows tcols < <(stty size 2>/dev/null)
    [[ "$rows" =~ ^[0-9]+$ ]] || rows=24
    if [[ "$tcols" =~ ^[0-9]+$ ]] && (( tcols < 76 )); then draw_etroit "$rows" "$tcols"; return; fi

    for it in "${ITEMS[@]}"; do
        IFS='|' read -r s i w a at ac cl ty <<< "$it"
        if [ "$ty" = S ]; then groupes=$((groupes + 1)); (( ${#s} + 2 > MW )) && MW=$(( ${#s} + 2 ))
        else (( ${#w} + 5 > MW )) && MW=$(( ${#w} + 5 )); fi
    done
    nw=$(( n - groupes ))
    local -a numrow=(); local cnt=0 pend=0 na=${#APPR[@]}
    for ((k = 0; k < n; k++)); do
        if [[ "${ITEMS[$k]}" == *"|W" ]]; then cnt=$((cnt + 1)); numrow[$k]=$cnt; else numrow[$k]=""; fi
    done
    (( na )) && pend=$(( 1 + (na > 3 ? 3 : na) + (na > 3 ? 1 : 0) ))
    (( MW > 36 )) && MW=36
    IW=$(( NW + MW + TW + AW + CW + 14 ))            # largeur intérieure du tableau
    (( IW < 72 )) && { MW=$(( MW + 72 - IW )); IW=72; }

    # Hauteur disponible pour les lignes du tableau (le reste = titre, cadre, pied)
    A=$(( rows - 12 - pend )); (( A < 3 )) && A=3
    needed=$(( n + groupes - 1 ))
    if (( needed > A )); then       # trop de lignes : défilement autour de la sélection
        scroll=1
        vis=$(( A - 2 )); (( vis < 1 )) && vis=1
        start=$(( SEL - vis / 2 ))
        (( start > n - vis )) && start=$(( n - vis ))
        (( start < 0 )) && start=0
        end=$(( start + vis )); (( end > n )) && end=$n
    fi

    rep "─" $((NW + 2)); b1="$REP"
    rep "─" $((MW + 2)); b2="$REP"
    rep "─" $((TW + 2)); b3="$REP"
    rep "─" $((AW + 2)); b4="$REP"
    rep "─" $((CW + 2)); b5="$REP"

    printf '\e[?25l\e[H'
    LN=0; ROWLN=(); BTNROW=()
    lg "$(t '  {1}{2}◆ Claude · tmux{3}   {4}{5} session(s) · {6} fenêtre(s) · Remote : {7}{8}' "${BOLD}" "${CYAN}" "${RST}" "${DIM}" "${groupes}" "${nw}" "$(t "$REMOTE_MODE")" "${RST}")"

    if (( n == 0 )); then
        if [ -s "$REGISTRE" ]; then
            lg "$(t '  {1}Aucune session active. n = nouvelle · r = rouvrir les {2} session(s) précédente(s).{3}' "${JAUNE}" "$(wc -l < "$REGISTRE")" "${RST}")"
        else
            lg "$(t '  {1}Aucune session active. Appuie sur n pour en créer une.{2}' "${JAUNE}" "${RST}")"
        fi
        lg ""; lg ""; lg ""
    else
        lg "  ┌${b1}┬${b2}┬${b3}┬${b4}┬${b5}┐"
        printf -v nump '%*s' $NW '#'
        padr "$(t 'SESSION / FENÊTRE')" $MW; sp="$PAD"
        padr "$(t 'ÉTAT')" $TW;     tp="$PAD"
        padr "$(t 'ACTIVITÉ')" $AW; ap="$PAD"
        padr "CLAUDE" $CW;   cp="$PAD"
        lg "  │ ${BOLD}${nump}${RST} │ ${BOLD}${sp}${RST} │ ${BOLD}${tp}${RST} │ ${BOLD}${ap}${RST} │ ${BOLD}${cp}${RST} │"
        lg "  ├${b1}┼${b2}┼${b3}┼${b4}┼${b5}┤"

        if (( scroll )); then
            if (( start > 0 )); then lg "$(t '  {1}▲ {2} de plus au-dessus{3}' "${DIM}" "${start}" "${RST}")"; else lg ""; fi
        fi

        for ((k = start; k < end; k++)); do
            IFS='|' read -r s i w a at ac cl ty <<< "${ITEMS[$k]}"
            if [ "$ty" = S ]; then
                if (( ! scroll && k > 0 )); then lg "  ├${b1}┼${b2}┼${b3}┼${b4}┼${b5}┤"; fi
                lbl="▾ $s"
                if [ "$s" = "$CUR_S" ]; then st="$(t '● ici')"; col="${VERT}${BOLD}"
                elif [ "${at:-0}" -gt 0 ]; then st="$(t 'attachée')"; col="$JAUNE"
                else st="$(t 'détachée')"; col="$GRIS"; fi
            else
                g="└"
                if (( k + 1 < n )); then IFS='|' read -r _ _ _ _ _ _ _ nx <<< "${ITEMS[$((k + 1))]}"; [ "$nx" = W ] && g="├"; fi
                lbl="   $g $w"
                if [ "$s" = "$CUR_S" ] && [ "$i" = "$CUR_I" ]; then st="$(t '● ici')"; col="${VERT}${BOLD}"
                elif [ "${at:-0}" -gt 0 ]; then st="$(t 'attachée')"; col="$JAUNE"
                else st="$(t 'détachée')"; col="$GRIS"; fi
            fi
            case "$cl" in approbation) cc="$ROUGE$BOLD" ;; travaille) cc="$JAUNE" ;; attente) cc="$VERT" ;; *) cc="$GRIS" ;; esac

            nv="${numrow[$k]}"; if [ "$ty" = S ]; then nv="•"; elif [ -n "${PINNED[$s:$i]}" ]; then nv+="★"; fi   # • = session, ★ = fenêtre épinglée
            printf -v nump '%*s' $(( NW - ${#nv} )) ''; nump+="$nv"      # %*s compte en octets : ★ et • sont multi-octets
            padr "$lbl" $MW; sp="$PAD"
            padr "$st" $TW;  tp="$PAD"
            padr "$ac" $AW;  ap="$PAD"
            padr "$(t "$cl")" $CW;  cp="$PAD"
            [ "$ty" = S ] && sp="${BOLD}${sp}${RST}"

            ROWLN[$k]=$(( LN + 1 ))
            if (( k == SEL )); then
                lg "${CYAN}${BOLD}▶${RST} ${REV}│ ${nump} │ ${sp} │ ${tp} │ ${ap} │ ${cp} │${RST}"
            else
                lg "  │ ${nump} │ ${sp} │ ${col}${tp}${RST} │ ${GRIS}${ap}${RST} │ ${cc}${cp}${RST} │"
            fi
        done

        if (( scroll )); then
            if (( end < n )); then lg "$(t '  {1}▼ {2} de plus en dessous{3}' "${DIM}" "$((n - end))" "${RST}")"; else lg ""; fi
        fi
        lg "  └${b1}┴${b2}┴${b3}┴${b4}┴${b5}┘"
    fi

    if (( na )); then
        local pi pw pt ps_ pn=0
        lg "$(t '  {1}{2}⚠ {3} demande(s) en attente de réponse{4} {5}— curseur sur la fenêtre : {6}{7}{8}a{9}{10} approuver · {11}{12}{13}d{14}{15} refuser · {16}{17}{18}↵{19}{20} y aller{21}' "${ROUGE}" "${BOLD}" "${na}" "${RST}" "${DIM}" "${RST}" "${VERT}" "${BOLD}" "${RST}" "${DIM}" "${RST}" "${ROUGE}" "${BOLD}" "${RST}" "${DIM}" "${RST}" "${CYAN}" "${BOLD}" "${RST}" "${DIM}" "${RST}")"
        for pi in "${APPR[@]}"; do
            (( ++pn > 3 )) && break
            IFS='|' read -r ps_ _ pw pt <<< "$pi"
            lg "  ${BOLD}${pw}${RST} ${GRIS}${pt:0:IW-${#pw}-2}${RST}"
        done
        (( na > 3 )) && lg "$(t '  {1}… et {2} autre(s){3}' "${DIM}" "$((na - 3))" "${RST}")"
    fi
    if [ "$MODE" = fermer ]; then
        # Panneau de fermeture : agit sur la ligne sélectionnée (session entière ou fenêtre seule)
        local ts tw tn tt
        IFS='|' read -r ts _ tw _ _ _ _ ty <<< "${ITEMS[$SEL]}"
        if [ "$ty" = S ]; then
            tn=$(tmux list-windows -t "=$ts" 2>/dev/null | wc -l)
            tt="$(t 'Fermer : session {1} ({2} fenêtre(s))' "${ts}" "${tn}")"
        else tt="$(t 'Fermer : fenêtre {1} (session {2})' "${tw}" "${ts}")"; fi
        (( ${#tt} > IW - 4 )) && tt="${tt:0:IW-5}…"
        c1=$(( IW / 3 )); c3=$(( IW - 2 * c1 ))
        rep "─" $(( IW - 4 - ${#tt} )); hb="$REP"
        lg "  ┌─ ${BOLD}${ROUGE}${tt}${RST} ${hb}─┐"
        acell "$VERT" 1 "$(t 'Notes seules')" $c1;   r1="$CELL"
        acell "$VERT" 2 "$(t 'Notes + push')" $c1;   r2="$CELL"
        acell "$ROUGE" 3 "$(t 'Sans sauver')" $c3;   r3="$CELL"
        BTN_X0=4; BTN_C1=$c1; BTNROW[$(( LN + 1 ))]="1 2 3"
        lg "  │${r1}${r2}${r3}│"
        acell "$VERT" g "$(t 'Commit+push seul')" $c1;   r1="$CELL"
        acell "$ROUGE" Z "$(t 'Tout fermer')" $c1;       r2="$CELL"
        acell "$CYAN$BOLD" "$(t 'Échap')" "$(t 'Retour')" $c3;  r3="$CELL"
        BTNROW[$(( LN + 1 ))]="g Z ESC"
        lg "  │${r1}${r2}${r3}│"
        rep "─" $IW
        lg "  └${REP}┘"
    else
        c1=$(( IW / 3 )); c3=$(( IW - 2 * c1 ))
        rep "─" $(( IW - 22 - ${#ETAT_PLAIN} )); hb="$REP"
        lg "  ┌─ ${BOLD}Actions${RST} ${hb} Ctrl+b m ${ETAT_RAC} ─┐"
        acell "$CYAN$BOLD" "↵" "$(t 'Rejoindre / n°')" $c1; r1="$CELL"
        acell "$VERT" n "$(t 'Nouvelle session')" $c1;      r2="$CELL"
        acell "$VERT" w "$(t 'Nouvelle fenêtre')" $c3;      r3="$CELL"
        BTN_X0=4; BTN_C1=$c1; BTNROW[$(( LN + 1 ))]="ENTER n w"
        lg "  │${r1}${r2}${r3}│"
        acell "$ROUGE" f "$(t 'Fermer…')" $c1;              r1="$CELL"
        acell "$VERT" e "$(t 'Renommer')" $c1;              r2="$CELL"
        acell "$VERT" r "$(t 'Rouvrir précédentes')" $c3;   r3="$CELL"
        BTNROW[$(( LN + 1 ))]="f e r"
        lg "  │${r1}${r2}${r3}│"
        acell "$VERT" i "$(t 'Infos (fiche)')" $c1;         r1="$CELL"
        acell "$VERT" o "$(t 'Réglages…')" $c1;             r2="$CELL"
        acell "$VERT" q "$(t 'Quitter')" $c3;               r3="$CELL"
        BTNROW[$(( LN + 1 ))]="i o q"
        lg "  │${r1}${r2}${r3}│"
        rep "─" $IW
        lg "  └${REP}┘"
    fi
    if [ -n "$MSG" ]; then
        lg "  ${JAUNE}${MSG}${RST}"; LASTMSG="$MSG"; MSG=""
    elif [ -n "$NUMBUF" ]; then
        lg "$(t '  Numéro : {1}{2}{3}  (Entrée pour valider)' "${BOLD}" "${NUMBUF}" "${RST}")"
    else
        lg "${DIM}$(t '  Espace = épingler / retirer la fenêtre dans la barre (★) · • = session')${RST}"
    fi
    printf '\e[J'
}

lire_touche() {
    local k r="" rc
    IFS= read -rsn1 ${1:+-t "$1"} k; rc=$?
    if (( rc > 128 )); then KEY="__tick"; return; fi      # délai écoulé : simple rafraîchissement
    (( rc )) && { KEY="q"; return; }
    if [[ "$k" == $'\e' ]]; then
        IFS= read -rsn2 -t 0.1 r
        if [ "$r" = "[<" ]; then                     # clic de souris (mode SGR) : ESC [ < bouton ; x ; y M
            local m="" c
            while IFS= read -rsn1 -t 0.2 c; do m+="$c"; [[ "$c" == [Mm] ]] && break; done
            KEY="MOUSE:$m"; return
        fi
        k+="$r"
    fi
    KEY="$k"
}

# souris_vers_touche <bouton;x;yM> : transforme un clic en touche (KEY) ou en déplacement du curseur (SEL)
souris_vers_touche() {
    local m="$1" b x y k idx n cell
    IFS=';' read -r b x y <<< "${m%[Mm]}"
    [[ "$m" == *m ]] && { KEY="__none"; return; }                  # relâchement du bouton
    case "$b" in 64) KEY=k; return ;; 65) KEY=j; return ;; 0) ;; *) KEY="__none"; return ;; esac    # molette = ↑ ↓
    for k in "${!ROWLN[@]}"; do
        if [ "${ROWLN[$k]}" = "$y" ]; then
            if (( k == SEL )); then KEY=""; else SEL=$k; KEY="__none"; fi      # 1er clic = viser, 2e clic = ouvrir
            return
        fi
    done
    if [ -n "${BTNROW[$y]}" ]; then
        read -r -a cell <<< "${BTNROW[$y]}"
        idx=$(( (x - BTN_X0) / BTN_C1 )); (( idx < 0 )) && idx=0; (( idx >= ${#cell[@]} )) && idx=$(( ${#cell[@]} - 1 ))
        n="${cell[$idx]}"
        [ "$n" = ENTER ] && n=""
        [ "$n" = ESC ] && n=$'\e'
        KEY="$n"; return
    fi
    KEY="__none"
}

confirmer() {
    # Boîte plein écran : question puis deux boutons [ o ] Oui / [ n ] Non, utilisables au clavier ET au toucher/souris
    local cols q n res=1 by m b x y
    read -r _ cols < <(stty size 2>/dev/null); [[ "$cols" =~ ^[0-9]+$ ]] || cols=80
    q=$(printf '%s' "$1" | fold -s -w $(( cols - 4 )))
    n=$(printf '%s\n' "$q" | wc -l)
    printf '\e[2J\e[H\n'
    while IFS= read -r l; do printf '  %s%s%s\n' "$ROUGE" "$l" "$RST"; done <<< "$q"
    printf '\n  %s[ o ] Oui%s    %s[ n ] Non%s\n' "$BOLD$VERT" "$RST" "$BOLD$ROUGE" "$RST"
    by=$(( n + 3 ))                                  # ligne d'écran des boutons
    printf '\e[?1000h\e[?1006h'
    while true; do
        lire_touche
        case "$KEY" in
            o|O|y|Y) res=0; break ;;
            n|N|""|$'\e') res=1; break ;;
            MOUSE:*)
                m="${KEY#MOUSE:}"; [[ "$m" == *M ]] || continue
                IFS=';' read -r b x y <<< "${m%M}"
                if [ "$b" = 0 ] && [ "$y" = "$by" ]; then
                    if (( x >= 3 && x <= 12 )); then res=0; break; elif (( x >= 17 && x <= 26 )); then res=1; break; fi
                fi ;;
        esac
    done
    printf '\e[?1000l\e[?1006l'
    return $res
}

# ---------- Actions ----------
action_nouvelle_session() {
    local dir nom def out idx wid

    local -a projets=()
    local d k nom_p PW=30 TW=16 b1 b2 b3 etat col np pp tp
    while IFS= read -r d; do
        projets+=("$d"); nom_p="${d##*/}"; (( ${#nom_p} > PW )) && PW=${#nom_p}
    done < <(projets_tries)
    local etat
    CH_K=(); CH_L=(); CH_D=(); CH_C=()
    for k in "${!projets[@]}"; do
        nom_p="${projets[$k]##*/}"
        CH_K+=("$((k + 1))"); CH_L+=("$nom_p")
        if tmux has-session -t "=${nom_p//[.:|]/-}" 2>/dev/null; then CH_D+=("● ouverte"); CH_C+=("$JAUNE"); else CH_D+=(""); CH_C+=(""); fi
    done
    CH_K+=(n); CH_L+=("$(t '+ Nouveau projet')"); CH_D+=("$(t 'dossier vide')"); CH_C+=("$GRIS")
    CH_K+=(i); CH_L+=("$(t '✎ Idées, sans projet')"); CH_D+=(""); CH_C+=("")
    CH_DEF=0
    dialogue "$(t 'Nouvelle session')" "$(t 'Choisis un projet')" || { MSG="$(t 'Annulé.')"; return; }
    case "$REPONSE" in
        n|i) dir="$REPONSE" ;;
        *)   dir="${projets[$((REPONSE - 1))]}" ;;
    esac
    if [ "$dir" = "n" ]; then
        printf "$(t '\e[2J\e[H\n  %sNouveau projet%s\n\n')" "$BOLD$CYAN" "$RST"
        printf '\e[?25h'
        read -e -r -p "$(t '  Nom (vide = annuler) : ')" nom_p
        printf '\e[?25l'
        [ -z "$nom_p" ] && { MSG="$(t 'Annulé.')"; return; }
        if [[ ! "$nom_p" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then MSG="$(t 'Nom de projet : lettres, chiffres, - et _ seulement.')"; return; fi
        dir="$PROJETS_DIR/$nom_p"
        if [ -e "$dir" ]; then MSG="$(t 'Le projet '\''{1}'\'' existe déjà.' "$nom_p")"; return; fi
        mkdir -p "$dir" && git -C "$dir" init -q 2>/dev/null
    elif [ "$dir" = "i" ]; then
        dir="$PROJETS_DIR/_idees"; mkdir -p "$dir"
    fi
    [ -z "$dir" ] && { MSG="$(t 'Annulé.')"; return; }
    [[ "$dir" == "~"* ]] && dir="${HOME}${dir#\~}"
    if [ ! -d "$dir" ]; then MSG="$(t 'Dossier introuvable : {1}' "$dir")"; return; fi

    def=$(basename "$dir"); def=${def//[.:|]/-}; def=${def#_}
    if [ -z "$def" ] || [ "$def" = "/" ]; then def="projet"; fi

    nom="$def"
    # Session déjà ouverte pour ce projet : on la rejoint au lieu de refuser
    if tmux has-session -t "=$nom" 2>/dev/null; then rejoindre "$nom" "$(tmux display-message -p -t "=$nom" '#{window_index}')"; return; fi

    choisir_reprise "$dir" "--continue" || { MSG="$(t 'Annulé.')"; return; }
    out=$(tmux new-session -d $(taille_client) -s "$nom" -n "$nom-1" -c "$dir" -P -F '#{window_index}|#{window_id}') \
        || { MSG="$(t 'Échec de la création de la session.')"; return; }
    IFS='|' read -r idx wid <<< "$out"
    reg_ajouter "$nom" "$dir"
    lancer_claude "$wid" "$nom-1" "$RESUME"
    rejoindre "$nom" "$idx"
}

action_nouvelle_fenetre() {
    local s nom out idx wid dir
    if (( ${#ITEMS[@]} == 0 )); then MSG="$(t 'Aucune session : crée-en une avec n.')"; return; fi
    IFS='|' read -r s _ <<< "${ITEMS[$SEL]}"
    nom=$(prochain_nom "$s")
    dir=$(tmux display-message -p -t "=$s:" '#{pane_current_path}' 2>/dev/null)
    [ -d "$dir" ] || dir="$HOME"
    choisir_reprise "$dir" "" || { MSG="$(t 'Annulé.')"; return; }
    out=$(tmux new-window -t "=$s:" -n "$nom" -c "$dir" -P -F '#{window_index}|#{window_id}') \
        || { MSG="$(t 'Échec de la création de la fenêtre.')"; return; }
    IFS='|' read -r idx wid <<< "$out"
    lancer_claude "$wid" "$nom" "$RESUME"
    rejoindre "$s" "$idx"
}

# Fait tourner le mode Remote Control : toujours -> jamais -> demander
action_remote() {
    case "$REMOTE_MODE" in
        toujours) REMOTE_MODE="jamais" ;;
        jamais)   REMOTE_MODE="demander" ;;
        *)        REMOTE_MODE="toujours" ;;
    esac
    sauver_reglage REMOTE_MODE "$REMOTE_MODE"
    MSG="$(t 'Remote Control : {1} (appliqué aux prochaines sessions/fenêtres).' "$(t "$REMOTE_MODE")")"
}

action_langue() {
    if [ "$LANGUE" = en ]; then LANGUE=fr; else LANGUE=en; fi
    sauver_reglage LANGUE "$LANGUE"; maj_etat_raccourci
    MSG="$(t 'Langue changée : {1}' "$LANGUE")"
}

action_renommer() {   # $1 = session | fenetre
    local s i w nv d
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s i w _ <<< "${ITEMS[$SEL]}"
    printf '\n\e[?25h'
    if [ "$1" = session ]; then read -e -r -p "$(t '  Nouveau nom de la session (vide = annuler) : ')" -i "$s" nv
    else read -e -r -p "$(t '  Nouveau nom de la fenêtre (vide = annuler) : ')" -i "$w" nv; fi
    printf '\e[?25l'
    if [ -z "$nv" ]; then MSG="$(t 'Annulé.')"; return; fi
    if [[ "$nv" == *[.:\|]* ]]; then MSG="$(t 'Caractères interdits dans un nom : . : |')"; return; fi
    if [ "$1" = session ]; then
        [ "$nv" = "$s" ] && { MSG="$(t 'Annulé.')"; return; }
        if tmux has-session -t "=$nv" 2>/dev/null; then MSG="$(t 'La session '\''{1}'\'' existe déjà.' "$nv")"; return; fi
        tmux rename-session -t "=$s" "$nv" || { MSG="$(t 'Échec du renommage.')"; return; }
        d=$(awk -F'|' -v s="$s" '$1 == s {print $2}' "$REGISTRE" 2>/dev/null)
        if [ -n "$d" ]; then reg_retirer "$s"; reg_ajouter "$nv" "$d"; fi
        MSG="$(t 'Session renommée en '\''{1}'\''.' "$nv")"
    else
        tmux rename-window -t "=$s:$i" "$nv" && MSG="$(t 'Fenêtre renommée en '\''{1}'\''.' "$nv")"
    fi
}

# Rouvre les sessions du registre qui n'existent plus (conversation reprise avec --continue)
action_restaurer() {
    local s d n=0 out idx wid mode
    if [ ! -s "$REGISTRE" ]; then MSG="$(t 'Rien à rouvrir.')"; return; fi
    while IFS='|' read -r s d; do
        [ -d "$d" ] || continue
        tmux has-session -t "=$s" 2>/dev/null && continue
        out=$(tmux new-session -d $(taille_client) -s "$s" -n "$s-1" -c "$d" -P -F '#{window_index}|#{window_id}' </dev/null) || continue
        IFS='|' read -r idx wid <<< "$out"
        mode=""; a_conversation "$d" && [ -z "$(claude_ouvert_dans "$d")" ] && mode="--continue"
        lancer_claude "$wid" "$s-1" "$mode" noask
        n=$((n + 1))
    done < "$REGISTRE"
    MSG="$(t '{1} session(s) rouverte(s).' "$n")"
}

# ---------- Fermeture propre : Claude sauvegarde, puis on ferme ----------
# attendre_claude <session> <index> <délai_s> : 0 = terminé (ou jamais vu au travail après 20 s) ; 1 = délai dépassé ; 2 = abandon (Échap)
attendre_claude() {
    local t=0 vu=0 calme=0 st cmd k
    while (( t < $3 )); do
        if [ -t 0 ]; then if IFS= read -rsn1 -t 2 k && [ "$k" = $'\e' ]; then return 2; fi; else sleep 2; fi
        t=$(( t + 2 ))
        cmd=$(tmux display-message -p -t "=$1:$2" '#{pane_current_command}' 2>/dev/null)
        st=$(etat_claude "$1" "$2" "$cmd")
        if [ "$st" = "travaille" ]; then vu=1; calme=0
        elif (( vu )); then calme=$(( calme + 1 )); (( calme >= 2 )) && { printf '\r\e[K'; return 0; }
        elif (( t >= 20 )); then printf '\r\e[K'; return 0; fi   # jamais vu au travail : la vérification du résultat tranchera
        printf "$(t '\r  Claude travaille… %ss  (Échap = abandonner)\e[K')" "$t"
    done
    printf '\r\e[K'; return 1
}

# sauvegarder_fenetre <session> <index> <notes|git|commit> : 0 = fait et vérifié ; sinon MSG explique
#   notes  = écrire NOTES.md dans le projet · git = NOTES.md + commit + push · commit = commit + push seulement
sauvegarder_fenetre() {
    local s="$1" i="$2" mode="$3" tgt cmd dir st consigne marker rc ok=1 enc
    tgt="=$s:$i"
    cmd=$(tmux display-message -p -t "$tgt" '#{pane_current_command}' 2>/dev/null)
    dir=$(tmux display-message -p -t "$tgt" '#{pane_current_path}' 2>/dev/null)
    st=$(etat_claude "$s" "$i" "$cmd")
    if [ "$st" = "—" ]; then
        case "$cmd" in
            bash|zsh|sh|fish|dash) printf "$(t '  %s:%s — Claude ne tourne pas, rien à sauvegarder.\n')" "$s" "$i"; return 0 ;;
            *) MSG="$(t 'Commande inconnue '\''{1}'\'' dans {2}:{3} : fenêtre laissée ouverte.' "$cmd" "$s" "$i")"; return 1 ;;
        esac
    fi
    if [ "$st" = "travaille" ]; then MSG="$(t 'Claude travaille encore dans {1}:{2} : attends qu'\''il ait fini.' "$s" "$i")"; return 1; fi
    if [ "$st" = "approbation" ]; then MSG="$(t 'Une demande d'\''approbation attend une réponse dans {1}:{2} : réponds-y d'\''abord.' "$s" "$i")"; return 1; fi
    if [ "$mode" != notes ] && ! git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
        MSG="$(t '{1} n'\''est pas un dépôt git.' "$dir")"; return 1
    fi
    enc="$(t 'Ne commite jamais de secrets (.env, clés, jetons).')"
    case "$mode" in
        notes)  consigne="$(t 'La session va être fermée. Écris (ou mets à jour) le fichier {1}/NOTES.md avec l'\''essentiel pour reprendre plus tard : ce qui est fait, ce qui reste à faire, décisions prises, fichiers touchés, points d'\''attention. Réponds FINI quand c'\''est écrit.' "$dir")" ;;
        git)    consigne="$(t 'La session va être fermée. 1) Écris (ou mets à jour) le fichier {1}/NOTES.md avec l'\''essentiel pour reprendre plus tard : fait, reste à faire, décisions, fichiers touchés, points d'\''attention. 2) Fais un commit de tout le travail avec un message clair, puis git push. {2} Si le push échoue, explique pourquoi. Réponds FINI.' "$dir" "$enc")" ;;
        commit) consigne="$(t 'Fais un commit de tout le travail en cours avec un message clair, puis git push. {1} Si le push échoue, explique pourquoi. Réponds FINI.' "$enc")" ;;
    esac
    marker=$(mktemp)
    printf "$(t '  %s:%s — consigne envoyée à Claude…\n')" "$s" "$i"
    tmux send-keys -t "$tgt" -l -- "$consigne"; sleep 0.4; tmux send-keys -t "$tgt" Enter
    attendre_claude "$s" "$i" 180; rc=$?
    case $rc in
        1) MSG="$(t 'Pas de fin détectée dans {1}:{2} (délai ou permission en attente) : fenêtre laissée ouverte.' "$s" "$i")"; ok=0 ;;
        2) MSG="$(t 'Abandonné : fenêtre {1}:{2} laissée ouverte.' "$s" "$i")"; ok=0 ;;
    esac
    # Vérification : on ne ferme que si le résultat est bien là
    if (( ok )) && [ "$mode" != commit ] && ! { [ -f "$dir/NOTES.md" ] && [ "$dir/NOTES.md" -nt "$marker" ]; }; then
        MSG="$(t 'NOTES.md n'\''a pas été écrit dans {1} : fenêtre laissée ouverte.' "$dir")"; ok=0
    fi
    if (( ok )) && [ "$mode" != notes ]; then
        if [ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]; then
            MSG="$(t 'Des fichiers ne sont pas commités dans {1} : fenêtre laissée ouverte.' "$dir")"; ok=0
        elif git -C "$dir" status -sb 2>/dev/null | head -n1 | grep -q 'ahead'; then
            MSG="$(t 'Commit fait mais pas poussé ({1}) : fenêtre laissée ouverte.' "$dir")"; ok=0
        fi
    fi
    rm -f "$marker"
    (( ok ))
}

# quitter_claude <session> <index> : /exit (ferme aussi la session remote), attend le retour au shell
quitter_claude() {
    local n=0 cmd
    tmux send-keys -t "=$1:$2" "/exit" Enter
    while (( n < 10 )); do
        sleep 1; n=$(( n + 1 ))
        cmd=$(tmux display-message -p -t "=$1:$2" '#{pane_current_command}' 2>/dev/null)
        case "$cmd" in claude|node|[0-9]*) ;; *) return 0 ;; esac
    done
}

# lancer_fermeture <notes|git|commit|rien> <fermer:1|0> <S|W> <session> <index> <fenêtre> : lance la fermeture EN ARRIÈRE-PLAN
# (la consigne est tapée dans la fenêtre elle-même : on la voit s'exécuter, et on peut travailler ailleurs)
lancer_fermeture() {
    local cible="${6:-$4}"; [ "$3" = S ] && cible="$4"
    if [ "$3" = W ] && [ -n "$(tmux show-options -wqv -t "=$4:$5" @ferme 2>/dev/null)" ]; then
        MSG="$(t 'Fermeture déjà en cours pour {1}.' "$cible")"; return
    fi
    [ "$3" = W ] && tmux set-option -w -t "=$4:$5" @ferme 1 2>/dev/null
    setsid nohup "$SCRIPT" --fermer-tache "$1" "$2" "$3" "$4" "$5" "$6" >/dev/null 2>&1 </dev/null &
    MSG="$(t 'Fermeture de {1} lancée : elle se déroule dans la fenêtre, tu peux continuer ailleurs.' "$cible")"
}

# avis <texte> : message tmux sur tous les clients (la fermeture tourne en arrière-plan, sans écran)
avis() {
    local c
    printf '%s  %s\n' "$(date '+%F %T')" "$1" >> "$CONF_DIR/fermeture.log" 2>/dev/null
    while read -r c; do tmux display-message -c "$c" -d 8000 "tm : $1"; done < <(tmux list-clients -F '#{client_name}' 2>/dev/null)
}

# fermer_tache <mode> <fermer> <S|W> <session> <index> <fenêtre> : le travail de fermeture (appelé par --fermer-tache)
fermer_tache() {
    local mode="$1" fermer="$2" ty="$3" s="$4" i="$5" w="$6" idx
    local -a cibles=()
    MSG=""
    if [ "$ty" = W ]; then
        cibles=("$s:$i")
        if [ "$mode" != rien ]; then sauvegarder_fenetre "$s" "$i" "$mode" || { tmux set-option -wu -t "=$s:$i" @ferme 2>/dev/null; avis "$MSG"; return; }; fi
        if (( ! fermer )); then tmux set-option -wu -t "=$s:$i" @ferme 2>/dev/null; avis "$(t 'Fait pour {1}:{2}.' "$s" "$i")"; return; fi
        if [ "$mode" = rien ]; then quitter_claudes "$s:$i" >/dev/null; else quitter_claude "$s" "$i"; fi
        tmux kill-window -t "=$s:$i" 2>/dev/null
        tmux has-session -t "=$s" 2>/dev/null || reg_retirer "$s"
        if [ "$mode" = rien ]; then avis "$(t 'Fenêtre '\''{1}'\'' fermée.' "$w")"; else avis "$(t 'Sauvegardé et fermé : fenêtre '\''{1}'\''.' "$w")"; fi
    else
        mapfile -t cibles < <(tmux list-windows -t "=$s" -F "$s:#{window_index}" 2>/dev/null)
        tmux list-windows -t "=$s" -F '#{window_index}' 2>/dev/null | while read -r idx; do tmux set-option -w -t "=$s:$idx" @ferme 1 2>/dev/null; done
        if [ "$mode" != rien ]; then
            while read -r idx; do
                sauvegarder_fenetre "$s" "$idx" "$mode" || { tmux list-windows -t "=$s" -F '#{window_index}' | while read -r j; do tmux set-option -wu -t "=$s:$j" @ferme 2>/dev/null; done; avis "$MSG"; return; }
            done < <(tmux list-windows -t "=$s" -F '#{window_index}')
        fi
        if (( ! fermer )); then avis "$(t 'Fait pour la session '\''{1}'\''.' "$s")"; return; fi
        if [ "$mode" = rien ]; then quitter_claudes "${cibles[@]}" >/dev/null; else for idx in "${cibles[@]}"; do quitter_claude "${idx%%:*}" "${idx##*:}"; done; fi
        tmux kill-session -t "=$s" 2>/dev/null; reg_retirer "$s"
        if [ "$mode" = rien ]; then avis "$(t 'Session '\''{1}'\'' fermée.' "$s")"; else avis "$(t 'Sauvegardé et fermé : session '\''{1}'\''.' "$s")"; fi
    fi
}

# fermer_propre <notes|git|commit|rien> <fermer:1|0> : agit sur la ligne sélectionnée (S = session entière, W = fenêtre)
fermer_propre() {
    local mode="$1" fermer="$2" s i w ty
    IFS='|' read -r s i w _ _ _ _ ty <<< "${ITEMS[$SEL]}"
    if [ "$mode" != notes ] && [ "$mode" != rien ]; then
        confirmer "$(t 'Commit + push du projet de '\''{1}'\'' ?' "$s")" || { MSG="$(t 'Annulé.')"; return; }
    fi
    lancer_fermeture "$mode" "$fermer" "$ty" "$s" "$i" "$w"
}

# Sous-menu Réglages
action_reglages() {
    local pd="$PROJETS_DIR"; (( ${#pd} > 28 )) && pd="…${pd: -27}"
    CH_K=(m c t b a l h)
    CH_L=("Remote Control" "$(t 'Dossier des projets')" "$(t 'Raccourci Ctrl+b m')" "$(t "Barre d'onglets")" "$(t "Alertes d'approbation")" "Langue / Language" "$(t 'Aide-mémoire tmux')")
    CH_D=("$(t "$REMOTE_MODE")" "$pd" "${ETAT_PLAIN//[✔]/ok}" "$(t "$BARRE")" "$(t "$VEILLE")" "$([ "$LANGUE" = en ] && echo English || echo Français)" "")
    CH_C=("$VERT" "$GRIS" "$GRIS" "$VERT" "$VERT" "$VERT" "")
    CH_DEF=0
    dialogue "$(t 'Réglages')" "$(t 'Touchez un réglage pour le changer')" || return
    case "$REPONSE" in
        m) action_remote ;;
        c) printf '\e[2J\e[H'; configurer_projets && MSG="$(t 'Dossier des projets : {1}' "$PROJETS_DIR")" ;;
        t) installer_raccourci ;;
        a) action_veille ;;
        b) action_barre ;;
        l) action_langue ;;
        h) aide_memoire ;;
    esac
}

# Renomme la ligne sélectionnée : la session (ligne de session) ou la fenêtre
action_renommer_ligne() {
    local ty
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r _ _ _ _ _ _ _ ty <<< "${ITEMS[$SEL]}"
    if [ "$ty" = S ]; then action_renommer session; else action_renommer fenetre; fi
}

# Fermeture sans sauvegarde de la ligne sélectionnée (session entière ou fenêtre)
# dialogue_fermer : choix de fermeture (boîte cliquable) pour la ligne visée ; renvoie 0 si une action a été lancée
dialogue_fermer() {
    local s i w ty ks k
    (( ${#ITEMS[@]} == 0 )) && return 1
    IFS='|' read -r s i w _ _ _ _ ty <<< "${ITEMS[$SEL]}"
    ks=$SEL
    for k in "${!ITEMS[@]}"; do
        IFS='|' read -r _ _ _ _ _ _ _ t2 <<< "${ITEMS[$k]}"; [ "$t2" = S ] && [ "${ITEMS[$k]%%|*}" = "$s" ] && ks=$k
    done
    CH_K=(); CH_L=(); CH_D=(); CH_C=(); CH_LC=(); CH_TC="$ROUGE"; CH_DEF=0
    if [ "$ty" != S ]; then
        CH_K+=(1 2 3); CH_L+=("$(t 'Fermer fenêtre : notes seules')" "$(t 'Fermer fenêtre : notes + push')" "$(t 'Fermer fenêtre : sans sauver')"); CH_D+=("" "★" ""); CH_C+=("" "$VERT" ""); CH_LC+=("$ROUGE" "$ROUGE" "$ROUGE")
        CH_DEF=1
    fi
    CH_K+=(4 5 g Z); CH_L+=("$(t 'Fermer session : notes + push')" "$(t 'Fermer session : sans sauver')" "$(t 'Commit + push seul')" "$(t 'Fermer tout')")
    CH_D+=("" "" "$(t 'sans fermer')" "$(t 'toutes les sessions')"); CH_C+=("" "" "" "$ROUGE"); CH_LC+=("$ROUGE" "$ROUGE" "" "$ROUGE")
    [ "$ty" = S ] && CH_DEF=0
    dialogue "$(t 'Fermer')" "$(t '{1} · session {2}' "${w:-$s}" "$s")" || { MSG="$(t 'Annulé.')"; return 1; }
    case "$REPONSE" in
        1) fermer_propre notes 1 ;;
        2) fermer_propre git 1 ;;
        3) action_fermer_ligne ;;
        4) SEL=$ks; fermer_propre git 1 ;;
        5) SEL=$ks; action_fermer_ligne ;;
        g) fermer_propre commit 0 ;;
        Z) action_fermer_tout ;;
    esac
    return 0
}

# epingler_ligne : espace sur une fenêtre = (dé)épingler son onglet dans la barre ; sur une session = toutes ses fenêtres
epingler_ligne() {
    local s i w ty k idx tous=1
    IFS='|' read -r s i w _ _ _ _ ty <<< "${ITEMS[$SEL]}"
    if [ "$ty" = S ]; then
        while read -r idx; do [ -n "${PINNED[$s:$idx]}" ] || tous=0; done < <(tmux list-windows -t "=$s" -F '#{window_index}' 2>/dev/null)
        while read -r idx; do
            if (( tous )); then tmux set-option -wu -t "=$s:$idx" @epingle 2>/dev/null; else tmux set-option -w -t "=$s:$idx" @epingle 1 2>/dev/null; fi
        done < <(tmux list-windows -t "=$s" -F '#{window_index}' 2>/dev/null)
        if (( tous )); then MSG="$(t 'Session '\''{1}'\'' : fenêtres retirées de la barre.' "$s")"; else MSG="$(t 'Session '\''{1}'\'' : fenêtres épinglées dans la barre.' "$s")"; fi
    elif [ -n "${PINNED[$s:$i]}" ]; then
        tmux set-option -wu -t "=$s:$i" @epingle 2>/dev/null; MSG="$(t 'Fenêtre '\''{1}'\'' retirée de la barre.' "$w")"
    else
        tmux set-option -w -t "=$s:$i" @epingle 1 2>/dev/null; MSG="$(t 'Fenêtre '\''{1}'\'' épinglée dans la barre.' "$w")"
    fi
}

action_fermer_ligne() {
    local ty
    IFS='|' read -r _ _ _ _ _ _ _ ty <<< "${ITEMS[$SEL]}"
    if [ "$ty" = S ]; then action_fermer_session; else action_fermer_fenetre; fi
}

# quitter_claudes <session:index>... : envoie /exit à chaque Claude (ferme aussi sa session Remote côté claude.ai : sans ça elle reste
# « fantôme » dans la liste) et attend jusqu'à 10 s qu'ils soient sortis ; ceux qui restent seront tués par la fermeture.
quitter_claudes() {
    local t cmd n=0 vivants
    printf "$(t '\n  %sArrêt de Claude…%s\n')" "$DIM" "$RST"
    for t in "$@"; do
        cmd=$(tmux display-message -p -t "=$t" '#{pane_current_command}' 2>/dev/null)
        case "$cmd" in claude|node|[0-9]*) tmux send-keys -t "=$t" Escape; sleep 0.3; tmux send-keys -t "=$t" "/exit" Enter ;; esac
    done
    while (( n < 10 )); do
        sleep 1; n=$(( n + 1 )); vivants=0
        for t in "$@"; do
            cmd=$(tmux display-message -p -t "=$t" '#{pane_current_command}' 2>/dev/null)
            case "$cmd" in claude|node|[0-9]*) vivants=1 ;; esac
        done
        (( vivants )) || break
    done
}

action_fermer_fenetre() {
    local s i w
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s i w _ <<< "${ITEMS[$SEL]}"
    if confirmer "$(t 'Fermer la fenêtre '\''{1}'\'' de la session '\''{2}'\'' ?' "$w" "$s")"; then
        lancer_fermeture rien 1 W "$s" "$i" "$w"
    else
        MSG="$(t 'Annulé.')"
    fi
}

action_fermer_session() {
    local s extra=""
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s _ <<< "${ITEMS[$SEL]}"
    [ "$s" = "$CUR_S" ] && extra="$(t ' (c'\''est ta session actuelle)')"
    if confirmer "$(t 'Fermer la session '\''{1}'\'' et tout ce qui y tourne{2} ?' "$s" "${extra}")"; then
        lancer_fermeture rien 1 S "$s" 0 ""
    else
        MSG="$(t 'Annulé.')"
    fi
}

action_fermer_tout() {
    (( ${#ITEMS[@]} == 0 )) && return
    if confirmer "$(t 'Tout fermer : TOUTES les sessions et tout ce qui y tourne (Claude inclus) ?')"; then
        local -a cibles; mapfile -t cibles < <(tmux list-windows -a -F '#{session_name}:#{window_index}' 2>/dev/null)
        quitter_claudes "${cibles[@]}"
        tmux kill-server 2>/dev/null
        : > "$REGISTRE" 2>/dev/null
        MSG="$(t 'Toutes les sessions ont été fermées.')"
    else
        MSG="$(t 'Annulé.')"
    fi
}

aide_titre() { printf '\n  %s%s%s\n' "$BOLD$CYAN" "$1" "$RST"; }
aide_etroit() { local c; read -r _ c < <(stty size 2>/dev/null); [[ "$c" =~ ^[0-9]+$ ]] && (( c < 76 )); }
aide_sep()   { aide_etroit || printf '  +--------------------+--------------------------------------------+\n'; }
aide_ligne() {
    local c
    if aide_etroit; then
        read -r _ c < <(stty size 2>/dev/null); padr "$1" 13; local k="$PAD"; padr "$2" $(( c - 17 ))
        printf ' %s%s%s %s\n' "$VERT" "$k" "$RST" "$PAD"; return
    fi
    padr "$1" 18; local a="$PAD"
    padr "$2" 42
    printf '  | %s | %s |\n' "$a" "$PAD"
}

aide_memoire() {
    printf '\e[2J\e[H'
    printf "$(t '\n  %s=== Aide-mémoire tmux ===%s\n')" "$BOLD$CYAN" "$RST"
    printf "$(t '  %sRappel : appuie sur Ctrl+b, RELÂCHE, puis sur la touche suivante.%s\n')" "$JAUNE" "$RST"
    printf "$(t '  %sChaque session/fenêtre créée ici lance : %s %s <projet>-<n>%s\n')" "$DIM" "$CLAUDE_BIN" "$CLAUDE_OPTS" "$RST"

    aide_titre "SESSIONS"
    aide_sep
    aide_ligne "Ctrl+b  m"        "$(t 'Ouvrir ce menu (à installer avec t)')"
    aide_ligne "Ctrl+b  s"        "$(t 'Liste des sessions (flèches + Entrée)')"
    aide_ligne "Ctrl+b  (  /  )"  "$(t 'Session précédente / suivante')"
    aide_ligne 'Ctrl+b  $'        "$(t 'Renommer la session courante')"
    aide_ligne "Ctrl+b  d"        "$(t 'Détacher (tout continue en arrière-plan)')"
    aide_sep

    aide_titre "$(t 'FENÊTRES')"
    aide_sep
    aide_ligne "Ctrl+b  w"        "$(t 'Arbre de toutes les sessions et fenêtres')"
    aide_ligne "Ctrl+b  c"        "$(t 'Nouvelle fenêtre (sans Claude)')"
    aide_ligne "Ctrl+b  ,"        "$(t 'Renommer la fenêtre courante')"
    aide_ligne "Ctrl+b  n  /  p"  "$(t 'Fenêtre suivante / précédente')"
    aide_ligne "$(t 'Ctrl+b  0 à 9')"    "$(t 'Aller à la fenêtre n°')"
    aide_ligne "Ctrl+b  &"        "$(t 'Fermer la fenêtre courante')"
    aide_sep

    aide_titre "$(t PANNEAUX)"
    aide_sep
    aide_ligne "Ctrl+b  %"        "$(t 'Diviser gauche / droite')"
    aide_ligne 'Ctrl+b  "'        "$(t 'Diviser haut / bas')"
    aide_ligne "$(t 'Ctrl+b  flèches')"  "$(t 'Changer de panneau')"
    aide_ligne "Ctrl+b  z"        "$(t 'Agrandir / réduire le panneau')"
    aide_ligne "Ctrl+b  x"        "$(t 'Fermer le panneau')"
    aide_sep

    printf "$(t '\n  Appuie sur une touche pour revenir au menu...')"
    read -rsn1 _
    printf '\e[2J'
}

# ---------- Fiche d'informations (touche i) ----------
declare -gA CV=()     # infos de la conversation Claude (remplies par conv_info)

# conv_info <dossier du projet> : lit la dernière conversation Claude du dossier (python3 requis)
conv_info() {
    local k v
    CV=()
    command -v python3 >/dev/null 2>&1 || { CV[erreur]="python3 absent"; return; }
    while IFS='=' read -r k v; do [ -n "$k" ] && CV[$k]="$v"; done < <(python3 - "$(dossier_claude "$1")" 2>/dev/null <<'PY'
import sys, os, json, glob, collections, re, datetime
fs = glob.glob(os.path.join(sys.argv[1], '*.jsonl'))
if not fs:
    print('vide=1'); sys.exit()
f = max(fs, key=os.path.getmtime)
def loc(t):
    try: return datetime.datetime.fromisoformat(t.replace('Z', '+00:00')).astimezone().strftime('%d/%m %Hh%M')
    except Exception: return t or ''
titre = sid = deb = fin = ver = mode = branche = ''
nu = remote = 0
calls = {}
tools = collections.Counter(); skills = collections.Counter(); models = collections.Counter()
for l in open(f, errors='replace'):
    try: e = json.loads(l)
    except Exception: continue
    t = e.get('type'); ts = e.get('timestamp')
    if ts: deb = deb or ts; fin = ts
    titre = e.get('aiTitle') or titre
    sid = e.get('sessionId') or sid
    ver = e.get('version') or ver
    branche = e.get('gitBranch') or branche
    if t == 'permission-mode' and e.get('permissionMode'): mode = e['permissionMode']
    if t == 'bridge-session' or e.get('bridgeSessionId'): remote = 1
    m = e.get('message')
    if t == 'user' and isinstance(m, dict) and not e.get('isMeta'):
        c = m.get('content')
        if isinstance(c, str):
            nu += 1
            for x in re.findall(r'<command-name>/?([^<\s]+)</command-name>', c): skills[x] += 1
        elif isinstance(c, list) and any(isinstance(b, dict) and b.get('type') == 'text' for b in c): nu += 1
    if t == 'assistant' and isinstance(m, dict):
        if m.get('model'): models[m['model']] += 1
        if m.get('usage') and m.get('id'): calls[m['id']] = m['usage']
        c = m.get('content')
        if isinstance(c, list):
            for b in c:
                if isinstance(b, dict) and b.get('type') == 'tool_use':
                    n = b.get('name', '')
                    if n == 'Skill': skills[(b.get('input') or {}).get('skill', '?')] += 1
                    else: tools[n] += 1
cx = lambda u: sum(u.get(k, 0) or 0 for k in ('input_tokens', 'cache_creation_input_tokens', 'cache_read_input_tokens'))
ctx = next((cx(u) for u in reversed(list(calls.values())) if cx(u) > 0), 0)
out = sum((u.get('output_tokens', 0) or 0) for u in calls.values())
top = lambda c, n: ', '.join(f'{k}×{v}' for k, v in c.most_common(n))
print('fichier=' + os.path.basename(f))
for k, v in (('titre', titre), ('sid', sid), ('debut', loc(deb)), ('fin', loc(fin)), ('msgs', nu), ('appels', len(calls)),
             ('modele', models.most_common(1)[0][0] if models else ''), ('ctx', ctx), ('sortie', out),
             ('outils', top(tools, 6)), ('skills', top(skills, 8)), ('mode', mode), ('branche', branche), ('version', ver), ('remote', remote)):
    print(f'{k}={v}')
PY
)
}

ktok() { if (( $1 >= 1000 )); then echo "$(( $1 / 1000 )) k"; else echo "$1"; fi; }

fi_titre() { printf '\n  %s┌─ %s ─%s\n' "$BOLD$CYAN" "$1" "$RST"; }
fi_ligne() {
    local cols=${COLUMNS_FI:-100} v="$2"
    (( ${#v} > cols - 26 )) && v="${v:0:cols-27}…"
    printf '  %s│%s %s%-16s%s %s\n' "$CYAN" "$RST" "$GRIS" "$1" "$RST" "$v"
}

# Bloc « projet » : dossier, git, NOTES.md
fi_projet() {
    local dir="$1" br n ab lc nt
    fi_titre "$(t 'PROJET')"
    fi_ligne "$(t 'Dossier')" "$dir"
    if git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
        br=$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null)
        n=$(git -C "$dir" status --porcelain 2>/dev/null | wc -l)
        ab=$(git -C "$dir" status -sb 2>/dev/null | head -n1 | grep -oE '\[.*\]')
        fi_ligne "Git" "$(t 'branche {1} · {2} fichier(s) modifié(s)/non suivi(s){3}' "$br" "$n" "${ab:+ · $ab}")"
        lc=$(git -C "$dir" log -1 --date=format:'%d/%m %Hh%M' --format='%h %s (%cd)' 2>/dev/null)
        fi_ligne "$(t 'Dernier commit')" "${lc:-$(t aucun)}"
    else
        fi_ligne "Git" "$(t 'pas un dépôt git')"
    fi
    if [ -f "$dir/NOTES.md" ]; then nt="$(t 'présent (modifié le {1})' "$(date -r "$dir/NOTES.md" '+%d/%m %Hh%M')")"; else nt="$(t absent)"; fi
    fi_ligne "NOTES.md" "$nt"
}

# Bloc « Claude » (processus) et « Conversation » pour une fenêtre
fi_claude() {
    local s="$1" i="$2" ppid="$3" cmd="$4" dir="$5" p pc rss et args st mdl pct
    st=$(etat_claude "$s" "$i" "$cmd")
    fi_titre "CLAUDE"
    fi_ligne "$(t 'État')" "$(t "$st")"
    for p in $(pgrep -P "$ppid" 2>/dev/null); do
        pc=$(ps -o comm= -p "$p" 2>/dev/null)
        case "$pc" in claude|node|[0-9]*)
            read -r rss et < <(ps -o rss=,etimes= -p "$p" 2>/dev/null)
            args=$(ps -o args= -p "$p" 2>/dev/null)
            fi_ligne "$(t 'Processus')" "$(t 'pid {1} · démarré il y a {2} · mémoire {3} Mo' "$p" "$(age_txt "${et:-0}")" "$(( ${rss:-0} / 1024 ))")"
            fi_ligne "$(t 'Commande')" "$args"
            break ;; esac
    done
    conv_info "$dir"
    fi_titre "$(t 'CONVERSATION (la plus récente du dossier)')"
    if [ -n "${CV[erreur]}" ]; then fi_ligne "Info" "${CV[erreur]}"
    elif [ -n "${CV[vide]}" ]; then fi_ligne "Info" "$(t 'aucune conversation enregistrée')"
    else
        fi_ligne "$(t 'Titre')" "${CV[titre]:-—}"
        fi_ligne "$(t 'Session ID')" "${CV[sid]}"
        fi_ligne "$(t 'Période')" "${CV[debut]} → ${CV[fin]}"
        fi_ligne "$(t 'Échanges')" "$(t '{1} message(s) · {2} appel(s) au modèle' "${CV[msgs]}" "${CV[appels]}")"
        mdl="${CV[modele]}"
        pct=""; [[ "$mdl" == *1m* || "$mdl" == claude-*-5-* ]] && pct=" (~$(( ${CV[ctx]:-0} * 100 / 1000000 )) % de 1 M)" || pct="$(t ' (~{1} % de 200 k, estimation)' "$(( ${CV[ctx]:-0} * 100 / 200000 ))")"
        fi_ligne "$(t 'Modèle')" "${mdl:-—} · Claude Code ${CV[version]:-?}"
        local cp=$(( ${CV[ctx]:-0} * 100 / $([[ "$mdl" == *1m* || "$mdl" == claude-*-5-* ]] && echo 1000000 || echo 200000) )) cb="" cn
        (( cp > 100 )) && cp=100; cn=$(( (cp + 2) / 5 ))
        for (( cb_i = 1; cb_i <= 20; cb_i++ )); do (( cb_i <= cn )) && cb+="█" || cb+="░"; done
        fi_ligne "$(t 'Remplissage')" "$cb $cp %"
        fi_ligne "$(t Contexte)" "$(t '{1} tokens{2} · sorties cumulées {3}' "$(ktok "${CV[ctx]:-0}")" "$pct" "$(ktok "${CV[sortie]:-0}")")"
        fi_ligne "Skills / cmd" "${CV[skills]:-$(t aucun)}"
        fi_ligne "$(t 'Outils')" "${CV[outils]:-$(t aucun)}"
        fi_ligne "Permissions" "${CV[mode]:-—} · Remote Control : $([ "${CV[remote]}" = 1 ] && t oui || t non)"
        fi_titre "$(t 'UTILISATION GLOBALE (toutes les conversations)')"
        usage_globale
    fi
}

# usage_globale : tokens (entrée+cache écrit / cache lu / sortie) sur aujourd'hui et 7 jours, tous projets (un appel = un message.id)
usage_globale() {
    local l
    while read -r l; do fi_ligne "${l%%|*}" "${l#*|}"; done < <(python3 -I - <<'PY' 2>/dev/null
import glob, json, os, time, datetime
now = time.time()
mid = datetime.datetime.now().replace(hour=0, minute=0, second=0, microsecond=0).timestamp()
k = lambda n: ('%.1f M' % (n / 1e6)) if n >= 1e6 else ('%d k' % (n // 1000))
tot = {'Aujourd\'hui': [0, 0, 0, 0, mid], '7 jours': [0, 0, 0, 0, now - 7 * 86400]}
for f in glob.glob(os.path.expanduser('~/.claude/projects/*/*.jsonl')):
    if os.path.getmtime(f) < now - 7 * 86400: continue
    seen = set()
    for l in open(f, errors='replace'):
        if '"usage"' not in l: continue
        try: e = json.loads(l); m = e['message']; u = m['usage']; ts = datetime.datetime.fromisoformat(e['timestamp'].replace('Z', '+00:00')).timestamp()
        except Exception: continue
        if m.get('id') in seen: continue
        seen.add(m.get('id'))
        for v in tot.values():
            if ts >= v[4]:
                v[0] += (u.get('input_tokens') or 0) + (u.get('cache_creation_input_tokens') or 0)
                v[1] += u.get('cache_read_input_tokens') or 0; v[2] += u.get('output_tokens') or 0; v[3] += 1
for n, v in tot.items():
    print('%s|%d appel(s) · entrée %s · cache lu %s · sortie %s' % (n, v[3], k(v[0]), k(v[1]), k(v[2])))
PY
)
}

fiche_fenetre() {
    local s="$1" i="$2" cre nwin att np ppid cmd dir sz act w
    IFS='|' read -r cre nwin att np ppid cmd dir sz act w < <(tmux display-message -p -t "=$s:$i" '#{session_created}|#{session_windows}|#{session_attached}|#{window_panes}|#{pane_pid}|#{pane_current_command}|#{pane_current_path}|#{pane_width}x#{pane_height}|#{window_activity}|#{window_name}')
    printf "$(t '\n  %s◆ Fiche · fenêtre %s%s%s (session %s)%s\n')" "$BOLD$CYAN" "$RST$BOLD" "$w" "$RST$BOLD$CYAN" "$s" "$RST"
    fi_titre "TMUX"
    fi_ligne "$(t 'Session')" "$(t '{1} · créée le {2} · {3} fenêtre(s) · {4} client(s)' "$s" "$(date -d "@$cre" '+%d/%m %Hh%M')" "$nwin" "$att")"
    fi_ligne "$(t 'Fenêtre')" "$(t 'n° {1} · {2} · {3} panneau(x) · {4}' "$i" "$w" "$np" "$sz")"
    fi_ligne "$(t 'Activité')" "$(t 'il y a {1}' "$(age_txt $(( $(date +%s) - act )))")"
    fi_ligne "$(t 'Commande')" "$cmd (pid $ppid)"
    fi_projet "$dir"
    fi_claude "$s" "$i" "$ppid" "$cmd" "$dir"
}

fiche_session() {
    local s="$1" i="$2" cre nwin att dir idx w cmd ppid d st
    IFS='|' read -r cre nwin att < <(tmux display-message -p -t "=$s:" '#{session_created}|#{session_windows}|#{session_attached}')
    printf "$(t '\n  %s◆ Fiche · session %s%s\n')" "$BOLD$CYAN" "$s" "$RST"
    fi_titre "$(t 'SESSION')"
    fi_ligne "$(t 'Nom')" "$s"
    fi_ligne "$(t 'Créée')" "$(t 'le {1} · {2} fenêtre(s) · {3} client(s) attaché(s)' "$(date -d "@$cre" '+%d/%m %Hh%M')" "$nwin" "$att")"
    fi_titre "$(t 'FENÊTRES')"
    while IFS='|' read -r idx w cmd ppid d; do
        st=$(etat_claude "$s" "$idx" "$cmd")
        conv_info "$d"
        fi_ligne "$idx · $w" "$(t "$st") · $(ktok "${CV[ctx]:-0}") tokens · ${CV[titre]:-$(t 'sans conversation')}"
        fi_ligne "" "$d"
    done < <(tmux list-windows -t "=$s" -F '#{window_index}|#{window_name}|#{pane_current_command}|#{pane_pid}|#{pane_current_path}')
    dir=$(tmux display-message -p -t "=$s:$i" '#{pane_current_path}' 2>/dev/null)
    fi_projet "${dir:-$HOME}"
    printf "$(t '\n  %sSélectionne une fenêtre (ligne ├ └) puis i pour les détails de sa conversation.%s\n')" "$DIM" "$RST"
}

# ecran_usage : écran « Utilisation » (contexte de la fenêtre visée, session 5 h, limite hebdomadaire) ; p = fiche détaillée, q = fermer
ecran_usage() {
    local cols w=30 s i wid ctx=0 win=200000 cp qs qp qr wk wp wr rest m b x y by="" mdl
    local -a J=(dim. lun. mar. mer. jeu. ven. sam.); [ "$LANGUE" = en ] && J=(Sun Mon Tue Wed Thu Fri Sat)
    read -r _ cols < <(stty size 2>/dev/null); [[ "$cols" =~ ^[0-9]+$ ]] || cols=80
    (( cols - 6 < w )) && w=$(( cols - 6 ))
    IFS='|' read -r s i _ <<< "${ITEMS[$SEL]}"
    wid=$(tmux display-message -p -t "=$s:$i" '#{window_id}' 2>/dev/null)
    read -r ctx mdl < <(python3 -I - "$wid" <<'PY' 2>/dev/null
import glob, json, os, re, sys
h = os.path.expanduser('~/.claude')
for f in glob.glob(h + '/sessions/*.json'):
    try:
        e = json.load(open(f))
        if not (os.path.isdir('/proc/%s' % e['pid']) and (e.get('tmux') or '').split(':')[-1].split('.')[0] == sys.argv[1]): continue
        t = '%s/projects/%s/%s.jsonl' % (h, re.sub('[^A-Za-z0-9]', '-', e.get('cwd', '')), e.get('sessionId'))
        with open(t, 'rb') as fh:
            fh.seek(0, 2); fh.seek(max(0, fh.tell() - 400000)); lines = fh.read().decode('utf-8', 'replace').splitlines()
        for l in reversed(lines):
            try: m = json.loads(l).get('message')
            except Exception: continue
            u = isinstance(m, dict) and m.get('usage')
            c = u and sum(u.get(k, 0) or 0 for k in ('input_tokens', 'cache_creation_input_tokens', 'cache_read_input_tokens'))
            if c: print(c, m.get('model', 'x')); sys.exit()
    except SystemExit: raise
    except Exception: pass
PY
)
    ctx=${ctx:-0}; [[ "$mdl" == *1m* || "$mdl" == claude-*-5-* ]] && win=1000000
    cp=$(( ctx * 100 / win ))
    qs=$(quota_lire five_hour); qp=${qs%%|*}; qr=${qs##*|}
    wk=$(quota_lire seven_day); wp=${wk%%|*}; wr=${wk##*|}
    while true; do
        printf "$(t '\e[2J\e[H\n  %s◆ Utilisation%s\n')" "$BOLD$CYAN" "$RST"
        printf "$(t '\n  %sFenêtre de contexte%s  %s %% utilisé\n  %s\n  %s%s sur %s jetons%s\n')" "$BOLD" "$RST" "$cp" "$(barre_pct "$cp" "$w")" "$GRIS" "$(ktok "$ctx")" "$( ((win == 1000000)) && echo '1 M' || echo '200 k')" "$RST"
        if [ -n "$qp" ]; then
            rest=$(( qr - $(date +%s) )); (( qr == 0 )) && rest=0
            printf "$(t '\n  %sSession actuelle%s  %s %% utilisé\n  %s\n  %sRéinitialisation dans %d h %02d min%s\n')" "$BOLD" "$RST" "$qp" "$(barre_pct "$qp" "$w")" "$GRIS" $(( rest / 3600 )) $(( rest % 3600 / 60 )) "$RST"
        else printf "$(t '\n  %sSession actuelle : pas encore de données (apparaît après la prochaine réponse de Claude).%s\n')" "$GRIS" "$RST"; fi
        if [ -n "$wp" ]; then
            printf "$(t '\n  %sLimite hebdomadaire%s  %s %% utilisé\n  %s\n  %sRéinitialisation : %s %s%s\n')" "$BOLD" "$RST" "$wp" "$(barre_pct "$wp" "$w")" "$GRIS" "${J[$(TZ=${FUSEAU:-UTC} date -d "@$wr" +%w)]}" "$(TZ=${FUSEAU:-UTC} date -d "@$wr" '+%-H h %M')" "$RST"
        fi
        printf "$(t '\n  %s[ p ] Plus de détails%s    %s[ q ] Fermer%s\n')" "$BOLD$CYAN" "$RST" "$BOLD$ROUGE" "$RST"
        printf '\e[6n'; IFS='[;' read -rsd R _ by _; by=$(( by - 1 ))      # ligne d'écran des boutons
        printf '\e[?1000h\e[?1006h'; lire_touche 30; printf '\e[?1000l\e[?1006l'
        case "$KEY" in
            p|P) action_infos ;;
            q|Q|$'\e'|"") return ;;
            MOUSE:*) m="${KEY#MOUSE:}"; [[ "$m" == *M ]] || continue
                IFS=';' read -r b x y <<< "${m%M}"
                [ "$b" = 0 ] && [ "$y" = "$by" ] || continue
                if (( x >= 3 && x <= 22 )); then action_infos; elif (( x >= 27 )); then return; fi ;;
        esac
    done
}

action_infos() {
    local s i ty f cols
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s i _ _ _ _ _ ty <<< "${ITEMS[$SEL]}"
    read -r _ cols < <(stty size 2>/dev/null); COLUMNS_FI=${cols:-100}
    f=$(mktemp)
    if [ "$ty" = S ]; then fiche_session "$s" "$i" > "$f"; else fiche_fenetre "$s" "$i" > "$f"; fi
    if command -v less >/dev/null 2>&1; then
        less -R -P "$(t '  Fiche · q = revenir · ↑↓ = défiler')" "$f"
    else
        cat "$f"; printf "$(t '\n  Appuie sur une touche… ')"; read -rsn1 _
    fi
    rm -f "$f"
}

# ---------- Répondre aux approbations ----------
# repondre_approbation <session> <index> <oui|non> : 0 = envoyé et pris en compte ; 1 = plus de demande ;
#   2 = type de demande non reconnu (réponds dans la fenêtre) ; 3 = envoyé mais la demande est toujours là
repondre_approbation() {
    local s="$1" i="$2" rep="$3" cmd avant apres
    cmd=$(tmux display-message -p -t "=$s:$i" '#{pane_current_command}' 2>/dev/null)
    [ "$(etat_claude "$s" "$i" "$cmd")" = approbation ] || return 1
    avant=$(extrait_lignes "$s" "$i" | cksum)
    if [ "$rep" = oui ]; then
        # On n'envoie Entrée que si l'option « 1. Yes » est bien celle sélectionnée
        tmux capture-pane -p -t "=$s:$i" 2>/dev/null | sed -E 's/[│┃]//g; s/^[[:space:]]+//' | awk 'NF' | tail -n 15 | grep -qE '^❯ *1\. (Yes|Oui)' || return 2
        tmux send-keys -t "=$s:$i" Enter
    else
        tmux send-keys -t "=$s:$i" Escape
    fi
    sleep 1.5
    apres=$(extrait_lignes "$s" "$i" | cksum)
    cmd=$(tmux display-message -p -t "=$s:$i" '#{pane_current_command}' 2>/dev/null)
    if [ "$(etat_claude "$s" "$i" "$cmd")" = approbation ] && [ "$avant" = "$apres" ]; then return 3; fi
    return 0
}

# message_reponse <code> <oui|non> <fenêtre>
message_reponse() {
    case "$1" in
        0) [ "$2" = oui ] && echo "$(t 'Approuvé dans {1}.' "$3")" || echo "$(t 'Refusé dans {1}.' "$3")" ;;
        1) echo "$(t 'Plus aucune demande en attente dans {1}.' "$3")" ;;
        2) echo "$(t 'Demande non reconnue dans {1} : réponds directement dans la fenêtre (Entrée).' "$3")" ;;
        3) echo "$(t 'Réponse envoyée dans {1}, mais la demande est toujours affichée.' "$3")" ;;
    esac
}

# Menu : a = approuver, d = refuser la demande de la fenêtre sélectionnée (texte affiché, confirmation)
action_repondre() {
    local rep="$1" s i w ty st cmd l q
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s i w _ _ _ st ty <<< "${ITEMS[$SEL]}"
    if [ "$ty" = S ]; then MSG="$(t 'Place le curseur sur la fenêtre qui attend (ligne ├ └).')"; return; fi
    if [ "$st" != approbation ]; then MSG="$(t 'Aucune demande en attente dans {1}.' "$w")"; return; fi
    printf "$(t '\e[2J\e[H\n  %s⚠ Demande en attente%s  %s%s%s (session %s)\n\n')" "$ROUGE$BOLD" "$RST" "$BOLD" "$w" "$RST" "$s"
    while IFS= read -r l; do printf '  %s\n' "${l:0:100}"; done < <(extrait_lignes "$s" "$i")
    [ "$rep" = oui ] && q="$(t 'Approuver (option 1 : Yes) ?')" || q="$(t 'Refuser (Échap) ?')"
    confirmer "$q" || { MSG="$(t 'Annulé.')"; return; }
    repondre_approbation "$s" "$i" "$rep"; MSG=$(message_reponse $? "$rep" "$w")
}

# ---------- Alertes d'approbation (popup) ----------
# alerte <session> <index> : popup affiché par la veille ; Entrée = aller répondre
alerte() {
    local s="$1" i="$2" w l
    w=$(tmux display-message -p -t "=$s:$i" '#{window_name}' 2>/dev/null)
    printf "$(t '\e[?25l\n  %s⚠ Approbation demandée%s  %s%s%s (session %s)\n\n')" "$ROUGE$BOLD" "$RST" "$BOLD" "$w" "$RST" "$s"
    while IFS= read -r l; do printf '  %s\n' "${l:0:86}"; done < <(extrait_lignes "$s" "$i")
    # Compte à rebours : les touches sont avalées pour qu'une frappe en cours ne réponde pas par erreur
    local fin rest
    fin=$(( ${EPOCHREALTIME/./} / 1000 + 2500 ))
    while :; do
        rest=$(( fin - ${EPOCHREALTIME/./} / 1000 )); (( rest <= 0 )) && break
        printf "$(t '\r  %s⏳ Réponse possible dans %s s — les touches sont ignorées%s\e[K')" "$JAUNE" "$(( (rest + 999) / 1000 ))" "$RST"
        read -rsN100 -t 0.2 _
    done
    while read -rsn1 -t 0.05 _; do :; done
    printf "$(t '\r\e[K  %sa%s approuver · %sd%s refuser · %s↵%s aller dans la fenêtre · %sÉchap%s ignorer ')" "$VERT$BOLD" "$RST" "$ROUGE$BOLD" "$RST" "$CYAN$BOLD" "$RST" "$CYAN$BOLD" "$RST"
    lire_touche
    case "$KEY" in
        "") tmux select-window -t "=$s:$i" 2>/dev/null; tmux switch-client -t "=$s" 2>/dev/null ;;
        a|d) local r=oui rc; [ "$KEY" = d ] && r=non
             repondre_approbation "$s" "$i" "$r"; rc=$?
             printf '\n\n  %s' "$(message_reponse $rc "$r" "$w")"; sleep 1.5 ;;
    esac
    exit 0
}

# ---------- Barre d'onglets (barre d'état tmux en haut, 1 ligne) ----------
# TOUS les onglets sont toujours à la même place, dans l'ordre du menu (1, 2, 3… toutes sessions confondues) ; seul
# l'onglet de la fenêtre affichée change de couleur (calculé par tmux : instantané). « │ » sépare deux fenêtres d'une même
# session, « ┃ » sépare deux sessions. Ctrl+b puis le chiffre (1-9, 0 = 10) saute à la fenêtre, même dans une autre session ;
# le clic de souris aussi. Les raccourcis sont des commandes tmux natives (aucun processus lancé).
# Options tmux utilisées (globales) : @barre (les onglets), @appr (nb de demandes en attente).
BARRE_OPTS=(status status-position status-interval status-style status-left status-left-length status-right status-right-length
            window-status-format window-status-current-format window-status-separator 'status-format[0]' 'status-format[1]')
BAR_STRIP=""; BAR_APPR=""; BAR_KEYS=""; BAR_CIBLE=""; BAR_H=""; BAR_REM=""; BAR_CH=""; BAR_MODE=""; BAR_HL=""; BAR_HR=""; BAR_STRIPC=""

# remote_badge : texte coloré de l'indicateur Remote (barre d'état)
remote_badge() {
    case "$REMOTE_MODE" in
        jamais)   echo '#[fg=colour243]○ non' ;;
        demander) echo '#[fg=colour179]◐ choix' ;;
        *)        echo '#[fg=colour114]● oui' ;;
    esac
}

# remote_dot : seulement le point d'état Remote (version étroite de la barre)
remote_dot() {
    case "$REMOTE_MODE" in
        jamais)   echo '#[fg=colour243]○' ;;
        demander) echo '#[fg=colour179]◐' ;;
        *)        echo '#[fg=colour114]●' ;;
    esac
}

# mini_barre <pct> : MINI = 4 cases colorées + pourcentage, pour la barre d'état tmux
mini_barre() {
    local p=$1 w=${2:-4} n f b="" e="" c=colour114
    (( p >= 60 )) && c=colour179; (( p >= 85 )) && c=colour204
    n=$(( (p * w + 50) / 100 ))
    # ━ ─ (box drawing) : largeur 1 partout ; ▰▱ s'affichaient sur 2 colonnes sur mobile → la ligne 2 débordait sur une 3e ligne
    for (( f = 1; f <= w; f++ )); do (( f <= n )) && b+="━" || e+="─"; done
    MINI="#[fg=$c]$b#[fg=colour239]$e#[fg=colour250]$p%"
}

# remote_fenetres : pose sur chaque fenêtre @remote=oui|non (bridgeSessionId dans ~/.claude/sessions/<pid>.json) et @ctxb
# (barre de progression du contexte, lue dans la fin du .jsonl de la conversation ; 200 k, ou 1 M si le modèle contient « 1m »)
remote_fenetres() {
    local out w r pct v
    out=$(python3 -I - <<'PY' 2>/dev/null
import glob, json, os, re
h = os.path.expanduser('~/.claude')
for f in glob.glob(h + '/sessions/*.json'):
    try:
        e = json.load(open(f))
        if not (os.path.isdir('/proc/%s' % e['pid']) and e.get('tmux')): continue
        w = e['tmux'].split(':')[1].split('.')[0]
        pct = 0          # conversation vide : pas encore de tokens
        t = '%s/projects/%s/%s.jsonl' % (h, re.sub('[^A-Za-z0-9]', '-', e.get('cwd', '')), e.get('sessionId'))
        if os.path.exists(t):
            with open(t, 'rb') as fh:
                fh.seek(0, 2); fh.seek(max(0, fh.tell() - 400000))
                lines = fh.read().decode('utf-8', 'replace').splitlines()
            for l in reversed(lines):
                try: m = json.loads(l).get('message')
                except Exception: continue
                u = isinstance(m, dict) and m.get('usage')
                if not u: continue
                c = sum(u.get(k, 0) or 0 for k in ('input_tokens', 'cache_creation_input_tokens', 'cache_read_input_tokens'))
                if c <= 0: continue
                pct = min(100, c * 100 // (1000000 if re.search(r'1m|-5-', str(m.get('model', '')).lower()) else 200000))
                break
        print(w, 'oui' if e.get('bridgeSessionId') else 'non', pct)
    except Exception: pass
PY
)
    [ "$BAR_RF" = "$out" ] && return
    BAR_RF="$out"
    while read -r w; do
        r=non; pct=-1
        v=$(grep -m1 "^$w " <<< "$out"); [ -n "$v" ] && read -r _ r pct <<< "$v"
        tmux set -w -t "$w" @remote "$r" 2>/dev/null
        if (( pct < 0 )); then tmux set -wu -t "$w" @ctxb 2>/dev/null; tmux set -wu -t "$w" @ctxw 2>/dev/null; continue; fi
        mini_barre "$pct"; tmux set -w -t "$w" @ctxb "#[fg=colour245]C$MINI" 2>/dev/null
        mini_barre "$pct" 6; tmux set -w -t "$w" @ctxw "#[fg=colour245]Ctx $MINI" 2>/dev/null
    done < <(tmux list-windows -a -F '#{window_id}' 2>/dev/null)
}

# quota_lire <clé> : « pct|reset » de ~/.config/tm/quota.json (écrit par statusline.sh), vide si absent ou périmé (reset passé)
quota_lire() {
    python3 -I - "$1" <<'PY' 2>/dev/null
import json, os, sys, time
try:
    d = json.load(open(os.path.expanduser('~/.config/tm/quota.json')))
    q = d.get(sys.argv[1])
    if q is None and sys.argv[1] == 'five_hour' and 'seven_day' in d: print('0|0')     # fenêtre de 5 h pas encore entamée
    elif q and q['resets_at'] > time.time(): print('%d|%d' % (round(q['used_percentage']), q['resets_at']))
except Exception: pass
PY
}

# barre_pct <pct> <largeur> : barre de progression colorée (vert < 60, jaune < 85, rouge)
barre_pct() {
    local p=$1 w=$2 n f c b=""
    (( p > 100 )) && p=100; n=$(( (p * w + 50) / 100 ))
    c=$VERT; (( p >= 60 )) && c=$JAUNE; (( p >= 85 )) && c=$ROUGE
    for (( f = 1; f <= w; f++ )); do (( f <= n )) && b+="█" || b+="${GRIS}░${RST}${c}"; done
    printf '%s%s%s' "$c" "$b" "$RST"
}

# barre_indic : heure (fuseau FUSEAU), indicateur Remote, charge CPU / RAM du serveur
barre_indic() {
    local h rem l1 mem col ch pl
    h=$(date +%H:%M); rem=$(remote_badge)
    pl=$(tmux show-options -gv @plus 2>/dev/null)                    # le choix « + » se referme seul après 12 s
    [ -n "$pl" ] && (( $(date +%s) - pl > 12 )) && tmux set -gu @plus 2>/dev/null
    read -r l1 _ < /proc/loadavg
    mem=$(awk '/^MemTotal/ {t=$2} /^MemAvailable/ {a=$2} END { if (t) printf "%d", (t - a) * 100 / t }' /proc/meminfo)
    col="colour245"; (( ${mem:-0} >= 75 )) && col="colour179"; (( ${mem:-0} >= 90 )) && col="colour204"
    ch="CPU ${l1:-?} · RAM #[fg=$col]${mem:-?}%"
    if [ "$BAR_CH" != "$ch" ]; then tmux set -g @charge "$ch" 2>/dev/null; BAR_CH="$ch"; fi
    remote_fenetres
    local qs qp qb; qs=$(quota_lire five_hour); qp=${qs%%|*}
    if [ -n "$qp" ]; then mini_barre "$qp"; qb="#[fg=colour245]S$MINI"; else qb=""; fi
    local qw="" ws wp; ws=$(quota_lire seven_day); wp=${ws%%|*}
    [ -n "$qp" ] && { mini_barre "$qp" 6; qw="#[fg=colour245]Sess $MINI"; }
    [ -n "$wp" ] && { mini_barre "$wp" 6; qw+="  #[fg=colour245]$(t Sem) $MINI"; }
    [ "$BAR_QW" = "$qw" ] || { if [ -n "$qw" ]; then tmux set -g @quotaw "$qw" 2>/dev/null; else tmux set -gu @quotaw 2>/dev/null; fi; BAR_QW="$qw"; }
    [ "$BAR_Q" = "$qb" ] || { if [ -n "$qb" ]; then tmux set -g @quota "$qb" 2>/dev/null; else tmux set -gu @quota 2>/dev/null; fi; BAR_Q="$qb"; }
    if [ "$BAR_H" != "$h" ]; then tmux set -g @heure "$h" 2>/dev/null; BAR_H="$h"; fi
    if [ "$BAR_REM" != "$rem" ]; then tmux set -g @rem "$rem" 2>/dev/null; tmux set -g @rem_c "$(remote_dot)" 2>/dev/null; BAR_REM="$rem"; fi
}

# clic_barre <zone> <client> : clic de souris sur la barre d'état
clic_barre() {
    local z="$1" c="$2" d tgt auto cmd cur
    case "$z" in
        t[0-9]*) aller_global "${z#t}" "$c" ;;
        appr)    tgt=$(tmux show-options -gv @appr_cible 2>/dev/null)
                 [ -n "$tgt" ] && { tmux select-window -t "=$tgt" 2>/dev/null; tmux switch-client -c "$c" -t "=${tgt%%:*}" 2>/dev/null; } ;;
        remote)  action_remote
                 tmux set -g @rem "$(remote_badge)" 2>/dev/null; tmux set -g @rem_c "$(remote_dot)" 2>/dev/null
                 tmux display-message -c "$c" "Remote Control : $REMOTE_MODE" 2>/dev/null ;;
        plus)    tmux set -g @plus "$(date +%s)" 2>/dev/null ;;            # ouvre le choix « + fenêtre / + session »
        plusx)   tmux set -gu @plus 2>/dev/null ;;
        menu|fen|sess|info|ctx|fermer)
                 tmux set -gu @plus 2>/dev/null
                 case "$z" in fen) auto=w ;; sess) auto=n ;; info) auto=i ;; ctx) auto=u ;; fermer) auto=f ;; *) auto="" ;; esac
                 d=$(tmux display-message -c "$c" -p '#{pane_current_path}' 2>/dev/null)
                 cur=$(tmux display-message -c "$c" -p '#{session_name}|#{window_index}' 2>/dev/null)
                 printf -v cmd 'env TM_AUTO=%s TM_CUR=%q %q' "$auto" "$cur" "$SCRIPT"
                 tmux display-popup -c "$c" -E -w 100% -h 100% -d "${d:-$HOME}" "$cmd" 2>/dev/null ;;
    esac
}

# aller_global <n> <client> : fenêtre n° n de la liste globale (même ordre que le menu) — utilisé pour le clic de souris
aller_global() {
    local n="$1" c="$2" s idx k=0
    [[ "$n" =~ ^[0-9]+$ ]] || return 0
    while IFS='|' read -r s idx; do
        if (( ++k == n )); then
            tmux select-window -t "=$s:$idx" 2>/dev/null
            tmux switch-client -c "$c" -t "=$s" 2>/dev/null
            return
        fi
    done < <(tmux list-windows -a -F '#{session_name}|#{window_index}' 2>/dev/null)
}

# barre_formats <niveau> : la barre fait TOUJOURS 2 lignes (hauteur fixe : changer de hauteur redimensionne les panneaux et
# Claude se redessine mal). Ligne 1 = onglets + indicateurs/boutons à droite ; ligne 2 = contexte (dossier, branche git),
# et après Ctrl+b : les touches à presser, alignées sous chaque onglet / bouton.
# niveau 0 = tout ; 1 = sans la charge CPU/RAM ; 2 = sans la charge, l'indicateur Remote et l'heure (manque de place)
barre_formats() {
    local lvl="$1" thr="${2:-80}" right ctx
    local L_fen L_sess L_info L_fermer L_att L_onglet L_f
    L_fen=$(t '+ fenêtre'); L_sess=$(t '+ session'); L_info=$(t 'Infos'); L_fermer="✕ $(t Fermer)"; L_att=$(t 'en attente')
    L_onglet=$(t onglet); L_f=$(t fen)
    [ "$LANGUE" = en ] && { L_fen+=" "; L_info+=" "; L_fermer+=" "; }     # mêmes largeurs qu'en français (les touches [c] [C]… sont alignées dessous)
    right='#{?#{@appr},#[range=user|appr]#[bg=colour160]#[fg=colour231]#[bold] ⚠ #{@appr} '"$L_att"' #[norange]#[default] ,}'
    right+='#[range=user|fen]#[bg=colour237]#[fg=colour114] '"$L_fen"' #[norange]#[default] #[range=user|sess]#[bg=colour237]#[fg=colour114] '"$L_sess"' #[norange]#[default] #[range=user|info]#[bg=colour237]#[fg=colour111] '"$L_info"' #[norange]#[default] #[range=user|fermer]#[bg=colour204]#[fg=colour233]#[bold] '"$L_fermer"' #[nobold]#[norange]#[default] #[range=user|menu]#[bg=colour111]#[fg=colour233]#[bold] ☰ Menu #[nobold]#[norange]#[default] '
    right+='#[fg=colour250]#{@heure}#[default]'
    ctx='#[fg=colour245] #{=/-28/…:#{s|'"$HOME"'|~|:pane_current_path}}  #[fg=colour109]#(git -C "#{pane_current_path}" branch --show-current 2>/dev/null | sed "s/^/⎇ /")'
    # Écran étroit (téléphone, < 80 col) : ligne 1 = numéros + nom de l'onglet actif seulement ; ligne 2 = boutons courts
    # (après Ctrl+b : rappel des touches). Chaque client voit la version qui lui convient (tmux compare #{client_width}).
    # Écran étroit (téléphone, < thr col) : on garde le minimum.
    #   ligne 1 = onglets ; ligne 2 = dossier + branche à gauche, « + » et « ☰ » à droite.
    #   « + » remplace la ligne 2 par le choix [+ fenêtre] [+ session] (@plus, expire seul) ; « ☰ » ouvre le menu.
    local mob ctxc choices plusbtn xbtn fbtn menubtn hint bars
    bars='#[range=user|ctx]#{?#{@ctxw},#{@ctxw}  ,}#{@quotaw}#[norange]  #{?#{==:#{@remote},oui},#[fg=colour114]R●,#[fg=colour243]R○}#{?#{e|>=:#{client_width},150},  #[fg=colour245]#{@charge},} '
    ctxc='#[fg=colour245] #{=/-14/…:#{s|'"$HOME"'|~|:pane_current_path}} #[fg=colour109]#(git -C "#{pane_current_path}" branch --show-current 2>/dev/null | sed "s/^/⎇ /")'
    choices='#[range=user|fen]#[bg=colour237]#[fg=colour114]  '"$L_fen"'  #[norange]#[bg=colour235,fg=colour250] #[range=user|sess]#[bg=colour237]#[fg=colour114]  '"$L_sess"'  #[norange]#[bg=colour235,fg=colour250] #[range=user|fermer]#[bg=colour237]#[fg=colour204]  '"$L_fermer"'  #[norange]#[bg=colour235,fg=colour250]'
    plusbtn='#[range=user|plus]#[bg=colour237]#[fg=colour114] + #[norange]#[default] '
    fbtn='#[range=user|fermer]#[bg=colour160]#[fg=colour255] ✕ #[norange]#[default] '
    xbtn='#[range=user|plusx]#[bg=colour240]#[fg=colour255] ✕ #[norange]#[default] '
    menubtn='#[range=user|menu]#[bg=colour111]#[fg=colour233]#[bold] ☰ #[norange]#[default] '
    hint='#[fg=colour245]Ctrl+b ▸ #[fg=colour179]#[bold][1-9]#[nobold]#[fg=colour250]'"$L_onglet"' #[fg=colour179]#[bold][c]#[nobold]#[fg=colour250]'"$L_f"' #[fg=colour179]#[bold][C]#[nobold]#[fg=colour250]ses #[fg=colour179]#[bold][m]#[nobold]#[fg=colour250]menu#[bg=colour235,fg=colour250]'
    mob="#[align=left]#{?client_prefix,$hint,#{?#{@plus},$choices,$ctxc}}#{?#{||:#{client_prefix},#{@plus}},,#[align=right]#[range=user|ctx]#{?#{@ctxb},#{@ctxb} ,}#{?#{@quota},#{@quota} ,}#[norange]#{?#{==:#{@remote},oui},#[fg=colour114]R●,#[fg=colour243]R○} #[bg=colour235,fg=colour250] }"
    # « + » et « ☰ » sont sur la ligne 1, à droite des onglets
    tmux set -g 'status-format[0]' "#{?#{e|<:#{client_width},$thr},#[align=left]#{E:@barre_c}#[align=right]#{?#{@plus},$xbtn,$fbtn$plusbtn}$menubtn#[fg=colour245]#{@heure}#[default],#[align=left]#{E:@barre}#[align=right]$right}"
    tmux set -g 'status-format[1]' "#[bg=colour235,fill=colour235]#{?#{e|<:#{client_width},$thr},$mob,#[align=left]#{?client_prefix,#{E:@hints_l}#[align=right]#{E:@hints_r},$ctx#[align=right]$bars}}"
    tmux set -g status 2
    BAR_MODE="$lvl|$thr|$LANGUE"
}

# cellc <largeur> <texte> : texte centré dans une cellule de cette largeur
cellc() { local lp=$(( ($1 - ${#2}) / 2 )); printf '%*s%s%*s' "$lp" '' "$2" $(( $1 - ${#2} - lp )) ''; }

# court <nom> <longueur> : raccourcit un nom en gardant le suffixe « -N » (résultat dans COURT)
court() {
    local n="$1" L="$2" base="$1" suf="" keep
    COURT="$n"
    (( ${#n} <= L )) && return
    if [[ "$n" =~ ^(.+)(-[0-9]+)$ ]]; then base="${BASH_REMATCH[1]}"; suf="${BASH_REMATCH[2]}"; fi
    keep=$(( L - ${#suf} - 1 )); (( keep < 1 )) && keep=1
    COURT="${base:0:keep}…$suf"
}

barre_appliquer() {
    local sv="$CONF_DIR/barre.sauv" o cmd
    mkdir -p "$CONF_DIR"
    if [ ! -f "$sv" ]; then        # valeurs d'origine, gardées une seule fois pour pouvoir tout remettre
        for o in "${BARRE_OPTS[@]}" base-index renumber-windows; do printf '%s\t%s\n' "$o" "$(tmux show-options -gv "$o" 2>/dev/null)"; done > "$sv"
    fi
    tmux set -g status-position top
    tmux set -g status-interval 3
    tmux set -g status-style 'bg=colour233,fg=colour250'
    tmux set -g status-left ''
    tmux set -g status-right ''
    barre_formats 0
    # Ctrl+b c / C / I / X : mêmes actions que les boutons (popup du menu qui lance directement l'action)
    # (display-popup n'expanse pas les formats : on passe par run-shell, qui les expanse, puis par le même code que les clics)
    for o in "c|fen" "C|sess" "I|info" "X|fermer"; do
        printf -v cmd '%q --clic %s #{client_name}' "$SCRIPT" "${o#*|}"
        tmux bind-key "${o%%|*}" run-shell -b "$cmd" 2>/dev/null
    done
    printf -v cmd '%q --clic #{mouse_status_range} #{client_name}' "$SCRIPT"
    tmux bind-key -n MouseDown1Status run-shell -b "$cmd"
    BAR_STRIP=""; BAR_APPR=""; BAR_KEYS=""; BAR_CIBLE=""; BAR_H=""; BAR_REM=""; BAR_CH=""; BAR_MODE=""; BAR_HL=""; BAR_HR=""; BAR_STRIPC=""
}

barre_retirer() {
    local sv="$CONF_DIR/barre.sauv" o v ss w d
    if [ -f "$sv" ]; then
        while IFS=$'\t' read -r o v; do
            [ -n "$o" ] && { tmux set -g "$o" "$v" 2>/dev/null || tmux set -gu "$o" 2>/dev/null; }
        done < "$sv"
        for o in "${BARRE_OPTS[@]}"; do grep -qF "$o"$'\t' "$sv" || tmux set -gu "$o" 2>/dev/null; done   # option absente de la sauvegarde = défaut
        rm -f "$sv"
    fi
    for d in 1 2 3 4 5 6 7 8 9 0; do tmux bind-key "$d" select-window -t ":=$d" 2>/dev/null; done    # raccourcis d'origine
    tmux bind-key -n MouseDown1Status select-window -t= 2>/dev/null
    tmux bind-key c new-window 2>/dev/null; tmux unbind-key C 2>/dev/null; tmux unbind-key I 2>/dev/null; tmux unbind-key X 2>/dev/null   # raccourcis d'origine
    tmux set -gu @appr 2>/dev/null; tmux set -gu @barre 2>/dev/null; tmux set -gu @appr_cible 2>/dev/null
    tmux set -gu @quota 2>/dev/null; tmux set -gu @heure 2>/dev/null; tmux set -gu @rem 2>/dev/null; tmux set -gu @charge 2>/dev/null
    tmux set -gu @barre_c 2>/dev/null; tmux set -gu @rem_c 2>/dev/null; tmux set -gu @plus 2>/dev/null
    for ss in $(tmux list-sessions -F '#{session_name}' 2>/dev/null); do tmux set -u -t "=$ss:" @autres 2>/dev/null; done      # restes d'anciennes versions
    for w in $(tmux list-windows -a -F '#{session_name}:#{window_index}' 2>/dev/null); do
        tmux set -wu -t "=$w" @etat 2>/dev/null; tmux set -wu -t "=$w" @num 2>/dev/null
    done
    BAR_STRIP=""; BAR_APPR=""; BAR_KEYS=""; BAR_CIBLE=""; BAR_H=""; BAR_REM=""; BAR_CH=""; BAR_MODE=""; BAR_HL=""; BAR_HR=""; BAR_STRIPC=""
}

# barre_maj : lit le tableau global ROWS ("session|index|fenêtre|état|id") ; construit @barre, @appr et Ctrl+b 1-9/0
# tabs_largeur <L> : largeur (colonnes) de tous les onglets avec les noms raccourcis à L caractères -> TW
tabs_largeur() {
    local L="$1" n
    TW=0
    for (( n = 1; n <= gn; n++ )); do
        court "${NAMES[$n]}" "$L"
        TW=$(( TW + ${#n} + 2 + ${#COURT} + 4 ))
        (( n > 1 )) && { [ "${SS[$n]}" = "${SS[$((n - 1))]}" ] && TW=$(( TW + 1 )) || TW=$(( TW + 3 )); }
    done
}

# calcul_layout <largeur> : choisit niveau (lvl) et longueur des noms (L) pour la présentation « bureau » ; ok=1 si ça tient
# (noms raccourcis en priorité, jusqu'à 8 car. ; puis on retire la charge, Remote + heure ; puis noms jusqu'à 5 car.)
calcul_layout() {
    local c="$1" rw
    found=0; ok=0; need=0
    for lvl in 0 1 2; do
        rw=52; (( napp )) && rw=$(( rw + 18 ))
        rw=$(( rw + 6 ))                                       # heure
        for (( L = maxl; L >= lo; L-- )); do
            tabs_largeur "$L"
            (( TW + rw + 2 <= c )) && { found=1; break; }
        done
        (( found )) && break
    done
    (( found )) && { ok=1; return; }
    lvl=2
    for (( L = lo - 1; L >= 5; L-- )); do tabs_largeur "$L"; (( TW + 60 <= c )) && { ok=1; return; }; done
    L=$(( maxl < 5 ? maxl : 5 )); tabs_largeur "$L"; need=$(( TW + 60 ))
}

barre_maj() {
    local r s i w et id gn=0 napp=0 prev="" strip="" ina act sym ci ca d k keys="" tgt premier="" num
    local uni Lu cw cwn thr ok found need maxl=1 lo L lvl n hl="" hr pad lp rp cwid stripc="" inact Lact inc act_c ina_c
    local -a TG=() NAMES=() ETS=() IDS=() SS=()
    local TW
    for r in "${ROWS[@]}"; do
        IFS='|' read -r s i w et id <<< "$r"
        gn=$(( gn + 1 )); TG[$gn]="$s:$i"; (( gn <= 10 )) && keys+="$gn=$s:$i;"
        w=${w//[,\}\{]/_}; w=${w//#/##}                      # ces caractères casseraient le format tmux
        NAMES[$gn]="$w"; ETS[$gn]="$et"; IDS[$gn]="$id"; SS[$gn]="$s"
        (( ${#w} > maxl )) && maxl=${#w}
        if [ "$et" = approbation ]; then napp=$(( napp + 1 )); [ -n "$premier" ] || premier="$s:$i"; fi
    done

    # --- mise en page : on raccourcit d'abord les NOMS (jusqu'à 8 car.) ; si ça ne suffit pas on retire la charge,
    #     puis Remote et l'heure ; en dernier recours noms à 4 car. ---
    # Deux présentations : « bureau » (onglets + boutons à droite) et « étroite » (téléphone). Les clients plus étroits que
    # `thr` reçoivent la présentation étroite (tmux compare #{client_width}). thr = 80, ou plus si même des noms de 5 car.
    # ne tiennent pas à côté des boutons.
    lo=8; (( maxl < lo )) && lo=$maxl
    cw=$(tmux list-clients -F '#{client_width}' 2>/dev/null | awk '$1 >= 80' | sort -n | head -n1); cw=${cw:-150}
    thr=80; calcul_layout "$cw"
    if (( ! ok )); then
        thr=$need
        cw=$(tmux list-clients -F '#{client_width}' 2>/dev/null | awk -v t="$thr" '$1 >= t' | sort -n | head -n1); cw=${cw:-150}
        calcul_layout "$cw"
    fi
    cwn=$(tmux list-clients -F '#{client_width}' 2>/dev/null | awk -v t="$thr" '$1 < t' | sort -n | head -n1); cwn=${cwn:-50}
    cwn=$(( cwn - 18 ))                              # place réservée aux boutons « + » et « ☰ » à droite de la ligne 1
    [ "$BAR_MODE" = "$lvl|$thr|$LANGUE" ] || barre_formats "$lvl" "$thr"

    # --- touches à presser (ligne 2 après Ctrl+b), alignées sous chaque onglet et chaque bouton ---
    for (( n = 1; n <= gn; n++ )); do
        court "${NAMES[$n]}" "$L"
        cwid=$(( ${#n} + 2 + ${#COURT} + 4 ))
        if (( n > 1 )); then
            if [ "${SS[$n]}" = "${SS[$((n - 1))]}" ]; then printf -v pad '%*s' 1 ''; else printf -v pad '%*s' 3 ''; fi
            hl+="$pad"
        fi
        if (( n <= 10 )); then
            lp=$(( (cwid - 3) / 2 )); rp=$(( cwid - 3 - lp ))
            printf -v pad '%*s' "$lp" ''; hl+="$pad#[fg=colour179]#[bold][$(( n % 10 ))]#[nobold]#[bg=colour235,fg=colour250]"
            printf -v pad '%*s' "$rp" ''; hl+="$pad"
        else
            printf -v pad '%*s' "$cwid" ''; hl+="$pad"
        fi
    done
    # boutons de droite : largeurs 11 + 1 + 11 + 1 + 7 + 1 + 8 + 1 (mêmes que dans barre_formats)
    hr='#[fg=colour245]Ctrl+b ▸  #[fg=colour179]#[bold]'"$(cellc 11 '[c]') $(cellc 11 '[C]') $(cellc 7 '[I]') $(cellc 10 '[X]') $(cellc 8 '[m]')      "'#[nobold]#[bg=colour235,fg=colour250]'
    if [ "$BAR_HL" != "$hl" ]; then tmux set -g @hints_l "$hl" 2>/dev/null; BAR_HL="$hl"; fi
    [ "$BAR_HR" = "$hr" ] || { tmux set -g @hints_r "$hr" 2>/dev/null; BAR_HR="$hr"; }

    # --- construction des onglets ---
    for (( n = 1; n <= gn; n++ )); do
        et="${ETS[$n]}"; s="${SS[$n]}"; id="${IDS[$n]}"
        court "${NAMES[$n]}" $L; w="$COURT"
        num="$n"
        case "$et" in
            travaille) sym="●"; ci="colour179"; ca="colour179" ;;   # jaune
            attente)   sym="●"; ci="colour78";  ca="colour114"  ;;   # vert
            *)         sym="○"; ci="colour243"; ca="colour110" ;;   # pas de Claude
        esac
        if [ "$et" = approbation ]; then
            ina="#[bg=colour160]#[fg=colour231]#[bold] $num #[bg=colour124]#[nobold] ⚠ $w "
            act="#[bg=colour196]#[fg=colour231]#[bold] $num #[bg=colour160] ⚠ $w "
        else
            ina="#[bg=colour238]#[fg=colour250]#[bold] $num #[bg=colour236]#[fg=colour246]#[nobold] $w #[fg=$ci]$sym "
            act="#[bg=colour111]#[fg=colour233]#[bold] $num #[bg=colour24]#[fg=colour255] $w #[fg=$ca]$sym "
        fi
        if [ -n "$prev" ]; then
            if [ "$prev" = "$s" ]; then strip+='#[fg=colour238]│#[default]'; else strip+='#[fg=colour245] ┃ #[default]'; fi
        fi
        prev="$s"
        strip+="#[range=user|t$n]#{?#{==:#{window_id},$id},$act,$ina}#[default]#[norange]"
    done
    # --- version étroite : numéro + point d'état partout, nom seulement sur l'onglet actif (le plus long possible) ---
    inact=0
    for (( n = 1; n <= gn; n++ )); do inact=$(( inact + ${#n} + 4 )); (( n > 1 )) && inact=$(( inact + 1 )); done
    Lact=$(( cwn - inact - 3 )); (( Lact < 3 )) && Lact=3; (( Lact > maxl )) && Lact=$maxl
    # assez de place pour afficher (au moins 6 car. de) chaque nom ? alors tous les onglets ont leur nom
    uni=0; Lu=0
    for (( n = 1; n <= gn; n++ )); do Lu=$(( Lu + ${#n} + 6 )); done
    Lu=$(( (cwn - 1 - (gn - 1) - Lu) / gn )); (( Lu > maxl )) && Lu=$maxl
    (( Lu >= 6 )) && { uni=1; Lact=$Lu; }
    prev=""
    for (( n = 1; n <= gn; n++ )); do
        et="${ETS[$n]}"; s="${SS[$n]}"; id="${IDS[$n]}"
        court "${NAMES[$n]}" "$Lact"; w="$COURT"
        case "$et" in
            travaille) sym="●"; ci="colour179"; ca="colour179" ;;
            attente)   sym="●"; ci="colour78";  ca="colour114"  ;;
            *)         sym="○"; ci="colour243"; ca="colour110" ;;
        esac
        if [ "$et" = approbation ]; then
            if (( uni )); then ina_c="#[bg=colour160]#[fg=colour231]#[bold] $n #[bg=colour124]#[nobold] ⚠ $w "
            else ina_c="#[bg=colour160]#[fg=colour231]#[bold] $n #[bg=colour124]#[nobold]⚠ "; fi
            act_c="#[bg=colour196]#[fg=colour231]#[bold] $n #[bg=colour160] ⚠ $w "
        else
            if (( uni )); then ina_c="#[bg=colour238]#[fg=colour250]#[bold] $n #[bg=colour236]#[fg=colour246]#[nobold] $w #[fg=$ci]$sym "
            else ina_c="#[bg=colour238]#[fg=colour250]#[bold] $n #[bg=colour236]#[nobold]#[fg=$ci]$sym "; fi
            act_c="#[bg=colour111]#[fg=colour233]#[bold] $n #[bg=colour24]#[fg=colour255] $w #[fg=$ca]$sym "
        fi
        if [ -n "$prev" ]; then
            if [ "$prev" = "$s" ]; then stripc+='#[fg=colour240]│#[default]'; else stripc+='#[fg=colour243]│#[default]'; fi
        fi
        prev="$s"
        stripc+="#[range=user|t$n]#{?#{==:#{window_id},$id},$act_c,$ina_c}#[default]#[norange]"
    done
    [ "$BAR_STRIPC" = "$stripc" ] || { tmux set -g @barre_c "$stripc" 2>/dev/null; BAR_STRIPC="$stripc"; }
    if [ "$BAR_STRIP" != "$strip" ]; then tmux set -g @barre "$strip" 2>/dev/null; BAR_STRIP="$strip"; fi
    if [ "$BAR_APPR" != "$napp" ]; then      # compteur affiché à droite de la barre
        if (( napp )); then tmux set -g @appr "$napp" 2>/dev/null; else tmux set -gu @appr 2>/dev/null; fi
        BAR_APPR="$napp"
    fi
    if [ "$BAR_CIBLE" != "$premier" ]; then  # 1re fenêtre qui attend : cible du clic sur « ⚠ N en attente »
        if [ -n "$premier" ]; then tmux set -g @appr_cible "$premier" 2>/dev/null; else tmux set -gu @appr_cible 2>/dev/null; fi
        BAR_CIBLE="$premier"
    fi
    if [ "$BAR_KEYS" != "$keys" ]; then      # Ctrl+b chiffre : commandes tmux natives, remises à jour quand la liste change
        for d in 1 2 3 4 5 6 7 8 9 10; do
            k=$d; (( d == 10 )) && k=0
            tgt="${TG[$d]}"
            if [ -n "$tgt" ]; then tmux bind-key "$k" switch-client -t "=$tgt" 2>/dev/null
            else tmux bind-key "$k" display-message "$(t 'Pas de fenêtre n° {1}' "$d")" 2>/dev/null; fi
        done
        BAR_KEYS="$keys"
    fi
}

# taille_client : « -x L -y H » correspondant à l'écran où la fenêtre sera affichée. Une fenêtre créée à une autre taille
# est redimensionnée à l'affichage : l'écran reste noir le temps que Claude se redessine.
taille_client() {
    local w h st
    if [ -n "$TMUX" ]; then IFS='|' read -r w h < <(tmux display-message -p '#{client_width}|#{client_height}' 2>/dev/null)
    else read -r h w < <(stty size 2>/dev/null); fi
    [[ "$w" =~ ^[0-9]+$ && "$h" =~ ^[0-9]+$ ]] || return 0
    case "$(tmux show-options -gv status 2>/dev/null)" in off) st=0 ;; 2) st=2 ;; *) st=1 ;; esac
    echo "-x $w -y $(( h - st ))"
}

action_barre() {
    if [ "$BARRE" = oui ]; then
        BARRE=non; sauver_reglage BARRE non; barre_retirer
        MSG="$(t 'Barre d'\''onglets : désactivée (réglages tmux d'\''origine remis).')"
    else
        BARRE=oui; sauver_reglage BARRE oui; barre_appliquer; veille_demarrer
        MSG="$(t 'Barre d'\''onglets : activée. Ctrl+b puis le n° de l'\''onglet (1-9, 0 = 10) saute à la fenêtre, même dans une autre session.')"
    fi
}

# ---------- Veille (arrière-plan) : alertes popup + barre d'onglets ----------
veille() {
    local pf="$CONF_DIR/veille.pid" morts=0 s i w cmd et id r cle sig ok cli cs ci c sock appliquee=0
    local -A vu=() now=()
    if [ -f "$pf" ] && [ "$(cat "$pf" 2>/dev/null)" != "$$" ] && kill -0 "$(cat "$pf" 2>/dev/null)" 2>/dev/null; then return; fi
    mkdir -p "$CONF_DIR"; echo $$ > "$pf"
    trap 'rm -f "$pf"' EXIT
    sock=$(tmux display-message -p '#{socket_path}' 2>/dev/null)
    while true; do
        sleep 3
        [ -f "$CONF_TM" ] && . "$CONF_TM"                 # le menu change les réglages dans ce fichier
        if ! tmux list-sessions >/dev/null 2>&1; then (( ++morts >= 5 )) && return; continue; fi
        morts=0
        # le serveur tmux surveillé a disparu et un autre l'a remplacé : on s'arrête
        [ -n "$sock" ] && [ "$(tmux display-message -p '#{socket_path}' 2>/dev/null)" != "$sock" ] && return
        if [ "$VEILLE" = non ] && [ "$BARRE" = non ]; then (( appliquee )) && barre_retirer; return; fi
        if [ "$BARRE" = oui ]; then (( appliquee )) || { barre_appliquer; appliquee=1; }
        elif (( appliquee )); then barre_retirer; appliquee=0; fi

        # un seul passage : état de chaque fenêtre
        # Épinglage (espace dans le menu) : s'il y a des fenêtres épinglées, la barre ne montre qu'elles (+ celles qui demandent une approbation)
        ROWS=(); now=(); local -a TOUS=(); local pins=0 ep
        while IFS='|' read -r s i w cmd id ep; do
            TOUS+=("$s|$i|$w|$(etat_claude "$s" "$i" "$cmd")|$id|$ep"); [ -n "$ep" ] && pins=1
        done < <(tmux list-windows -a -F '#{session_name}|#{window_index}|#{window_name}|#{pane_current_command}|#{window_id}|#{@epingle}' 2>/dev/null)
        for r in "${TOUS[@]}"; do
            IFS='|' read -r s i w et id ep <<< "$r"
            (( ! pins )) || [ -n "$ep" ] || [ "$et" = approbation ] && ROWS+=("$s|$i|$w|$et|$id")
        done

        if [ "$VEILLE" = oui ]; then
            for r in "${ROWS[@]}"; do
                IFS='|' read -r s i w et _ <<< "$r"
                [ "$et" = approbation ] || continue
                cle="$s:$i"; sig=$(extrait_lignes "$s" "$i" | cksum); now[$cle]=1
                [ "${vu[$cle]}" = "$sig" ] && continue
                ok=0
                while IFS='|' read -r cli cs ci; do
                    [ "$cs" = "$s" ] && [ "$ci" = "$i" ] && continue      # il regarde déjà cette fenêtre
                    printf -v c '%q --alerte %q %q' "$SCRIPT" "$s" "$i"
                    tmux display-popup -c "$cli" -E -w 92 -h 16 "$c" 2>/dev/null && ok=1
                done < <(tmux list-clients -F '#{client_name}|#{client_session}|#{window_index}' 2>/dev/null)
                (( ok )) && vu[$cle]=$sig
            done
            for cle in "${!vu[@]}"; do [ -n "${now[$cle]}" ] || unset 'vu[$cle]'; done
        fi
        (( appliquee )) && { barre_maj; barre_indic; }
    done
}

veille_demarrer() {
    local pf="$CONF_DIR/veille.pid"
    [ "$VEILLE" = non ] && [ "$BARRE" = non ] && return
    if [ -f "$pf" ] && kill -0 "$(cat "$pf" 2>/dev/null)" 2>/dev/null; then return; fi
    mkdir -p "$CONF_DIR"
    setsid nohup "$SCRIPT" --veille >/dev/null 2>&1 < /dev/null &
}

action_veille() {
    if [ "$VEILLE" = non ]; then
        VEILLE=oui; sauver_reglage VEILLE oui; veille_demarrer
        MSG="$(t 'Alertes d'\''approbation : activées (popup quand une autre fenêtre demande une réponse).')"
    else
        VEILLE=non; sauver_reglage VEILLE non
        MSG="$(t 'Alertes d'\''approbation : désactivées.')"
    fi
}

# ---------- Boucle principale ----------
case "$1" in
    --veille) trap - EXIT; veille; exit 0 ;;
    --demarrer) trap - EXIT; veille_demarrer; exit 0 ;;     # sans sortie : run-shell afficherait tout ce qui est imprimé
    --fermer-tache) trap - EXIT; shift; fermer_tache "$@"; exit 0 ;;
    --clic) trap - EXIT; clic_barre "$2" "$3"; exit 0 ;;
    --alerte) alerte "$2" "$3" ;;
esac

PREMIER=0
if [ -z "$PROJETS_DIR" ]; then
    printf "$(t '\e[2J\e[H\n  %sBienvenue dans tm !%s Première utilisation : un seul réglage à faire.\n')" "$BOLD$CYAN" "$RST"
    configurer_projets || { echo "$(t '  Configuration annulée.')"; exit 1; }
    PREMIER=1
fi
maj_etat_raccourci
if (( PREMIER )) && ! raccourci_installe; then installer_raccourci; fi
veille_demarrer
LASTMSG=""
SCRIPT_MT=$(stat -c %Y "$SCRIPT" 2>/dev/null)
printf '\e[2J'
while true; do
    charger
    N=${#ITEMS[@]}
    WIDX=(); for ((k = 0; k < N; k++)); do [[ "${ITEMS[$k]}" == *"|W" ]] && WIDX+=("$k"); done
    NWIN=${#WIDX[@]}

    # Au premier affichage, placer la sélection sur la fenêtre actuelle
    if (( FIRST )); then
        FIRST=0
        for ((k = 0; k < N; k++)); do
            IFS='|' read -r s i _ _ _ _ _ ty <<< "${ITEMS[$k]}"
            if [ "$ty" = W ] && [ "$s" = "$CUR_S" ] && [ "$i" = "$CUR_I" ]; then SEL=$k; break; fi
        done
    fi
    (( SEL >= N )) && SEL=$((N - 1))
    (( SEL < 0 )) && SEL=0

    # Ouvert depuis un bouton de la barre (« + fenêtre » / « + session ») : on lance directement l'action
    if [ -n "$TM_AUTO" ]; then
        auto="$TM_AUTO"; TM_AUTO=""
        case "$auto" in
            w) action_nouvelle_fenetre ;;
            n) action_nouvelle_session ;;
            i) action_infos; printf '\e[2J\e[H\e[?25h'; exit 0 ;;      # fiche seule, puis on referme le popup
            u) ecran_usage; printf '\e[2J\e[H\e[?25h'; exit 0 ;;
            f) dialogue_fermer; printf '\e[2J\e[H'; [ -n "$MSG" ] && { printf '\n  %s\n' "$MSG"; sleep 1.5; }; printf '\e[?25h'; exit 0 ;;
        esac
        printf '\e[2J'
    fi

    draw
    printf '\e[?1000h\e[?1006h'            # souris active seulement pendant l'attente d'une touche
    lire_touche 3
    printf '\e[?1000l\e[?1006l'
    [[ "$KEY" == MOUSE:* ]] && souris_vers_touche "${KEY#MOUSE:}"
    if [ "$KEY" = "__tick" ]; then
        MSG="$LASTMSG"
        # Le script a été mis à jour pendant que le menu restait ouvert : on se relance avec le nouveau code
        [ "$(stat -c %Y "$SCRIPT" 2>/dev/null)" = "$SCRIPT_MT" ] || { printf '\e[?1000l\e[?1006l'; exec "$SCRIPT"; }
    else LASTMSG=""; fi

    # Mode fermeture : flèches pour viser la ligne, chiffres pour l'option
    if [ "$MODE" = fermer ]; then
        case "$KEY" in
            $'\e[A'|$'\eOA'|k) (( N > 0 )) && SEL=$(( (SEL - 1 + N) % N )) ;;
            $'\e[B'|$'\eOB'|j) (( N > 0 )) && SEL=$(( (SEL + 1) % N )) ;;
            __tick) ;;
            1) MODE=""; fermer_propre notes 1;  printf '\e[2J' ;;
            2) MODE=""; fermer_propre git 1;    printf '\e[2J' ;;
            3) MODE=""; action_fermer_ligne;    printf '\e[2J' ;;
            g) MODE=""; fermer_propre commit 0; printf '\e[2J' ;;
            Z) MODE=""; action_fermer_tout;     printf '\e[2J' ;;
            $'\e'|q|"") MODE=""; printf '\e[2J' ;;
        esac
        continue
    fi

    case "$KEY" in
        $'\e[A'|$'\eOA'|k)
            (( N > 0 )) && SEL=$(( (SEL - 1 + N) % N )); NUMBUF="" ;;
        $'\e[B'|$'\eOB'|j)
            (( N > 0 )) && SEL=$(( (SEL + 1) % N )); NUMBUF="" ;;
        "")
            NUMBUF=""
            (( N > 0 )) && aller "$SEL" ;;
        [0-9])
            NUMBUF+="$KEY"
            v=$((10#$NUMBUF))
            if (( v > NWIN )); then NUMBUF="$KEY"; v=$((10#$NUMBUF)); fi
            if (( v < 1 || v > NWIN )); then
                NUMBUF=""
            else
                SEL=${WIDX[$((v - 1))]}
                # Saut immédiat si aucun autre numéro ne peut commencer par ces chiffres
                if (( v * 10 > NWIN )); then NUMBUF=""; aller "$SEL"; fi
            fi ;;
        " ")
            NUMBUF=""; (( N > 0 )) && epingler_ligne ;;
        $'\x7f'|$'\b')
            NUMBUF="${NUMBUF%?}" ;;
        $'\e')    # Échap : efface un numéro en cours, sinon ferme le menu (le popup se ferme et on retombe sur l'onglet actif)
            if [ -n "$NUMBUF" ]; then NUMBUF=""; else printf '\e[2J\e[H\e[?25h'; exit 0; fi ;;
        __tick) ;;
        n) action_nouvelle_session; printf '\e[2J' ;;
        e|E) action_renommer_ligne; printf '\e[2J' ;;
        r) action_restaurer; printf '\e[2J' ;;
        f|x|X) dialogue_fermer; printf '\e[2J' ;;
        i|I) action_infos; printf '\e[2J' ;;
        a) action_repondre oui; printf '\e[2J' ;;
        d) action_repondre non; printf '\e[2J' ;;
        o) action_reglages; printf '\e[2J' ;;
        m) action_remote ;;
        c) printf '\e[2J\e[H'; configurer_projets && MSG="$(t 'Dossier des projets : {1}' "$PROJETS_DIR")"; printf '\e[2J' ;;
        w) action_nouvelle_fenetre; printf '\e[2J' ;;
        Z) action_fermer_tout;      printf '\e[2J' ;;
        t|T) installer_raccourci ;;
        h|H|'?') aide_memoire ;;
        q|Q) printf '\e[2J\e[H\e[?25h'; exit 0 ;;
    esac
done
