# tm — le menu tmux pour tes sessions Claude Code

Un seul fichier bash. Une session tmux = un projet, une fenêtre = une conversation Claude.
`tm` te montre tout d'un coup d'œil, te laisse sauter d'une conversation à l'autre, ferme proprement
(notes + commit/push) et te prévient quand un Claude attend ta réponse. Pensé clavier **et** toucher (téléphone).

![Menu principal](docs/img/desktop-menu.png)

## Ce que ça fait

- **Tableau en arbre** des sessions et fenêtres : état (ici / attachée / détachée), activité, et ce que fait Claude
  (travaille, attend, **approbation demandée**).
- **Création rapide** : `n` nouvelle session (choix du projet, reprise de conversation), `w` nouvelle fenêtre.
  Chaque fenêtre lance `claude --remote-control` avec un nom daté.
- **Fermeture propre** : `tm` demande à Claude d'écrire ses notes, vérifie, fait le commit/push, puis ferme.
- **Alertes d'approbation** : si un Claude que tu ne regardes pas demande une permission, un popup apparaît.
  Tu approuves (`a`) ou refuses (`d`) sans quitter ce que tu fais.
- **Barre d'onglets** cliquable : `Ctrl+b 1-9/0` saute à la fenêtre n° N, toutes sessions confondues.
- **Quotas en direct** : contexte de la fenêtre, session de 5 h, Remote Control actif ou non.

![Popup d'approbation](docs/img/desktop-approbation.png)

## Sur téléphone

La barre s'adapte à l'écran étroit : onglets, dossier et branche git, puis à droite l'état de la fenêtre active.

| Barre | Après `Ctrl+b` | Menu |
|---|---|---|
| ![Barre mobile](docs/img/mobile-barre.png) | ![Raccourcis](docs/img/mobile-ctrlb.png) | ![Menu étroit](docs/img/mobile-menu.png) |

`C` = contexte de la fenêtre, `S` = session de 5 h, `R●` = Remote Control actif. Un appui ouvre l'écran **Utilisation** :

![Écran Utilisation](docs/img/mobile-usage.png)

## Installation

```bash
sudo cp tm /usr/local/bin/tm && sudo chmod +x /usr/local/bin/tm
tm        # 1er lancement : demande où sont tes projets, installe Ctrl+b m
```

Requis : `tmux` ≥ 3.2, `bash` ≥ 5, `claude` dans le PATH. `python3` est conseillé (fiche `i`, barres de contexte).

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
| `o` | réglages (Remote Control, barre, alertes) |
| `h` | aide · `q` ou Échap quitter |

Config : `~/.config/tm/config`. Détails techniques et historique des choix : [`CLAUDE.md`](CLAUDE.md).
