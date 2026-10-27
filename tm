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
REMOTE_MODE="toujours"              # toujours | jamais | demander (Remote Control à la création)
[ -f "$CONF_TM" ] && . "$CONF_TM"
PROJETS_DIR="${TM_PROJETS:-$PROJETS_DIR}"

# ---------- Locale UTF-8 (alignement correct du tableau) ----------
case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in
    *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) ;;
    *) export LC_CTYPE=C.UTF-8 ;;
esac

# ---------- Couleurs ----------
RST=$'\e[0m'; BOLD=$'\e[1m'; DIM=$'\e[2m'; REV=$'\e[7m'
VERT=$'\e[32m'; JAUNE=$'\e[33m'; ROUGE=$'\e[31m'; CYAN=$'\e[36m'; GRIS=$'\e[90m'

# ---------- Constantes ----------
SCRIPT="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "$0")"
CONF="$HOME/.tmux.conf"
M_DEBUT="# >>> tm-menu >>>"
M_FIN="# <<< tm-menu <<<"

if ! command -v tmux >/dev/null 2>&1; then
    echo "${ROUGE}tmux n'est pas installé.${RST} Installe-le avec : apt install tmux"
    exit 1
fi

trap 'printf "\e[?25h"' EXIT
trap 'exit 130' INT TERM

# ---------- État global ----------
ITEMS=()        # "session|index|nom|fenêtre_active|clients_attachés"
CUR_S=""        # session où l'on se trouve (si lancé depuis tmux)
CUR_I=""        # fenêtre où l'on se trouve
SEL=0           # ligne sélectionnée
NUMBUF=""       # numéro en cours de saisie
MSG=""          # message affiché une fois sous le menu
ETAT_RAC=""     # texte de l'état du raccourci (mis en cache)
ETAT_PLAIN=""   # même texte, sans couleurs (pour calculer la largeur)
CELL=""
FIRST=1
KEY=""
PAD=""
REP=""

# ---------- Utilitaires d'affichage ----------
lg() { printf '%s\e[K\n' "$1"; }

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
charger() {
    ITEMS=()
    local s i w a at ac cmd cl d now
    now=$(date +%s)
    while IFS='|' read -r s i w a at ac cmd; do
        [ -n "$s" ] || continue
        d=$(( now - ${ac:-$now} ))
        if   (( d < 60 ));    then ac="<1 min"
        elif (( d < 3600 ));  then ac="$((d / 60)) min"
        elif (( d < 86400 )); then ac="$((d / 3600)) h"
        else ac="$((d / 86400)) j"; fi
        cl="—"
        case "$cmd" in
            claude|node|[0-9]*)   # Claude tourne ; "esc to interrupt" = il travaille
                if tmux capture-pane -p -t "=$s:$i" 2>/dev/null | tail -n 12 | grep -q 'esc to interrupt'; then
                    cl="travaille"
                else cl="attente"; fi ;;
        esac
        ITEMS+=("$s|$i|$w|$a|$at|$ac|$cl")
    done < <(tmux list-windows -a -F '#{session_name}|#{window_index}|#{window_name}|#{window_active}|#{session_attached}|#{window_activity}|#{pane_current_command}' 2>/dev/null)

    CUR_S=""; CUR_I=""
    if [ -n "$TMUX" ]; then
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
                printf '\n  Activer Remote Control ? %so%s oui · %sn%s non · ↵ = oui ' "$VERT$BOLD" "$RST" "$VERT$BOLD" "$RST"
                lire_touche
                case "$KEY" in ""|o) ;; *) remote=0 ;; esac
            fi ;;
    esac
    if (( remote )); then
        # Nom côté claude.ai = nom de la fenêtre + date/heure : évite les doublons avec les anciennes sessions remote mortes
        printf -v cmd '%s%s %s %q' "$CLAUDE_BIN" "${3:+ $3}" "$CLAUDE_OPTS" "$2 ($(date '+%d/%m %Hh%M'))"
    else
        cmd="$CLAUDE_BIN${3:+ $3}"
    fi
    tmux send-keys -t "$1" "$cmd" Enter
}

# Dossier où Claude range les conversations d'un projet
dossier_claude() { echo "$HOME/.claude/projects/${1//[^A-Za-z0-9]/-}"; }
a_conversation() { compgen -G "$(dossier_claude "$1")/*.jsonl" >/dev/null; }

