#!/usr/bin/env bash
# tm - Menu tmux visuel pour Claude Code
#      Sessions et fenêtres en tableau, navigation avec les flèches ou le numéro.
#      Chaque session / fenêtre créée démarre automatiquement :
#          claude --remote-control "<projet>-<n>"
#
# Installation :
#   cp tmux-menu.sh /usr/local/bin/tm && chmod +x /usr/local/bin/tm
# Raccourci (menu plein écran par-dessus ta session) :
#   lance "tm", puis appuie sur "t" pour installer Ctrl+b m

# ---------- Réglages ----------
CLAUDE_BIN="claude"      # commande de Claude Code
CLAUDE_OPTS="--remote-control"   # le nom "<projet>-<n>" est ajouté après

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
    local l
    while IFS= read -r l; do
        [ -n "$l" ] && ITEMS+=("$l")
    done < <(tmux list-windows -a -F '#{session_name}|#{window_index}|#{window_name}|#{window_active}|#{session_attached}' 2>/dev/null)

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

# Démarre Claude (avec Remote Control) dans une fenêtre : lancer_claude <id_fenêtre> <nom>
# Le texte est tapé dans le shell de la fenêtre : si Claude se ferme, la fenêtre reste utilisable.
lancer_claude() {
    local cmd
    printf -v cmd '%s %s %q' "$CLAUDE_BIN" "$CLAUDE_OPTS" "$2"
    tmux send-keys -t "$1" "$cmd" Enter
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
    local SW=10 WW=10 NW=3 TW=10 b1 b2 b3 b4
    local rows groupes=0 A needed vis=0 start=0 end=$n scroll=0 IW c1 c3 hb

    read -r rows _ < <(stty size 2>/dev/null)
    [[ "$rows" =~ ^[0-9]+$ ]] || rows=24

    for it in "${ITEMS[@]}"; do
        IFS='|' read -r s i w a at <<< "$it"
        (( ${#s} > SW )) && SW=${#s}
        (( ${#w} > WW )) && WW=${#w}
        [ "$s" != "$prev" ] && groupes=$((groupes + 1))
        prev="$s"
    done
    prev=""
    (( SW > 24 )) && SW=24
    (( WW > 28 )) && WW=28
    IW=$(( NW + SW + WW + TW + 11 ))                 # largeur intérieure du tableau
    (( IW < 72 )) && { WW=$(( WW + 72 - IW )); IW=72; }

    # Hauteur disponible pour les lignes du tableau (le reste = titre, cadre, pied)
    A=$(( rows - 12 )); (( A < 3 )) && A=3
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

    printf '\e[?25l\e[H'
    lg "  ${BOLD}${CYAN}◆ Claude · tmux${RST}   ${DIM}${groupes} session(s) · ${n} fenêtre(s)${RST}"

    if (( n == 0 )); then
        lg "  ${JAUNE}Aucune session active. Appuie sur n pour en créer une.${RST}"
        lg ""; lg ""; lg ""
    else
        lg "  ┌${b1}┬${b2}┬${b3}┬${b4}┐"
        printf -v nump '%*s' $NW '#'
        padr "SESSION" $SW; sp="$PAD"
        padr "FENÊTRE" $WW; wp="$PAD"
        padr "ÉTAT" $TW;    stp="$PAD"
        lg "  │ ${BOLD}${nump}${RST} │ ${BOLD}${sp}${RST} │ ${BOLD}${wp}${RST} │ ${BOLD}${stp}${RST} │"
        lg "  ├${b1}┼${b2}┼${b3}┼${b4}┤"

        if (( scroll )); then
            if (( start > 0 )); then lg "  ${DIM}▲ ${start} de plus au-dessus${RST}"; else lg ""; fi
        fi

        for ((k = start; k < end; k++)); do
            IFS='|' read -r s i w a at <<< "${ITEMS[$k]}"
            if (( ! scroll )) && [ -n "$prev" ] && [ "$s" != "$prev" ]; then
                lg "  ├${b1}┼${b2}┼${b3}┼${b4}┤"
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

            if (( k == SEL )); then
                lg "${CYAN}${BOLD}▶${RST} ${REV}│ ${nump} │ ${sp} │ ${wp} │ ${stp} │${RST}"
            else
                lg "  │ ${nump} │ ${sp} │ ${wp} │ ${col}${stp}${RST} │"
            fi
        done

        if (( scroll )); then
            if (( end < n )); then lg "  ${DIM}▼ $((n - end)) de plus en dessous${RST}"; else lg ""; fi
        fi
        lg "  └${b1}┴${b2}┴${b3}┴${b4}┘"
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
    acell "$VERT" h "Aide-mémoire" $c1;          r2="$CELL"
    acell "$VERT" q "Quitter" $c3;               r3="$CELL"
    lg "  │${r1}${r2}${r3}│"
    rep "─" $IW
    lg "  └${REP}┘"
    if [ -n "$MSG" ]; then
        lg "  ${JAUNE}${MSG}${RST}"; MSG=""
    elif [ -n "$NUMBUF" ]; then
        lg "  Numéro : ${BOLD}${NUMBUF}${RST}  (Entrée pour valider)"
    else
        lg ""
    fi
    printf '\e[J'
}

lire_touche() {
    local k r=""
    IFS= read -rsn1 k || { KEY="q"; return; }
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

    printf '\n\e[?25h'
    read -e -r -p "  Dossier du projet (vide = annuler) : " -i "$PWD" dir
    printf '\e[?25l'
    [ -z "$dir" ] && { MSG="Annulé."; return; }
    [[ "$dir" == "~"* ]] && dir="${HOME}${dir#\~}"
    if [ ! -d "$dir" ]; then MSG="Dossier introuvable : $dir"; return; fi

    def=$(basename "$dir"); def=${def//[.:|]/-}
    if [ -z "$def" ] || [ "$def" = "/" ]; then def="projet"; fi

    printf '\e[?25h'
    read -e -r -p "  Nom de la session (vide = annuler)  : " -i "$def" nom
    printf '\e[?25l'
    [ -z "$nom" ] && { MSG="Annulé."; return; }
    if [[ "$nom" == *[.:\|]* ]]; then MSG="Caractères interdits dans un nom : . : |"; return; fi
    if tmux has-session -t "=$nom" 2>/dev/null; then MSG="La session '$nom' existe déjà."; return; fi

    out=$(tmux new-session -d -s "$nom" -n "$nom-1" -c "$dir" -P -F '#{window_index}|#{window_id}') \
        || { MSG="Échec de la création de la session."; return; }
    IFS='|' read -r idx wid <<< "$out"
    lancer_claude "$wid" "$nom-1"
    rejoindre "$nom" "$idx"
}

action_nouvelle_fenetre() {
    local s nom out idx wid dir
    if (( ${#ITEMS[@]} == 0 )); then MSG="Aucune session : crée-en une avec n."; return; fi
    IFS='|' read -r s _ <<< "${ITEMS[$SEL]}"
    nom=$(prochain_nom "$s")
    dir=$(tmux display-message -p -t "=$s:" '#{pane_current_path}' 2>/dev/null)
    [ -d "$dir" ] || dir="$HOME"
    out=$(tmux new-window -t "=$s:" -n "$nom" -c "$dir" -P -F '#{window_index}|#{window_id}') \
        || { MSG="Échec de la création de la fenêtre."; return; }
    IFS='|' read -r idx wid <<< "$out"
    lancer_claude "$wid" "$nom"
    rejoindre "$s" "$idx"
}

action_fermer_fenetre() {
    local s i w
    (( ${#ITEMS[@]} == 0 )) && return
    IFS='|' read -r s i w _ <<< "${ITEMS[$SEL]}"
    if confirmer "Fermer la fenêtre '$w' de la session '$s' ?"; then
        tmux kill-window -t "=$s:$i" && MSG="Fenêtre '$w' fermée."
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
        tmux kill-session -t "=$s" && MSG="Session '$s' fermée."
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
maj_etat_raccourci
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
    lire_touche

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
        n) action_nouvelle_session; printf '\e[2J' ;;
        w) action_nouvelle_fenetre; printf '\e[2J' ;;
        x) action_fermer_fenetre;   printf '\e[2J' ;;
        X) action_fermer_session;   printf '\e[2J' ;;
        Z) action_fermer_tout;      printf '\e[2J' ;;
        t|T) installer_raccourci ;;
        h|H|'?') aide_memoire ;;
        q|Q) printf '\e[2J\e[H\e[?25h'; exit 0 ;;
    esac
done
