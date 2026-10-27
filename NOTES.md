# NOTES — tm-menu (reprise)

Mis à jour : 2026-10-27. Détail complet des fonctions : `CLAUDE.md` (historique v1 → barre mobile v9, menu étroit, auto-rechargement).

## Fait
- Script bash unique `tm` : menu en arbre (sessions/fenêtres), création/fermeture propre (notes + commit/push via Claude), rouvrir, renommer, fiche infos, approbations (détection, popup, répondre a/d), veille en arrière-plan.
- Barre d'état tmux cliquable 2 lignes fixes (desktop) + présentation mobile par client (v8/v9), menu cliquable (souris SGR), menu étroit < 76 col (`draw_etroit`).
- Auto-rechargement du menu quand `/usr/local/bin/tm` change (dernier commit `5ed8fa9`, git propre, aligné sur origin/main).

## Reste à faire / à valider
- Tester sur le vrai système avec le vrai Claude : détection d'état (`claude|node|version`, « esc to interrupt »), détection d'approbation, fermeture propre, `--remote-control` + `--name`.
- Tester sur téléphone : menu étroit, barre mobile v9, rotation.
- Seuls les menus lancés APRÈS `5ed8fa9` se rechargent seuls ; les anciens popups gardent l'ancien code.
- Limite connue : séparateur de groupes absent en mode défilement.
- Idées (ne PAS faire sans demander) : reprendre conversation (`--continue/--resume`) à la création de fenêtre.

## Décisions
- Source de vérité = `/usr/local/bin/tm` ; copie versionnée ici (`cp /usr/local/bin/tm ~/projets/tm-menu/tm`). Sauvegarde avant toute modif : `cp /usr/local/bin/tm /usr/local/bin/tm.bak` (+ `tm.avant-<sujet>`).
- Barre toujours 2 lignes (changer la hauteur brouille les panneaux Claude).
- Pas de création multiple de sessions/fenêtres. Raccourci `Ctrl+b m` via touche `t`.

## Fichiers
- `tm` (script), `CLAUDE.md` (spec + historique), `README.md`, `tm.bak-13h50` (vieille sauvegarde), `NOTES.md` (ce fichier).
- Config runtime : `~/.config/tm/{config,sessions,barre.sauv,veille.pid}`.

## Points d'attention
- Banc de test : jamais le vrai `HOME` ; lancer `env -u TMUX TMUX_TMPDIR=<tmp> …` (sinon hérite du vrai serveur). Tuer les veilles du banc avant relance.
- Après modif de `tm` : relancer la veille (`kill $(cat ~/.config/tm/veille.pid)` puis `tm --veille`). Jamais `pkill -f "tm --veille"`.
- Deux Claude sur la même conversation = Remote Control débranché (garde `claude_ouvert_dans`).
- `display-popup` n'expanse pas les formats → passer par `run-shell -b "tm --clic …"`.
