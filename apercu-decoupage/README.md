# Aperçu : découpage de `lib/functions.sh` en fichiers thématiques

Ce dossier montre **ce que donnera ton dépôt GitLab** après le découpage. Rien n'est appliqué chez toi tant que tu ne lances pas les commandes plus bas.
Testé : Shellcheck ne signale rien, et `deploy.sh` / `destroy.sh` tournent de bout en bout (avec un faux client OpenStack).

## Arborescence

```
.
├── .gitlab-ci.yml        inchangé (il vérifie déjà lib/*.sh)
├── deploy.sh             charge common, network, cloud_init, servers
├── destroy.sh            charge seulement common et cleanup
├── config/
│   └── variables.sh      mêmes variables, regroupées par thème
└── lib/
    ├── common.sh         logs, vérifications, noms des ressources, recherches   (73 lignes)
    ├── network.sh        réseau, sous-réseau, routeur, groupes de sécurité     (98 lignes)
    ├── cloud_init.sh     génération du user-data (identique à ton fichier)      (60 lignes)
    ├── servers.sh        ports, VMs, IP flottantes, récapitulatif               (76 lignes)
    └── cleanup.sh        suppressions pour destroy.sh                           (57 lignes)
```

`lib/functions.sh` (360 lignes) disparaît. **Aucune fonction n'est modifiée**, elles sont seulement déplacées : les 35 fonctions sont toutes là.

Pourquoi les fonctions de nommage (`build_port_name`, `build_security_group_name`, `build_floating_ip_description`, `find_floating_ip_address`) sont dans `common.sh` : `deploy.sh` **et** `destroy.sh` en ont besoin. Comme ça, `destroy.sh` n'a pas à charger le code de création.

## Appliquer chez toi

Ces commandes copient les fichiers depuis ce dépôt GitHub (pas de long collage dans le terminal). **Tes propres clés SSH sont conservées.**

```bash
cd ~
git clone https://github.com/BaptisteMonteil/sae5.02-piloter-un-projet-informatique.git notes-tp 2>/dev/null || git -C notes-tp pull
cd ~/monteil-langard_tp-devops
git switch monteil
git status
```
`git status` doit dire « working tree clean ». Sinon, commite d'abord ton travail en cours.

### Commit 1 : variables regroupées par thème
```bash
grep '_SSH_PUBLIC_KEY=' config/variables.sh > /tmp/my-ssh-keys
grep -v '_SSH_PUBLIC_KEY=' ~/notes-tp/apercu-decoupage/config/variables.sh > config/variables.sh
cat /tmp/my-ssh-keys >> config/variables.sh
git diff --stat
tail -4 config/variables.sh
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
```
**Validation :** `tail` affiche une ligne vide puis **tes** 3 clés ; Shellcheck muet.
```bash
git add config/variables.sh
git commit -m "refactor(config): group variables by topic"
```

### Commit 2 : découpage des fonctions
```bash
cp ~/notes-tp/apercu-decoupage/deploy.sh ~/notes-tp/apercu-decoupage/destroy.sh .
cp ~/notes-tp/apercu-decoupage/lib/*.sh lib/
git rm -q lib/functions.sh
ls lib
wc -l lib/*.sh
grep -c "^[a-z_]*() {" lib/*.sh
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
```
**Validation :** `ls lib` affiche `cleanup.sh cloud_init.sh common.sh network.sh servers.sh` ; les fonctions par fichier sont 6, 4, 12, 8, 5 (35 au total) ; Shellcheck muet.

**Test réel** (avec l'openrc chargé) : le déploiement doit tout retrouver (« already exists ») ou tout créer, puis la suppression doit tout enlever.
```bash
source ~/openstack/<ton-fichier-openrc>.sh
./deploy.sh test-monteil
./destroy.sh test-monteil
```

```bash
git add deploy.sh destroy.sh lib
git commit -m "refactor(lib): split functions into thematic library files"
git push
```

### Fusion dans `main`
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```
Puis sur GitLab, **Build > Pipelines** : le job `shellcheck` doit être vert.