# choisir_reprise <dossier> <défaut> -> RESUME = "" | --continue | --resume ; code 1 = annulé
choisir_reprise() {
    RESUME=""
    a_conversation "$1" || return 0
    printf '\n  Conversation existante : %sc%s continuer · %sr%s choisir · %sn%s nouvelle · ↵ = %s · Échap annule ' \
        "$VERT$BOLD" "$RST" "$VERT$BOLD" "$RST" "$VERT$BOLD" "$RST" "$([ -n "$2" ] && echo continuer || echo nouvelle)"
    lire_touche
    case "$KEY" in
        "") RESUME="$2" ;;
        c)  RESUME="--continue" ;;
        r)  RESUME="--resume" ;;
        n)  ;;
        *)  return 1 ;;
    esac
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
    printf '\e[?25h\n  Où sont tes projets ? Chaque sous-dossier sera listé comme un projet.\n'
    while true; do
        read -e -r -p "  Dossier des projets (vide = annuler) : " -i "$def" p
        if [ -z "$p" ]; then printf '\e[?25l'; return 1; fi
        p="${p/#\~/$HOME}"; p="${p%/}"
        [ -d "$p" ] && break
        read -r -p "  '$p' n'existe pas. Le créer ? (o/N) " rp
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
    local s i
    IFS='|' read -r s i _ <<< "${ITEMS[$1]}"
    rejoindre "$s" "$i"
}

# ---------- Raccourci Ctrl+b m ----------
raccourci_installe() { [ -f "$CONF" ] && grep -qxF "$M_DEBUT" "$CONF"; }
raccourci_charge()   { tmux list-keys -T prefix 2>/dev/null | grep -F "$SCRIPT" | grep -q ' m '; }

maj_etat_raccourci() {
    if raccourci_installe; then
        if raccourci_charge; then
            ETAT_PLAIN="[✔ installé]"; ETAT_RAC="${VERT}${ETAT_PLAIN}${RST}"
        else
            ETAT_PLAIN="[✔ installé] à recharger"; ETAT_RAC="${VERT}[✔ installé]${RST}${JAUNE} à recharger${RST}"
        fi
    else
        ETAT_PLAIN="[non installé]"; ETAT_RAC="${JAUNE}${ETAT_PLAIN}${RST}"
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

    touch "$CONF" 2>/dev/null || { MSG="Impossible d'écrire dans $CONF"; return; }

    # Retirer un ancien bloc géré par ce script (réinstallation propre)
    if grep -qxF "$M_DEBUT" "$CONF"; then
        if grep -qxF "$M_FIN" "$CONF"; then
            sed -i '/^# >>> tm-menu >>>$/,/^# <<< tm-menu <<<$/d' "$CONF"
        else
            MSG="Bloc incomplet dans $CONF (marqueur de fin absent) : corrige-le à la main."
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
        echo "$M_FIN"
    } >> "$CONF"

    if tmux list-sessions >/dev/null 2>&1; then
        if err=$(tmux source-file "$CONF" 2>&1); then
            MSG="Raccourci Ctrl+b m installé et actif."
        else
            MSG="Installé, mais erreur au rechargement : $err"
        fi
    else
        MSG="Raccourci installé (actif au prochain démarrage de tmux)."
    fi
    (( popup )) || MSG+=" (tmux < 3.2 : le menu s'ouvre dans une fenêtre dédiée)"
    maj_etat_raccourci
}

