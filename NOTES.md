# NOTES — tm-menu (reprise)

Mis à jour : 2026-10-27, fin de journée. Détail complet des fonctions et pièges : `CLAUDE.md`. Dernier commit poussé : `ec4e247` (avant cette note).

## Fait aujourd'hui
- Script bash unique `tm` (`/usr/local/bin/tm`, copie versionnée ici) : menu en arbre sessions/fenêtres, reprise de conversation, fiche `i`, approbations (colonne, popup, réponse a/d), veille en arrière-plan.
- Barre d'état tmux cliquable, 2 lignes fixes : bureau (onglets + indicateurs/boutons) et présentation mobile (onglets, `+`, `☰`, dossier/branche), choisie par client selon la largeur. `Ctrl+b` affiche les touches alignées sous les onglets/boutons.
- Menu étroit (< 76 col) et dialogues de choix plein écran cliquables (projet, reprise, Remote, réglages, confirmation Oui/Non).
- Fermeture : propre (notes + commit/push) ou sans sauver (Échap + `/exit` à Claude avant de tuer : évite les sessions Remote fantômes dans claude.ai).
- Nom de session Claude imposé avec `--name "<fenêtre> (JJ/MM HHhMM)"`.
- Dépôt GitHub privé : https://github.com/gabrielmaltais/tm-menu (branche `main`).

## Reste à faire / à valider
- Tout est testé sur banc isolé avec un faux Claude : **valider avec le vrai Claude** (détection état « esc to interrupt », approbation « 1. Yes / N. No », fermeture propre, `--name` + `--remote-control`).
- Valider sur téléphone : menu étroit, barre mobile, dialogues au toucher, bouton `✕ Fermer`.
- Fermeture d'une fenêtre « fantôme » : Gabriel a signalé une fenêtre qu'il croyait fermée ; cause probable = session Remote restée côté claude.ai (corrigé par `/exit`) — à confirmer, sinon demander une capture.
- Un ancien menu `tm` lancé à 15:29 sur `/dev/tty1` garde l'ancien code (pas d'auto-rechargement) : le quitter (`q`) et relancer.
- Limite connue : séparateur de groupes absent en mode défilement du menu large.
- Idée non faite : rendre `Z` « Tout fermer » aussi clair sur mobile (bouton) ; réglage pour revenir à une barre 1 ligne.

## Décisions
- Source de vérité = `/usr/local/bin/tm` ; copier avec `cp /usr/local/bin/tm ~/projets/tm-menu/tm`. Sauvegarde avant modification : `cp /usr/local/bin/tm /usr/local/bin/tm.avant-<sujet>`.
- Barre toujours 2 lignes (changer la hauteur redimensionne les panneaux et Claude se redessine mal).
- Pas de création multiple de sessions/fenêtres.

## Points d'attention
- Banc de test : jamais le vrai `HOME` ; toujours `env -u TMUX TMUX_TMPDIR=<tmp> …` ; tuer les veilles du banc par `HOME=` avant relance ; jamais `pkill -f "tm --veille"`.
- Après modification de `tm` : relancer la veille (`kill $(cat ~/.config/tm/veille.pid)` puis `setsid nohup tm --veille &`).
- Deux Claude sur la même conversation = Remote Control débranché (garde `claude_ouvert_dans`).
- `display-popup` n'expanse pas les formats : passer par `run-shell -b "tm --clic …"`.
- `git add -A` a déjà ajouté un dépôt imbriqué `.claude/worktrees` : utiliser `git add <fichiers>`.
