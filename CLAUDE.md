# tm-menu — menu tmux visuel pour sessions Claude Code

Langue : français, concis. Gabriel est un gars d'infrastructure, pas un développeur : expliquer simplement.
Le script s'installe dans `/usr/local/bin/tm` (commande `tm`). **Source de vérité = `/usr/local/bin/tm`** ;
`~/projets/tm-menu/tm` en est la copie versionnée (resynchroniser : `cp /usr/local/bin/tm ~/projets/tm-menu/tm`).
Avant toute modification : `cp /usr/local/bin/tm /usr/local/bin/tm.bak`.

## But
Un seul fichier bash. Menu en tableau, appelable à tout moment (aussi en popup `Ctrl+b m`), pour voir, créer,
rejoindre et fermer sessions/fenêtres tmux. Une session = un projet ; une fenêtre = une conversation Claude.
Chaque session/fenêtre créée lance `claude --remote-control "<session>-<n>"` via `send-keys`
(la fenêtre reste utilisable si on quitte Claude).

## Spécification (validée par Gabriel)
- Tableau unique `# | SESSION | FENÊTRE | ÉTAT` (● ici / attachée / détachée), séparateur entre sessions,
  fenêtre actuelle présélectionnée, défilement ▲/▼ si terminal trop petit.
- Touches : ↑↓/j/k + Entrée, ou numéro (saut immédiat si aucun autre numéro ne peut commencer par les chiffres tapés),
  `n` nouvelle session (dossier puis nom, fenêtre `<nom>-1`), `w` nouvelle fenêtre (`<session>-<max+1>`),
  `x` fermer fenêtre, `X` fermer session, `Z` tout fermer (taper OUI), `t` installer le raccourci, `h` aide, `q` quitter.
- Noms refusés : vides, déjà existants, contenant `. : |`.
- PAS de création de plusieurs sessions/fenêtres d'un coup (retiré volontairement).
- `t` : bloc `# >>> tm-menu >>>` … `# <<< tm-menu <<<` dans `~/.tmux.conf`
  (`bind m display-popup -E -w 100% -h 100% -d "#{pane_current_path}" "<script>"`, repli `new-window` si tmux < 3.2),
  réinstallation propre sans doublon, supprime les vieilles lignes « bind m … 80% », `source-file` si serveur actif.
- Détails techniques à garder : cibles `=session` / `=session:index`, `-P -F '#{window_index}|#{window_id}'`,
  `LC_CTYPE` UTF-8, flèches via `read -rsn1` + `-n2 -t 0.1`, `exit 0` après `switch-client` (ferme le popup).
- Claude Remote Control : connexion claude.ai requise, pas de `ANTHROPIC_API_KEY`, une session distante par processus.

## État au 2026-10-27
- Cause du « menu vide » : aucun serveur tmux ne tournait (les sessions étaient mortes avec la session Claude coupée). Pas un bug du script.
- Version installée = la bonne (menu n/w/x/X/Z/t/h/q). `bash -n` OK ; shellcheck absent de la machine.
- Corrections faites : colonne ÉTAT remplie pour toutes les lignes (avant : vide pour les fenêtres non actives) ;
  « Annulé. » affiché si dossier/nom vide.
- Tests faits sur un banc isolé (tmux `-L outer`, `TMUX_TMPDIR` + `HOME` de test, faux `claude`) : tous OK —
  création session/fenêtre (dossier, noms, args claude), validation des noms, dossier inexistant, x, X, Z (OUI/annulé),
  popup `Ctrl+b m`, présélection, numéros à 1 et 2 chiffres, flèches+Entrée, défilement en terminal de 18 lignes, `t` ×2 (un seul bloc), aide `h`.
- Limite connue : en mode défilement, le séparateur entre groupes de sessions n'est pas affiché (manque de place).
- **Non testé sur la vraie machine** : le raccourci `t` sur le vrai `~/.tmux.conf` (volontairement NON installé, Gabriel veut le faire avec le script),
  un vrai `claude --remote-control`, et `claude` trouvé dans le PATH d'un shell tmux (`~/.bashrc` ajoute `~/.local/bin`, donc probable).
- Sauvegardes : `/usr/local/bin/tm.bak` (13:50, avant la session coupée), `/usr/local/bin/tm.avant-session` (début de cette session).
  `tm.bak-13h50` ici = copie de la première.