# ---------- Affichage ----------
draw() {
    local n=${#ITEMS[@]} k it s i w a at prev="" st col nump sp wp stp
    local SW=10 WW=10 NW=3 TW=10 AW=8 CW=9 b1 b2 b3 b4 b5 b6 ac cl ap cp
    local rows groupes=0 A needed vis=0 start=0 end=$n scroll=0 IW c1 c3 hb

    read -r rows _ < <(stty size 2>/dev/null)
    [[ "$rows" =~ ^[0-9]+$ ]] || rows=24

    for it in "${ITEMS[@]}"; do
        IFS='|' read -r s i w a at ac cl <<< "$it"
        (( ${#s} > SW )) && SW=${#s}
        (( ${#w} > WW )) && WW=${#w}
        [ "$s" != "$prev" ] && groupes=$((groupes + 1))
        prev="$s"
    done
    prev=""
    (( SW > 24 )) && SW=24
    (( WW > 28 )) && WW=28
    IW=$(( NW + SW + WW + TW + AW + CW + 17 ))                 # largeur intérieure du tableau
    (( IW < 72 )) && { WW=$(( WW + 72 - IW )); IW=72; }

    # Hauteur disponible pour les lignes du tableau (le reste = titre, cadre, pied)
    A=$(( rows - 14 )); (( A < 3 )) && A=3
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
    rep "─" $((SW + 2)); b2="$REP"
    rep "─" $((WW + 2)); b3="$REP"
    rep "─" $((TW + 2)); b4="$REP"
    rep "─" $((AW + 2)); b5="$REP"
    rep "─" $((CW + 2)); b6="$REP"

    printf '\e[?25l\e[H'
    lg "  ${BOLD}${CYAN}◆ Claude · tmux${RST}   ${DIM}${groupes} session(s) · ${n} fenêtre(s)${RST}"

    if (( n == 0 )); then
        if [ -s "$REGISTRE" ]; then
            lg "  ${JAUNE}Aucune session active. n = nouvelle · r = rouvrir les $(wc -l < "$REGISTRE") session(s) précédente(s).${RST}"
        else
            lg "  ${JAUNE}Aucune session active. Appuie sur n pour en créer une.${RST}"
        fi
        lg ""; lg ""; lg ""
    else
        lg "  ┌${b1}┬${b2}┬${b3}┬${b4}┬${b5}┬${b6}┐"
        printf -v nump '%*s' $NW '#'
        padr "SESSION" $SW; sp="$PAD"
        padr "FENÊTRE" $WW; wp="$PAD"
        padr "ÉTAT" $TW;    stp="$PAD"
        padr "ACTIVITÉ" $AW; ap="$PAD"
        padr "CLAUDE" $CW;  cp="$PAD"
        lg "  │ ${BOLD}${nump}${RST} │ ${BOLD}${sp}${RST} │ ${BOLD}${wp}${RST} │ ${BOLD}${stp}${RST} │ ${BOLD}${ap}${RST} │ ${BOLD}${cp}${RST} │"
        lg "  ├${b1}┼${b2}┼${b3}┼${b4}┼${b5}┼${b6}┤"

        if (( scroll )); then
            if (( start > 0 )); then lg "  ${DIM}▲ ${start} de plus au-dessus${RST}"; else lg ""; fi
        fi

        for ((k = start; k < end; k++)); do
            IFS='|' read -r s i w a at ac cl <<< "${ITEMS[$k]}"
            if (( ! scroll )) && [ -n "$prev" ] && [ "$s" != "$prev" ]; then
                lg "  ├${b1}┼${b2}┼${b3}┼${b4}┼${b5}┼${b6}┤"
            fi
            prev="$s"

            st=""; col=""
            if [ "$s" = "$CUR_S" ] && [ "$i" = "$CUR_I" ]; then
                st="● ici"; col="${VERT}${BOLD}"
            elif [ "${at:-0}" -gt 0 ]; then st="attachée"; col="$JAUNE"
            else st="détachée"; col="$GRIS"
            fi

            printf -v nump '%*s' $NW "$((k + 1))"
            padr "$s" $SW;  sp="$PAD"
            padr "$w" $WW;  wp="$PAD"
            padr "$st" $TW; stp="$PAD"
            padr "$ac" $AW; ap="$PAD"
            padr "$cl" $CW; cp="$PAD"
            case "$cl" in travaille) c3="$JAUNE" ;; attente) c3="$VERT" ;; *) c3="$GRIS" ;; esac

            if (( k == SEL )); then
                lg "${CYAN}${BOLD}▶${RST} ${REV}│ ${nump} │ ${sp} │ ${wp} │ ${stp} │ ${ap} │ ${cp} │${RST}"
            else
                lg "  │ ${nump} │ ${sp} │ ${wp} │ ${col}${stp}${RST} │ ${GRIS}${ap}${RST} │ ${c3}${cp}${RST} │"
            fi
        done

        if (( scroll )); then
            if (( end < n )); then lg "  ${DIM}▼ $((n - end)) de plus en dessous${RST}"; else lg ""; fi
        fi
        lg "  └${b1}┴${b2}┴${b3}┴${b4}┴${b5}┴${b6}┘"
    fi

    # Panneau des actions
    c1=$(( IW / 3 )); c3=$(( IW - 2 * c1 ))
    rep "─" $(( IW - 22 - ${#ETAT_PLAIN} )); hb="$REP"
    lg "  ┌─ ${BOLD}Actions${RST} ${hb} Ctrl+b m ${ETAT_RAC} ─┐"
    acell "$CYAN$BOLD" "↵" "Rejoindre / n°" $c1; r1="$CELL"
    acell "$VERT" n "Nouvelle session" $c1;      r2="$CELL"
    acell "$VERT" w "Nouvelle fenêtre" $c3;      r3="$CELL"
    lg "  │${r1}${r2}${r3}│"
    acell "$ROUGE" x "Fermer fenêtre" $c1;       r1="$CELL"
    acell "$ROUGE" X "Fermer session" $c1;       r2="$CELL"
    acell "$ROUGE" Z "Tout fermer" $c3;          r3="$CELL"
    lg "  │${r1}${r2}${r3}│"
    acell "$VERT" t "Raccourci Ctrl+b m" $c1;    r1="$CELL"
    acell "$VERT" c "Dossier des projets" $c1;   r2="$CELL"
    acell "$VERT" m "Remote: ${REMOTE_MODE}" $c3; r3="$CELL"
    lg "  │${r1}${r2}${r3}│"
    acell "$VERT" e "Renommer fenêtre" $c1;      r1="$CELL"
    acell "$VERT" E "Renommer session" $c1;      r2="$CELL"
    acell "$VERT" r "Rouvrir précédentes" $c3;   r3="$CELL"
    lg "  │${r1}${r2}${r3}│"
    acell "$VERT" h "Aide-mémoire" $c1;          r1="$CELL"
    acell "$VERT" q "Quitter" $c1;               r2="$CELL"
    acell "$VERT" " " "" $c3;                    r3="$CELL"
    lg "  │${r1}${r2}${r3}│"
    rep "─" $IW
    lg "  └${REP}┘"
    if [ -n "$MSG" ]; then
        lg "  ${JAUNE}${MSG}${RST}"; LASTMSG="$MSG"; MSG=""
    elif [ -n "$NUMBUF" ]; then
        lg "  Numéro : ${BOLD}${NUMBUF}${RST}  (Entrée pour valider)"
    else
        lg ""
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
        k+="$r"
    fi
    KEY="$k"
}

confirmer() {
    local rep
    printf '\n  %s%s%s (o/N) ' "$ROUGE" "$1" "$RST"
    read -rsn1 rep
    [[ "$rep" =~ ^[oOyY]$ ]]
}

# ---------- Actions ----------
action_nouvelle_session() {
    local dir nom def out idx wid

    local -a projets=()
    local d k nom_p PW=30 TW=16 b1 b2 b3 etat col np pp tp
    while IFS= read -r d; do
        projets+=("$d"); nom_p="${d##*/}"; (( ${#nom_p} > PW )) && PW=${#nom_p}
    done < <(projets_tries)
    (( PW > 40 )) && PW=40
    rep "─" 5; b1="$REP"; rep "─" $((PW + 2)); b2="$REP"; rep "─" $((TW + 2)); b3="$REP"
    printf '\n  ┌%s┬%s┬%s┐\n' "$b1" "$b2" "$b3"
    padr "PROJET" $PW; pp="$PAD"; padr "ÉTAT" $TW; tp="$PAD"
    printf '  │ %s │ %s │ %s │\n' "${BOLD}  #${RST}" "${BOLD}${pp}${RST}" "${BOLD}${tp}${RST}"
    printf '  ├%s┼%s┼%s┤\n' "$b1" "$b2" "$b3"
    for k in "${!projets[@]}"; do
        nom_p="${projets[$k]##*/}"
        if tmux has-session -t "=${nom_p//[.:|]/-}" 2>/dev/null; then etat="session ouverte"; col="$JAUNE"; else etat="—"; col="$GRIS"; fi
        printf -v np '%3d' "$((k + 1))"; padr "$nom_p" $PW; pp="$PAD"; padr "$etat" $TW; tp="$PAD"
        printf '  │ %s │ %s │ %s │\n' "$np" "$pp" "${col}${tp}${RST}"
    done
    printf '  ├%s┼%s┼%s┤\n' "$b1" "$b2" "$b3"
    padr "Nouveau projet (dossier vide)" $PW; pp="$PAD"; padr "" $TW; tp="$PAD"
    printf '  │ %s │ %s │ %s │\n' "${VERT}${BOLD}  n${RST}" "$pp" "$tp"
    padr "Idées, sans projet précis" $PW; pp="$PAD"
    printf '  │ %s │ %s │ %s │\n' "${VERT}${BOLD}  i${RST}" "$pp" "$tp"
    printf '  └%s┴%s┴%s┘\n' "$b1" "$b2" "$b3"

    local NB="" v tot=${#projets[@]}
    dir=""
    while true; do
        printf '\r  Touche : numéro du projet, n = nouveau, i = idées, Échap = annuler  %s\e[K' "$NB"
        lire_touche
        case "$KEY" in
            [0-9])
                NB+="$KEY"; v=$((10#$NB))
                (( v > tot )) && { NB="$KEY"; v=$((10#$NB)); }
                if (( v < 1 || v > tot )); then NB=""; continue; fi
                # Saut immédiat si aucun autre numéro ne peut commencer par ces chiffres
                (( v * 10 > tot )) && { dir="${projets[$((v - 1))]}"; break; } ;;
            "") (( v >= 1 && v <= tot )) && [ -n "$NB" ] && { dir="${projets[$((v - 1))]}"; break; } ;;
            n|i) dir="$KEY"; break ;;
            q|$'\e') MSG="Annulé."; return ;;
        esac
    done
    if [ "$dir" = "n" ]; then
        printf '\n'
        printf '\e[?25h'
        read -e -r -p "  Nom du nouveau projet (vide = annuler) : " nom_p
        printf '\e[?25l'
        [ -z "$nom_p" ] && { MSG="Annulé."; return; }
        if [[ ! "$nom_p" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then MSG="Nom de projet : lettres, chiffres, - et _ seulement."; return; fi
        dir="$PROJETS_DIR/$nom_p"
        if [ -e "$dir" ]; then MSG="Le projet '$nom_p' existe déjà."; return; fi
        mkdir -p "$dir" && git -C "$dir" init -q 2>/dev/null
    elif [ "$dir" = "i" ]; then
        dir="$PROJETS_DIR/_idees"; mkdir -p "$dir"
    fi
    [ -z "$dir" ] && { MSG="Annulé."; return; }
    [[ "$dir" == "~"* ]] && dir="${HOME}${dir#\~}"
    if [ ! -d "$dir" ]; then MSG="Dossier introuvable : $dir"; return; fi

    def=$(basename "$dir"); def=${def//[.:|]/-}; def=${def#_}
    if [ -z "$def" ] || [ "$def" = "/" ]; then def="projet"; fi

    nom="$def"
    # Session déjà ouverte pour ce projet : on la rejoint au lieu de refuser
    if tmux has-session -t "=$nom" 2>/dev/null; then rejoindre "$nom" "$(tmux display-message -p -t "=$nom" '#{window_index}')"; return; fi

    choisir_reprise "$dir" "--continue" || { MSG="Annulé."; return; }
    out=$(tmux new-session -d -s "$nom" -n "$nom-1" -c "$dir" -P -F '#{window_index}|#{window_id}') \
        || { MSG="Échec de la création de la session."; return; }
    IFS='|' read -r idx wid <<< "$out"
    reg_ajouter "$nom" "$dir"
    lancer_claude "$wid" "$nom-1" "$RESUME"
    rejoindre "$nom" "$idx"
}

action_nouvelle_fenetre() {
    local s nom out idx wid dir
    if (( ${#ITEMS[@]} == 0 )); then MSG="Aucune session : crée-en une avec n."; return; fi
    IFS='|' read -r s _ <<< "${ITEMS[$SEL]}"
    nom=$(prochain_nom "$s")
    dir=$(tmux display-message -p -t "=$s:" '#{pane_current_path}' 2>/dev/null)
    [ -d "$dir" ] || dir="$HOME"
    choisir_reprise "$dir" "" || { MSG="Annulé."; return; }
    out=$(tmux new-window -t "=$s:" -n "$nom" -c "$dir" -P -F '#{window_index}|#{window_id}') \
        || { MSG="Échec de la création de la fenêtre."; return; }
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
    MSG="Remote Control : $REMOTE_MODE (appliqué aux prochaines sessions/fenêtres)."
}

action_renommer() {   # $1 = session | fenetre
    local s i w nv d
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s i w _ <<< "${ITEMS[$SEL]}"
    printf '\n\e[?25h'
    if [ "$1" = session ]; then read -e -r -p "  Nouveau nom de la session (vide = annuler) : " -i "$s" nv
    else read -e -r -p "  Nouveau nom de la fenêtre (vide = annuler) : " -i "$w" nv; fi
    printf '\e[?25l'
    if [ -z "$nv" ]; then MSG="Annulé."; return; fi
    if [[ "$nv" == *[.:\|]* ]]; then MSG="Caractères interdits dans un nom : . : |"; return; fi
    if [ "$1" = session ]; then
        [ "$nv" = "$s" ] && { MSG="Annulé."; return; }
        if tmux has-session -t "=$nv" 2>/dev/null; then MSG="La session '$nv' existe déjà."; return; fi
        tmux rename-session -t "=$s" "$nv" || { MSG="Échec du renommage."; return; }
        d=$(awk -F'|' -v s="$s" '$1 == s {print $2}' "$REGISTRE" 2>/dev/null)
        if [ -n "$d" ]; then reg_retirer "$s"; reg_ajouter "$nv" "$d"; fi
        MSG="Session renommée en '$nv'."
    else
        tmux rename-window -t "=$s:$i" "$nv" && MSG="Fenêtre renommée en '$nv'."
    fi
}

# Rouvre les sessions du registre qui n'existent plus (conversation reprise avec --continue)
action_restaurer() {
    local s d n=0 out idx wid mode
    if [ ! -s "$REGISTRE" ]; then MSG="Rien à rouvrir."; return; fi
    while IFS='|' read -r s d; do
        [ -d "$d" ] || continue
        tmux has-session -t "=$s" 2>/dev/null && continue
        out=$(tmux new-session -d -s "$s" -n "$s-1" -c "$d" -P -F '#{window_index}|#{window_id}' </dev/null) || continue
        IFS='|' read -r idx wid <<< "$out"
        mode=""; a_conversation "$d" && mode="--continue"
        lancer_claude "$wid" "$s-1" "$mode" noask
        n=$((n + 1))
    done < "$REGISTRE"
    MSG="$n session(s) rouverte(s)."
}

action_fermer_fenetre() {
    local s i w
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s i w _ <<< "${ITEMS[$SEL]}"
    if confirmer "Fermer la fenêtre '$w' de la session '$s' ?"; then
        tmux kill-window -t "=$s:$i" && MSG="Fenêtre '$w' fermée."
        tmux has-session -t "=$s" 2>/dev/null || reg_retirer "$s"
    else
        MSG="Annulé."
    fi
}

action_fermer_session() {
    local s extra=""
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s _ <<< "${ITEMS[$SEL]}"
    [ "$s" = "$CUR_S" ] && extra=" (c'est ta session actuelle)"
    if confirmer "Fermer la session '$s' et tout ce qui y tourne${extra} ?"; then
        tmux kill-session -t "=$s" && MSG="Session '$s' fermée." && reg_retirer "$s"
    else
        MSG="Annulé."
    fi
}

action_fermer_tout() {
    local rep
    (( ${#ITEMS[@]} == 0 )) && return
    printf '\n  %sTout fermer arrêtera TOUS les programmes en cours (Claude inclus).%s' "$ROUGE" "$RST"
    printf '\n  Tape OUI pour confirmer : \e[?25h'
    read -r rep
    printf '\e[?25l'
    if [ "$rep" = "OUI" ]; then
        tmux kill-server 2>/dev/null
        : > "$REGISTRE" 2>/dev/null
        MSG="Toutes les sessions ont été fermées."
    else
        MSG="Annulé."
    fi
}

aide_titre() { printf '\n  %s%s%s\n' "$BOLD$CYAN" "$1" "$RST"; }
aide_sep()   { printf '  +--------------------+--------------------------------------------+\n'; }
aide_ligne() {
    padr "$1" 18; local a="$PAD"
    padr "$2" 42
    printf '  | %s | %s |\n' "$a" "$PAD"
}

aide_memoire() {
    printf '\e[2J\e[H'
    printf '\n  %s=== Aide-mémoire tmux ===%s\n' "$BOLD$CYAN" "$RST"
    printf '  %sRappel : appuie sur Ctrl+b, RELÂCHE, puis sur la touche suivante.%s\n' "$JAUNE" "$RST"
    printf '  %sChaque session/fenêtre créée ici lance : %s %s <projet>-<n>%s\n' "$DIM" "$CLAUDE_BIN" "$CLAUDE_OPTS" "$RST"

    aide_titre "SESSIONS"
    aide_sep
    aide_ligne "Ctrl+b  m"        "Ouvrir ce menu (à installer avec t)"
    aide_ligne "Ctrl+b  s"        "Liste des sessions (flèches + Entrée)"
    aide_ligne "Ctrl+b  (  /  )"  "Session précédente / suivante"
    aide_ligne 'Ctrl+b  $'        "Renommer la session courante"
    aide_ligne "Ctrl+b  d"        "Détacher (tout continue en arrière-plan)"
    aide_sep

    aide_titre "FENÊTRES"
    aide_sep
    aide_ligne "Ctrl+b  w"        "Arbre de toutes les sessions et fenêtres"
    aide_ligne "Ctrl+b  c"        "Nouvelle fenêtre (sans Claude)"
    aide_ligne "Ctrl+b  ,"        "Renommer la fenêtre courante"
    aide_ligne "Ctrl+b  n  /  p"  "Fenêtre suivante / précédente"
    aide_ligne "Ctrl+b  0 à 9"    "Aller à la fenêtre n°"
    aide_ligne "Ctrl+b  &"        "Fermer la fenêtre courante"
    aide_sep

    aide_titre "PANNEAUX"
    aide_sep
    aide_ligne "Ctrl+b  %"        "Diviser gauche / droite"
    aide_ligne 'Ctrl+b  "'        "Diviser haut / bas"
    aide_ligne "Ctrl+b  flèches"  "Changer de panneau"
    aide_ligne "Ctrl+b  z"        "Agrandir / réduire le panneau"
    aide_ligne "Ctrl+b  x"        "Fermer le panneau"
    aide_sep

    printf '\n  Appuie sur une touche pour revenir au menu...'
    read -rsn1 _
    printf '\e[2J'
}

# ---------- Boucle principale ----------
PREMIER=0
if [ -z "$PROJETS_DIR" ]; then
    printf '\e[2J\e[H\n  %sBienvenue dans tm !%s Première utilisation : un seul réglage à faire.\n' "$BOLD$CYAN" "$RST"
    configurer_projets || { echo "  Configuration annulée."; exit 1; }
    PREMIER=1
fi
maj_etat_raccourci
if (( PREMIER )) && ! raccourci_installe; then installer_raccourci; fi
LASTMSG=""
printf '\e[2J'
while true; do
    charger
    N=${#ITEMS[@]}

    # Au premier affichage, placer la sélection sur la fenêtre actuelle
    if (( FIRST )); then
        FIRST=0
        for ((k = 0; k < N; k++)); do
            IFS='|' read -r s i _ <<< "${ITEMS[$k]}"
            if [ "$s" = "$CUR_S" ] && [ "$i" = "$CUR_I" ]; then SEL=$k; break; fi
        done
    fi
    (( SEL >= N )) && SEL=$((N - 1))
    (( SEL < 0 )) && SEL=0

    draw
    lire_touche 3
    if [ "$KEY" = "__tick" ]; then MSG="$LASTMSG"; else LASTMSG=""; fi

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
            if (( v > N )); then NUMBUF="$KEY"; v=$((10#$NUMBUF)); fi
            if (( v < 1 || v > N )); then
                NUMBUF=""
            else
                SEL=$((v - 1))
                # Saut immédiat si aucun autre numéro ne peut commencer par ces chiffres
                if (( v * 10 > N )); then NUMBUF=""; aller "$SEL"; fi
            fi ;;
        $'\x7f'|$'\b')
            NUMBUF="${NUMBUF%?}" ;;
        $'\e')
            NUMBUF="" ;;
        __tick) ;;
        n) action_nouvelle_session; printf '\e[2J' ;;
        e) action_renommer fenetre; printf '\e[2J' ;;
        E) action_renommer session; printf '\e[2J' ;;
        r) action_restaurer; printf '\e[2J' ;;
        m) action_remote ;;
        c) printf '\e[2J\e[H'; configurer_projets && MSG="Dossier des projets : $PROJETS_DIR"; printf '\e[2J' ;;
        w) action_nouvelle_fenetre; printf '\e[2J' ;;
        x) action_fermer_fenetre;   printf '\e[2J' ;;
        X) action_fermer_session;   printf '\e[2J' ;;
        Z) action_fermer_tout;      printf '\e[2J' ;;
        t|T) installer_raccourci ;;
        h|H|'?') aide_memoire ;;
        q|Q) printf '\e[2J\e[H\e[?25h'; exit 0 ;;
    esac
done
