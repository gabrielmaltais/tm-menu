# NOTES — tm-menu (reprise)

Mis à jour : 2026-10-27, fin de session. Détail des fonctions et pièges : `CLAUDE.md`. Source de vérité = `/usr/local/bin/tm` (copie : `cp /usr/local/bin/tm ~/projets/tm-menu/tm`).

## Fait
- Barre bureau et mobile : heure tout à droite ligne 1, barres Ctx / Sess / Sem + `R●` ligne 2, clic = écran « Utilisation ». Quotas via `statusLine` (`statusline.sh` → `~/.config/tm/quota.json`).
- Fermer : dialogue `dialogue_fermer` (fenêtre 1-3, session 4-5, `g`, `Z`), `✕` rouge sur mobile.
- i18n FR/EN (`LANGUE`, menu `o` → Langue), README.md (EN, défaut) + README.fr.md, captures `docs/img/` et `docs/img/fr/`.
- Corrections : conversation vide → `C 0%` ; fenêtre 5 h absente de `quota.json` → `S 0%`.
- Barre sur 3 lignes (mobile) : cause probable = `▰▱` affichés sur 2 colonnes → débordement de la ligne 2. `mini_barre` utilise maintenant `━` / `─`.

## Reste à faire
- Vérifier sur le téléphone que la 3e ligne ne revient plus (sinon autre cause : chercher).
- Refaire les captures du README (elles montrent encore `▰▱`).
- Écran Utilisation : affiche « Réinitialisation dans 0 h 00 min » si 5 h absente (cosmétique).
- Valider avec le vrai Claude : états travaille/approbation, fermeture propre, `--remote-control`.

## Décisions
- Codes internes (travaille, toujours, oui…) restent en français, traduits à l'affichage seulement. Commentaires et CLAUDE.md restent en français.
- Pas de clic pour basculer Remote ; juste l'indicateur R●/R○.

## Points d'attention
- Après toute modif de `tm` : `kill $(cat ~/.config/tm/veille.pid)`, `sleep 3`, `tm --demarrer`.
- Banc de test : jamais le vrai HOME ; `env -u TMUX` ; sockets courts (`TMUX_TMPDIR=/tmp/tmb`).
- Jamais `pkill -f "tmux -L outer"` ni `pkill -f "tm --veille"`.
- `settings.json` (statusLine) non versionné ; sauvegarde `settings.json.avant-tm`.