## Prochaine étape
Gabriel ferme la session actuelle, ouvre un vrai terminal **dans tmux** et teste lui-même :
1. `tm` hors tmux, puis dans tmux ; 2. touche `t` (installe `Ctrl+b m`), `t` encore (un seul bloc) ; 3. `Ctrl+b m` en popup ;
4. `n` puis `w` : noms `projet-1`, `projet-2`, Claude démarre avec `--remote-control`, bon dossier ; 5. fermer fenêtre/session.
Corriger ce qui sort du test. Le visuel du menu : Gabriel le trouvait « laid » ; demander ce qui dérange avant de le refaire.

## Idées plus tard (ne PAS faire sans demander)
- Reprendre une conversation (`claude --continue` / `--resume`) à la création d'une fenêtre.
- Renommer une session/fenêtre depuis le menu.

## Rejouer le banc de test (sans toucher aux vraies sessions)
Dans un tmux séparé : `tmux -L outer new-session -d -s out -x 110 -y 30 "env -u TMUX HOME=<tmp> TMUX_TMPDIR=<tmp> PATH=<tmp>/bin:\$PATH bash --norc"`,
`tmux -L outer set -g prefix C-a` (évite le conflit de préfixe), faux `claude` dans `<tmp>/bin` + `export PATH` dans `<tmp>/home/.bash_profile`
(les shells tmux sont des shells de login). Piloter avec `tmux -L outer send-keys` / `capture-pane -p`.
Détacher le client interne avec `tmux detach-client -t <client>` (boucle sur `list-clients`).

## v2 (2026-10-27, soir) — ajouts, testés sur banc isolé seulement
- Config portable : `~/.config/tm/config` (`PROJETS_DIR`, surcharge `TM_PROJETS`). Absente → `tm` demande où sont les projets
  (défaut deviné), puis installe le raccourci `Ctrl+b m`. Touche `c` pour changer. Plus aucun chemin `~/projets` en dur.
- `n` : tableau des projets (triés par dernière conversation Claude), numéro = 1 appui sans Entrée, `i` = session « idées » (`_idees`), `n` = nouveau projet.
  Session déjà ouverte → on la rejoint. Si une conversation existe dans le dossier : c continuer / r choisir / n nouvelle (Entrée = continuer pour une session, nouvelle pour une fenêtre).
- `~/.config/tm/sessions` = registre « session|dossier » ; `r` rouvre celles qui ont disparu (`--continue`). `e`/`E` renomment fenêtre/session.
- Colonnes ACTIVITÉ (âge) et CLAUDE (travaille/attente/—), rafraîchies toutes les 3 s.
- **Non vérifié avec le vrai Claude** : détection `pane_current_command` ∈ claude|node|version, et texte « esc to interrupt » pour « travaille ».
- Nom Remote Control = `<fenêtre> (JJ/MM HHhMM)` (les noms tmux restent sans date). Avant : `tm.avant-date`.
- Sauvegardes : `/usr/local/bin/tm.avant-v2` (avant ces ajouts), `tm.bak`.
- Touche `m` : mode Remote Control `toujours` / `jamais` / `demander` (cycle), sauvegardé dans `REMOTE_MODE` de la config. `r` (rouvrir) ne pose jamais la question. Avant : `tm.avant-remote`.
- **Menu simplifié + sous-menus** : panneau principal = ↵ n w / f e r / o h q. `f` = tableau Fermer (fenêtre 1-3, session 4-6, `g` commit+push seul, `Z` tout fermer) ;
  `o` = Réglages (m remote, c dossier, t raccourci). `x X Z E m c t` restent actifs comme raccourcis cachés.
- **Fermeture propre** : `tm` envoie une consigne à Claude (`send-keys`), attend la fin (« esc to interrupt »), **vérifie** (NOTES.md plus récent que le début ; `git status` propre et pas « ahead »),
  puis `/exit` et ferme. Sinon la fenêtre reste ouverte avec un message. Notes écrites dans `<dossier du projet>/NOTES.md`. Avant : `tm.avant-fermeture`.
  Testé avec un faux Claude seulement (nom de processus `node`) ; à valider avec le vrai Claude.
