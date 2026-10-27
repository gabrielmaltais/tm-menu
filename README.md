# tm — menu tmux pour sessions Claude Code

Un seul fichier bash (`tm`) : tableau en arbre des sessions/fenêtres tmux, création/fermeture propre
(notes + commit/push), reprise de conversation, fiche de détails, barre d'onglets, alertes d'approbation.

## Installation
```bash
sudo cp tm /usr/local/bin/tm && sudo chmod +x /usr/local/bin/tm
tm        # 1er lancement : demande où sont les projets, installe Ctrl+b m
```
Requis : `tmux` ≥ 3.2, `bash` ≥ 5 ; `python3` (optionnel, pour la fiche `i`) ; `claude` dans le PATH.

## Utilisation
`Ctrl+b m` ouvre le menu. `n` nouvelle session, `w` nouvelle fenêtre, `f` fermer, `e` renommer, `i` fiche,
`o` réglages (Remote Control, barre d'onglets, alertes), `h` aide, Échap/`q` fermer.
`Ctrl+b 1-9/0` saute à la fenêtre n° N (toutes sessions confondues). Après `Ctrl+b`, la barre affiche entre crochets
la touche de chaque raccourci : `[m]` menu, `[c]` nouvelle fenêtre, `[C]` nouvelle session, `[I]` infos, `X` fermer.
La barre est aussi cliquable (onglets, boutons, indicateur Remote, compteur d'approbations).

Config : `~/.config/tm/config`. Détails techniques : voir `CLAUDE.md`.
