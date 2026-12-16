# Travailler à deux sur ce dépôt

L'historique Git est noté (nombre et contenu des commits, messages, répartition du travail) : chacun commite **avec son propre compte**.

## Workflow

1. Suivre [docs/PROCEDURE.md](docs/PROCEDURE.md) ; chacun fait toute son infra, les issues servent de suivi commun.
2. Créer une branche depuis `main` : `git switch -c feat/<sujet>` (ex. `feat/security-groups`, `fix/destroy-order`).
3. Commits petits et fréquents, messages clairs au présent :
   - `feat: ajoute la création du routeur vers iwan`
   - `fix: corrige l'ordre de suppression des ports`
   - `docs: décrit l'accès SSH par rebond`
4. `shellcheck *.sh lib/*.sh config/*.sh` avant de pousser.
5. Ouvrir une Pull Request avec `Closes #N`, l'autre relit puis merge.

## Règles

- **Ne jamais committer** le fichier `openrc` ni de clé **privée** (seules les clés publiques vont dans `config/variables.sh`).
- Pas de valeur en dur dans les scripts : tout passe par `config/variables.sh`.
- **Scripts en anglais** (fichiers, variables, fonctions, messages, commentaires), **fonctions au nom explicite** (`create_router`, `attach_floating_ip`…).
- **Pas de commentaire inutile** qui répète le code ; un commentaire n'explique que le *pourquoi*.
- **Ne pas toucher à la config SSH de l'utilisateur** (`~/.ssh/config`, clés de `~/.ssh`, agent) : clés du TP dans `~/tp-cloud-keys/`, options passées à `ssh` en ligne de commande.
- Indentation 4 espaces, variables entre guillemets (`"$var"`), `set -euo pipefail` en tête des scripts.