- **Fermer** (`f`, `x` ou `X`) : le tableau reste visible, seul le panneau du bas change (mode `MODE=fermer`) ; flèches pour viser la ligne, 1-3 fenêtre / 4-6 session, `g` commit+push seul, `Z` tout fermer, Échap retour.
- **Fuseau** : `FUSEAU=America/Toronto` dans `~/.config/tm/config` (le CT est en UTC) ; sert à l'heure du nom Remote Control. Avant : `tm.avant-menufermer`.
- **Tableau en arbre** : ligne de session (▾, résumé : état, activité la plus récente, Claude travaille/attente) puis ses fenêtres (├ └). Toutes les lignes sont numérotées/sélectionnables.
  Entrée sur une session = rejoindre sa fenêtre active ; `e` renomme et `f` ferme la ligne visée (session entière ou fenêtre selon la ligne). ITEMS = `session|index|fenêtre|active|attachée|activité|claude|type(S/W)`. Avant : `tm.avant-arbre`.
- **Fiche `i`** : sur une fenêtre = tmux (session, panneau, activité), projet (git, NOTES.md), processus Claude (pid, mémoire, commande), conversation (titre, période, messages, modèle, contexte en tokens, skills/commandes, outils, permissions, Remote) lue dans le dernier `.jsonl` du dossier (python3 requis, sinon section omise) ; sur une session = résumé de ses fenêtres. Affichée dans `less`. Avant : `tm.avant-infos`.
  Limite : plusieurs fenêtres dans le même dossier → la conversation affichée est la plus récente du dossier. Pourcentage de contexte = estimation sur 200 k (1 M si le modèle contient « 1m »).
- **ATTENTION banc de test** : ne jamais utiliser le vrai `HOME` (le shell tmux retrouve le vrai `claude` via `~/.bashrc` et `--continue` rouvre la vraie conversation). Copier le `.jsonl` dans un `HOME` de test.
- **Garde anti-collision Remote** : deux Claude sur la même conversation (`--continue`) = le second débranche le Remote Control du premier (« another connection took over this session »).
  `tm` détecte (`claude_ouvert_dans`) un Claude déjà lancé dans le même dossier : l'option « continuer » est retirée (Entrée = nouvelle) et `r` (rouvrir) ne met pas `--continue`. Avant : `tm.avant-garde`.
- **Numéros** : seules les lignes de fenêtre sont numérotées (WIDX) ; Entrée sur une ligne de session ne fait rien (message). Session = seulement pour `f` `e` `i`.
- **Approbations** : `etat_claude` renvoie `approbation` (regex « Do you want to… », « ❯ 1. Yes », « Esc to cancel » dans les 30 dernières lignes non vides — **à valider avec le vrai Claude**).
  Colonne CLAUDE en rouge + bandeau ⚠ sous le tableau (texte de la demande, `APPR`). La fermeture propre refuse si une approbation attend.
