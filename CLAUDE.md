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
