# tm — le menu tmux pour tes sessions Claude Code

[English](README.md) · **Français**

Un seul fichier bash. Une session tmux = un projet, une fenêtre = une conversation Claude.
`tm` te montre tout d'un coup d'œil, te laisse sauter d'une conversation à l'autre, ferme proprement
(notes + commit/push) et te prévient quand un Claude attend ta réponse. Pensé clavier **et** toucher (téléphone).

![Menu principal](docs/img/fr/desktop-menu.png)

## Ce que ça fait

- **Tableau en arbre** des sessions et fenêtres : état (ici / attachée / détachée), activité, et ce que fait Claude
  (travaille, attend, **approbation demandée**).
- **Création rapide** : `n` nouvelle session (choix du projet, reprise de conversation), `w` nouvelle fenêtre.
  Chaque fenêtre lance `claude --remote-control` avec un nom daté.
- **Fermeture propre** : `tm` demande à Claude d'écrire ses notes, vérifie, fait le commit/push, puis ferme.
- **Alertes d'approbation** : si un Claude que tu ne regardes pas demande une permission, un popup apparaît.
  Tu approuves (`a`) ou refuses (`d`) sans quitter ce que tu fais.
- **Barre d'onglets** cliquable : `Ctrl+b 1-9/0` saute à la fenêtre n° N, toutes sessions confondues.
- **Quotas en direct** : contexte de la fenêtre, session de 5 h, limite hebdomadaire, et Remote Control actif ou non.
- **Français et anglais** : changement depuis le menu (`o` → Langue).

![Popup d'approbation](docs/img/fr/desktop-approbation.png)

## La barre

Onglets et boutons sur la ligne 1, avec l'heure tout à droite. La ligne 2 montre le dossier, la branche git et,
à droite, trois barres de progression (contexte de la fenêtre active, session de 5 h, limite hebdomadaire)
et l'état Remote Control de la fenêtre active. Après `Ctrl+b`, la ligne 2 affiche la touche sous chaque onglet et bouton.

![Barre](docs/img/fr/desktop-bar.png)
![Barre après Ctrl+b](docs/img/fr/desktop-ctrlb.png)

## Sur téléphone

La barre s'adapte à l'écran étroit : onglets, dossier et branche git, puis l'état de la fenêtre active à droite.

| Barre | Après `Ctrl+b` | Menu |
|---|---|---|
| ![Barre mobile](docs/img/fr/mobile-barre.png) | ![Raccourcis](docs/img/fr/mobile-ctrlb.png) | ![Menu étroit](docs/img/fr/mobile-menu.png) |

`C` = contexte de la fenêtre, `S` = session de 5 h, `R●` = Remote Control actif. Un appui ouvre l'écran **Utilisation**.
Le `✕` rouge ferme ; `+` ajoute une fenêtre ou une session ; `☰` ouvre le menu.

| Utilisation | Fermer | Réglages |
|---|---|---|
| ![Écran Utilisation](docs/img/fr/mobile-usage.png) | ![Menu Fermer](docs/img/fr/mobile-fermer.png) | ![Réglages](docs/img/fr/mobile-reglages.png) |

## Installation

```bash
sudo cp tm /usr/local/bin/tm && sudo chmod +x /usr/local/bin/tm
tm        # 1er lancement : demande où sont tes projets, installe Ctrl+b m
```

Requis : `tmux` ≥ 3.2, `bash` ≥ 5, `claude` dans le PATH. `python3` est conseillé (fiche `i`, barres de contexte).

La langue suit ta locale (`fr*` → français, sinon anglais). Change-la avec `o` → *Langue*,
ou mets `LANGUE=fr` / `LANGUE=en` dans `~/.config/tm/config`.

### Quotas de la barre (facultatif)

Les pourcentages de forfait (session 5 h, limite hebdomadaire) viennent de la barre d'état de Claude Code :

```bash
mkdir -p ~/.config/tm && cp statusline.sh ~/.config/tm/ && chmod +x ~/.config/tm/statusline.sh
```

Puis dans `~/.claude/settings.json` :

```json
"statusLine": { "type": "command", "command": "/chemin/vers/.config/tm/statusline.sh" }
```

Le script n'affiche rien dans Claude et n'envoie rien au modèle : il recopie les quotas dans `~/.config/tm/quota.json`.
Les chiffres se mettent à jour quand un Claude répond.

## Touches

| Touche | Action |
|---|---|
| `Ctrl+b m` | ouvre le menu (popup) |
| `↵` ou n° | rejoindre une fenêtre |
| `n` / `w` | nouvelle session / nouvelle fenêtre |
| `f` | fermer (fenêtre, session, tout) |
| `e` | renommer |
| `i` | fiche détaillée de la conversation |
| `o` | réglages (Remote Control, barre, alertes, langue) |
| `h` | aide · `q` ou Échap quitter |

Config : `~/.config/tm/config`. Détails techniques et historique des choix : [`CLAUDE.md`](CLAUDE.md).