- **Veille (popup)** : `tm --veille` tourne en arrière-plan (pidfile `~/.config/tm/veille.pid`, démarré par `tm`, s'arrête quand tmux meurt) ; si une fenêtre que le client ne regarde pas demande une approbation → `display-popup` (`tm --alerte s i`, Entrée = aller répondre, Échap = ignorer, touches tapées dans la 1re seconde ignorées).
  Réglage `VEILLE=oui|non` (menu `o` puis `a`). Avant : `tm.avant-approb`.
- **Répondre aux approbations** : menu `a` (approuver = Entrée sur « ❯ 1. Yes », refusé si cette ligne n'est pas à l'écran) / `d` (refuser = Échap), avec texte complet + confirmation ; popup `a` / `d` / ↵ / Échap. `repondre_approbation` revérifie l'état juste avant d'envoyer et contrôle que la demande a disparu. Avant : `tm.avant-reponse`.
- **Détection d'approbation stricte** (`approbation_visible`) : faux positif réel constaté (le texte cité dans une réponse de Claude, « ❯ 1. Yes », faisait croire à une demande). Exige « 1. Yes » suivi d'une option « N. No » dans les 15 dernières lignes non vides, ancrées en début de ligne.
- **Popup** : compte à rebours de 2,5 s pendant lequel les touches sont avalées (anti-frappe accidentelle), puis a / d / ↵ / Échap. Avant : `tm.avant-faux`. Après toute modification de `tm`, relancer la veille (`kill $(cat ~/.config/tm/veille.pid)` puis `tm --veille`) : bash lit le script en cours d'exécution.
- **Barre d'onglets** (`BARRE=oui|non`, menu `o` puis `b`) : barre d'état tmux en haut, ligne 1 = session + onglets des fenêtres (Ctrl+b chiffre, `base-index 1`, `renumber-windows on`), ligne 2 = fenêtres des autres sessions (seulement s'il y en a).
  Pastille ● verte = attend, jaune = travaille ; onglet rouge ⚠ = approbation en attente. Alimenté par la veille via les options tmux `@etat` (fenêtre) et `@autres` (session) — **cible session = `=nom:` avec le deux-points**.
  Les réglages d'origine sont sauvegardés dans `~/.config/tm/barre.sauv` et remis à la désactivation. La veille relit `~/.config/tm/config` à chaque cycle (le menu n'a qu'à écrire le fichier) et tourne si `VEILLE` ou `BARRE` est `oui`.
  Le bloc `~/.tmux.conf` démarre aussi la veille (`run-shell -b "tm --demarrer"`) : refaire `t` pour le mettre à jour. Avant : `tm.avant-barre`. Ne JAMAIS faire `pkill -f "tm --veille"` (tue aussi la vraie veille et sa propre commande).
- **Barre v2 (remplace la description « Barre d'onglets » ci-dessus)** : onglets plats (pastille n° + nom + point d'état), actif bleu clair, ⚠ rouge = approbation, compteur « ⚠ N en attente » à droite ; **numérotation GLOBALE** (même ordre que le menu) stockée dans `@num` par la veille ;
  `Ctrl+b 1-9/0` = `tm --aller N <client>` (saute à la fenêtre N de n'importe quelle session). Barre toujours sur 2 lignes (hauteur fixe, sinon les panneaux Claude se redessinent mal) ; ligne 2 = « ailleurs ▸ » les autres sessions, ou un rappel des raccourcis s'il n'y en a pas.
  `base-index`/`renumber-windows` ne sont plus modifiés (restaurés depuis `barre.sauv`). Avant : `tm.avant-visuel`.
- **Barre v3 (remplace v2)** : UNE ligne ; onglets des fenêtres de la session courante séparés par `│` (surbrillance native instantanée), puis `┃` et les onglets des autres sessions (`@autres`, mis à jour par la veille) ; plus de pastilles de session (le nom de fenêtre contient déjà la session).
  `Ctrl+b 1-9/0` = commandes tmux natives `switch-client -t =session:index`, reliées par la veille à chaque changement de liste (aucun processus ; l'ancien `tm --aller` est supprimé). `status-format[0]` est remplacé (restauré depuis `barre.sauv` ; option absente de la sauvegarde = `set -gu`).
  **Écran noir au changement d'onglet** : cause constatée = fenêtres de tailles différentes (144x51 vs client 156x53) → redimensionnement au premier affichage, Claude se redessine. `taille_client` donne `-x -y` à `new-session` (menu `n` et `r`). Avant : `tm.avant-barre2`.
- **Barre v4 (remplace v3)** : onglets TOUS à place fixe, dans l'ordre du menu (`│` entre fenêtres d'une session, `┃` entre sessions) ; seule la fenêtre affichée change de couleur, calculé par tmux (`#{?#{==:#{window_id},@N},actif,inactif}` dans l'option globale `@barre`, construite par la veille ; `status-format[0]` = `#{E:@barre}` + droite).
  Actif = pastille blanche + nom blanc sur bleu foncé (colour25) : l'ancien fond clair (colour75) + texte noir (colour16) était illisible. Clic de souris = `range=user|tN` + `MouseDown1Status` → `tm --clic tN client` (`--clic`/`--demarrer` font `trap - EXIT` : `run-shell` afficherait le `\e[?25h` du trap).
  **Piège banc de test** : la commande `tm` lancée depuis l'outil Bash hérite de `$TMUX` du vrai serveur → toujours `env -u TMUX TMUX_TMPDIR=<tmp> ...`. Avant : `tm.avant-fixe`.
- **Échap dans le menu** = fermer le menu (comme `q`) → en popup (`Ctrl+b m`) on retombe sur l'onglet actif ; s'il y a un numéro en cours de saisie, Échap l'efface d'abord. Dans les sous-menus (fermer, réglages) Échap = retour au menu.
- **Nom de session Claude** : sans `--name`, Claude s'invente un nom « <session tmux>-<2 hex> » (ex. `idees-6b`, `nameSource: derived` dans `~/.claude/sessions/<pid>.json`) et ignore le nom passé à `--remote-control`. `lancer_claude` passe maintenant `--name "<fenêtre> (JJ/MM HHhMM)"` (nameSource `user`, vérifié) en plus de `--remote-control`, même quand Remote est coupé. Avant : `tm.avant-nom`.
- **Barre cliquable (v5)** : à droite `⚠ N en attente` (clic = va à la 1re fenêtre qui attend, `@appr_cible`) · `Remote ● oui/○ non/◐ choix` (clic = change le mode) · heure (`@heure`, fuseau FUSEAU) · `+ fenêtre` · `+ session` · `☰ Menu` (clics = popup `tm` avec `TM_AUTO=w|n|""`). Zones `range=user|…` → `MouseDown1Status` → `tm --clic <zone> <client>` (`clic_barre`).
  `TM_CUR=session|index` est passé au popup : tmux ne sait pas quel client a cliqué (sinon la session courante serait fausse).
- **Menu cliquable** : souris SGR activée seulement pendant l'attente d'une touche (`lire_touche` → `MOUSE:b;x;yM`, `souris_vers_touche`). Clic sur une ligne = viser, 2e clic = ouvrir ; clic sur un bouton du panneau = sa touche (`BTNROW`/`ROWLN` remplis par `draw` grâce au compteur `LN` dans `lg`) ; molette = ↑↓. Testé en popup avec la souris tmux (`mouse on`). Avant : `tm.avant-clic`.
- **Après Ctrl+b** : `#{client_prefix}` affiche `^B` à gauche, `[1]…[0]` sur les onglets et `[c] [C] [I] [m]` sur les boutons. Raccourcis posés par `barre_appliquer` (restaurés par `barre_retirer`) : `c` nouvelle fenêtre, `C` nouvelle session, `I` infos, `X` fermer (+ `m` menu du bloc `~/.tmux.conf`).
  **Piège** : `display-popup` n'expanse PAS les formats (ni la commande ni `-e`) → les raccourcis passent par `run-shell -b "tm --clic <zone> #{client_name}"` (run-shell expanse), puis `clic_barre`. `TM_AUTO=w|n|i|f` lance l'action dans le popup.
- **Barre à droite (large écran ≥ 150 col)** : charge `CPU <load> · RAM <%>` (`@charge`, jaune ≥ 75 %, rouge ≥ 90 %) + bouton `Infos`. Avant : `tm.avant-prefixe`.
- **Barre adaptative** (`barre_maj` → `barre_formats 1|2`) : largeurs estimées dans le PIRE cas (touches `[x]` visibles après Ctrl+b) pour que rien ne se cache. 1) tout tient sur 1 ligne avec noms entiers ; 2) sinon noms raccourcis jusqu'à 14 car. (`court` garde le suffixe `-N` : `deltaclo…-1`) ; 3) sinon **2 lignes** (ligne 1 = onglets, noms raccourcis jusqu'à 6 car. si besoin ; ligne 2 = indicateurs/boutons alignés à droite).
  Largeur = plus petit client attaché ; constantes : droite ≈ 82 col (+22 charge si ≥ 150 col, +18 compteur ⚠). Changer de mode redimensionne les panneaux une fois. Avant : `tm.avant-2lignes`.
- **Barre v6 (remplace « Barre adaptative »)** : TOUJOURS 2 lignes (`status 2`), hauteur fixe — changer la hauteur à chaque Ctrl+b redimensionnerait les panneaux et Claude se redessinerait mal (texte brouillé constaté). Ligne 1 = onglets + indicateurs/boutons à droite ; ligne 2 = contexte (dossier `~`, branche git via `#(git …)`) et, **après Ctrl+b**, `#{@hints_l}` / `#{@hints_r}` : les touches `[1]…[0]` centrées sous chaque onglet et `[c] [C] [I] [m]` sous chaque bouton (largeurs calculées par `barre_maj`, cellules de droite 11+1+11+1+7+1+8+1).
  Place manquante : on raccourcit d'abord les NOMS (`court`, jusqu'à 8 car.), puis on retire la charge, puis Remote + heure (`barre_formats 0|1|2`), en dernier recours noms à 4 car. Avant : `tm.avant-aligne`.
- **Barre mobile (v7)** : tmux choisit PAR CLIENT (`#{e|<:#{client_width},thr}`) entre la présentation bureau (`@barre` + droite) et la présentation étroite (`@barre_c`, ligne 2 = boutons courts `R● + fen + ses Infos ☰ Menu`, après Ctrl+b = rappel `[1-9]onglet [c] [C] [I] [m]`). Étroit : si tous les noms tiennent (≥ 6 car.) ils sont tous affichés, sinon numéro + point partout et nom seulement sur l'onglet actif.
  `thr` = 80, ou la largeur nécessaire (`calcul_layout` → `need`) quand même des noms de 5 car. ne tiennent pas à côté des boutons (ex. 113 col pour 5 onglets). Un téléphone et un PC attachés en même temps ont chacun leur présentation. Avant : `tm.avant-mobile`.
  **Piège banc de test** : deux veilles en même temps (une ancienne, sans pidfile) se battent sur les formats → tuer les veilles du banc par `HOME=` dans `/proc/<pid>/environ` avant de relancer.
- **Barre mobile v8 (remplace v7)** : minimal. Ligne 1 = onglets (numéro + point ; nom si ça tient, sinon seulement l'actif). Ligne 2 = dossier (`#{=/-26/…:…}`) + branche à gauche, `+` et `☰` à droite. `+` (zone `plus`) pose `@plus` (epoch) → la ligne 2 montre `+ fenêtre` `+ session` et `✕` (zone `plusx`) ; se referme seul après 12 s (`barre_indic`) ou dès qu'on choisit. Plus de Remote/Infos/heure/⚠ sur mobile (l'onglet rouge suffit). Après Ctrl+b : `Ctrl+b ▸ [1-9]onglet [c]fen [C]ses [m]menu`. Avant : `tm.avant-mobile2`.
- **Mobile v9** : `+` / `✕` et `☰` sont à DROITE DE LA LIGNE 1 (avec les onglets ; place réservée : `cwn - 12`), la ligne 2 ne garde que dossier + branche (ou le choix `+ fenêtre / + session` après un appui sur `+`). Avant : `tm.avant-mobile3`.
- **Menu étroit (< 76 colonnes, téléphone)** : `draw_etroit` (liste `N ├ nom ●`, boutons sur 2 colonnes, bandeau d'approbations court, panneau Fermer à 2 colonnes) ; sélecteur de projet, Réglages et aide-mémoire ont aussi une variante liste. Largeur lue par `stty size` à chaque dessin (rotation du téléphone OK). Souris : `BTN_X0` / `BTN_C1` / nombre de cellules de la ligne (`BTNROW`) → n colonnes de boutons. Avant : `tm.avant-etroit`.
  Échap dans le menu principal = quitter le menu (attention dans les tests : un Échap de trop ferme `tm`).
- **Auto-rechargement du menu** : sur chaque tick (3 s) le menu compare le `mtime` de `$SCRIPT` ; s'il change, `exec "$SCRIPT"` (même pid, l'écran se redessine avec le nouveau code). Avant, un menu laissé ouvert gardait l'ancien code (cause du « menu encore mal affiché » sur mobile : un popup ouvert avant la mise à jour). Seuls les menus lancés APRÈS cette version se rechargent. Avant : `tm.avant-reload`.
- **Fermer au toucher** : `confirmer` est maintenant une boîte plein écran avec boutons cliquables `[ o ] Oui` / `[ n ] Non` (souris SGR activée pendant l'attente, question repliée avec `fold` ; ligne des boutons = nb de lignes + 3). Avant, il fallait taper `o` (impossible sans clavier). Bouton `✕ Fermer` dans la barre (zone `fermer` → popup `TM_AUTO=f`) et dans le choix du `+` sur mobile ; largeur droite desktop = 52. Avant : `tm.avant-fermer`.
- **Dialogues (`dialogue`)** : boîte de choix plein écran (carte arrondie centrée, largeur ≤ 64, lignes cliquables : un appui = choix ; clavier : flèches + Entrée, touche-raccourci, numéros à 1-2 chiffres). Données dans `CH_K/CH_L/CH_D/CH_C/CH_DEF`, résultat `REPONSE` (code 1 = annulé). Utilisée par : sélecteur de projet (`n`), reprise de conversation (`choisir_reprise`), question Remote (`lancer_claude`, mode `demander`), Réglages (`o`). Même rendu bureau et mobile. Avant : `tm.avant-dialogue`.
- **Fermeture « sans sauver » propre** : `quitter_claudes` envoie Échap puis `/exit` à chaque Claude (0,3 s entre les deux : Échap + caractère serait lu comme Alt+touche), attend ≤ 10 s qu'ils sortent, puis tue la fenêtre/session. Sans ça, le `kill-window` coupait Claude brutalement et la session restait « fantôme » dans claude.ai (la fenêtre disparaissait ici mais pas côté Remote). Utilisé par fenêtre, session et « Tout fermer » (maintenant avec `confirmer` cliquable au lieu de taper OUI). Avant : `tm.avant-quitter`.
- **Quotas dans la barre (mobile)** : ligne 2 à droite = `C▰▱▱▱12% S▰▱▱▱32% R●` (C = contexte de la fenêtre, S = session 5 h, R = Remote de la fenêtre active via `bridgeSessionId` de `~/.claude/sessions/<pid>.json`), heure tout à droite de la ligne 1 après `☰`. Clic sur C/S = écran « Utilisation » (`ecran_usage`, `TM_AUTO=u`, `p` = fiche détaillée + utilisation globale).
  Les % de forfait viennent d'une `statusLine` ajoutée dans `~/.claude/settings.json` → `~/.config/tm/statusline.sh` écrit `~/.config/tm/quota.json` (rate_limits). Mise à jour quand un Claude répond. Fenêtre de contexte = 1 M si modèle `1m` ou `claude-*-5-*`, sinon 200 k. Sauvegardes : `tm.avant-infohaut`, `tm.avant-ctxbarre`, `tm.avant-quota`, `tm.avant-compact`.
- **Installer les quotas sur un autre poste** : copier `statusline.sh` vers `~/.config/tm/statusline.sh` (`chmod +x`) et ajouter dans `~/.claude/settings.json` : `"statusLine": {"type": "command", "command": "/root/.config/tm/statusline.sh"}` (adapter le chemin). `settings.json` n'est pas versionné (permissions locales).
- **i18n (FR/EN)** : `LANGUE=fr|en` dans `~/.config/tm/config` (défaut : locale `fr*` → fr, sinon en) ; réglage dans le menu `o` → « Langue / Language » (`action_langue`). Toutes les chaînes affichées passent par `t '<texte français>' [args]` (`{1}` `{2}`… = arguments) ; la table anglaise est le tableau `EN` en tête de `tm` (clé = texte français exact, sinon le français s'affiche). Les états internes (`travaille`/`attente`/`approbation`, `toujours`/`jamais`/`demander`, `oui`/`non`) restent en français dans le code et sont traduits à l'affichage seulement. Barre tmux : `L_fen`, `L_sess`… dans `barre_formats` (EN complété d'espaces pour garder les mêmes largeurs) ; `BAR_MODE` contient `LANGUE` pour reconstruire la barre au changement. Nouvelle chaîne = l'entourer de `$(t '…')` ET ajouter sa ligne dans `EN`. Avant : `tm.avant-i18n`.
- **README** : `README.md` = anglais (page GitHub par défaut), `README.fr.md` = français ; captures dans `docs/img/` (EN) et `docs/img/fr/`, générées sur le banc isolé (faux claude) avec `LANGUE=en|fr`.
- **Fermeture en arrière-plan** : choisir une fermeture (fenêtre/session, avec ou sans sauvegarde) lance `tm --fermer-tache <mode> <fermer> <S|W> <session> <index> <fenêtre>` détaché (`setsid nohup`, fonctions `lancer_fermeture` / `fermer_tache`). Le menu se ferme tout de suite ; la consigne est tapée dans la fenêtre elle-même (visible, on peut travailler ailleurs) ; à la fin la fenêtre/session est tuée même si on n'y est plus. Succès/échec = message tmux sur tous les clients + `~/.config/tm/fermeture.log`. Option tmux `@ferme` sur la fenêtre = fermeture en cours (évite le double lancement). Plus d'Échap qui annule en cours de route. Dialogue Fermer : libellés « Fermer fenêtre/session : … » en rouge (`CH_LC`, titre `CH_TC`). Avant : `tm.avant-fermebg`.
- **Épingler dans la barre** : espace dans le menu sur une fenêtre = option tmux de fenêtre `@epingle` (sur une session = toutes ses fenêtres). S'il y a au moins une fenêtre épinglée, la barre (et `Ctrl+b 1-9`, numérotés dans la barre) ne montre QUE les épinglées + celles qui demandent une approbation ; aucune épinglée = toutes. Menu : `★` après le n° de la fenêtre, `•` devant chaque session. `PINNED[session:index]` rempli par `charger`. Les épingles disparaissent avec la fenêtre. Avant : `tm.avant-epingle`.
