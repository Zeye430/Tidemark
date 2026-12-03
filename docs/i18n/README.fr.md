# Tidemark

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · **Français** · [Deutsch](README.de.md) · [Português](README.pt.md) · [Русский](README.ru.md)

> Ceci est une traduction du [README](../../README.md) anglais. En cas de différence, la version anglaise fait foi.

Tidemark est une app de la barre des menus macOS qui montre combien vous utilisez vos assistants de programmation IA : jetons et coût estimé, ce qu’il vous reste sur votre forfait, et quelles sessions sont en cours, attendent votre approbation ou sont terminées. Elle fonctionne avec **Claude Code**, **Codex** et **Antigravity**, et lit tout depuis des fichiers et outils déjà présents sur votre Mac.

<p align="center">
  <img src="../screenshots/fr-light.png" width="360" alt="Tidemark en mode clair, vue du jour">
  &nbsp;
  <img src="../screenshots/fr-dark.png" width="360" alt="Tidemark en mode sombre, vue sur 7 jours">
</p>

## Fonctionnalités

- **Consommation de jetons.** Aujourd’hui, les 7 ou les 30 derniers jours, répartie entre entrée, sortie, écriture et lecture du cache, avec un coût estimé au tarif public des API. *Aujourd’hui* montre la part de chaque outil ; *7 j* et *30 j* affichent un graphique quotidien empilé par outil.
- **Limites du forfait.** Les fenêtres de 5 heures et hebdomadaire de Claude Code, Codex et Antigravity : pourcentage restant et délai avant réinitialisation. Une fenêtre passe à l’orange sous 20 %.
- **Sessions.** Les sessions parallèles de Claude Code et Codex, celles qui attendent votre approbation ou ont échoué en premier, avec les jetons utilisés aujourd’hui par chaque session. Cliquez sur une session Codex pour l’ouvrir, ou sur une session Claude Code pour copier sa commande `claude --resume`.
- **Son et notifications.** Un son à la fin d’une réponse (Verre, Ping, Pop, Héros ou Sous-marin, ou aucun) et des notifications macOS facultatives.
- **Mode clair et sombre**, selon le système ou fixe.
- **Dix langues :** English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский.
- **100 % local.** Tidemark n’a pas de serveur et n’envoie rien nulle part.

## Configuration requise

- macOS 14 Sonoma ou ultérieur, Apple silicon ou Intel
- Command Line Tools de Xcode avec Swift 5.10 ou ultérieur (`xcode-select --install`). Xcode complet n’est pas nécessaire.
- Au moins un des outils suivants : Claude Code, Codex ou Antigravity

## Installation

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

Le script compile l’app depuis les sources, la copie dans `/Applications` (ou `~/Applications` si ce dossier n’est pas accessible en écriture), connecte les hooks de Claude Code et de Codex, puis ouvre Tidemark. Cherchez l’icône de vagues dans la barre des menus.

Options :

| Option | Effet |
| --- | --- |
| `--dest DIR` | Installer ailleurs que dans `/Applications` |
| `--no-hooks` | Ne pas modifier les réglages de Claude Code et de Codex. La consommation de jetons et Antigravity fonctionnent toujours ; les sessions et la limite transmise par la ligne d’état de Claude, non. |

Pour mettre à jour, faites `git pull` puis relancez `./scripts/install.sh`.

### Après l’installation

1. **Redémarrez Claude Code et Codex** pour qu’ils chargent les hooks. Dans Codex, ouvrez `/hooks` et faites confiance aux handlers de Tidemark quand c’est demandé.
2. **Activez les notifications** (facultatif) avec la cloche en haut à droite du panneau, puis autorisez-les dans la demande de macOS.
3. **Choisissez la langue, l’apparence et le son** dans le menu en forme d’engrenage.

Tidemark s’ajoute aux éléments d’ouverture au premier lancement. Vous pouvez désactiver cela dans le menu en forme d’engrenage.

## Ce qui est lu

| | Jetons | Limites du forfait | Sessions |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | `rate_limits` de la ligne d’état, ou `/usage` de `claude` en secours | Hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` → `account/rateLimits/read` | Hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- L’app de bureau, l’IDE et l’extension VS Code d’Antigravity partagent le même backend `agy` : les trois sont donc couverts. Chaque conversation est rangée sous le dossier dans lequel elle a été ouverte, d’après le fichier `conversation_summaries.db` d’Antigravity. Les anciennes discussions Gemini CLI de `~/.gemini/tmp` sont aussi comptées.
- Les journaux sont lus de façon incrémentale toutes les 30 secondes et résumés dans `usage-index.json` ; après la première analyse, seules les nouvelles lignes sont lues. Les 62 derniers jours sont conservés.
- Une même réponse répétée dans les journaux n’est comptée qu’une fois.
- Les hooks n’enregistrent que l’identifiant de session, le dossier du projet, le nom de l’événement, l’état et l’heure, jamais les prompts ni les réponses.
- Lire les limites ne consomme pas de quota : `agy usage` et `/usage` ne font que les consulter.

Toutes les données de Tidemark se trouvent dans `~/Library/Application Support/Tidemark`, accessible depuis le menu en forme d’engrenage.

## Configuration

**Tarifs.** Les coûts sont des estimations au tarif public des API Anthropic et Google Gemini ; ce n’est pas ce qui est facturé dans un abonnement. Les modèles Codex n’ont pas de tarif intégré et s’affichent sans tarif. Pour ajouter ou remplacer des tarifs, placez un `pricing.json` dans le dossier des données, en USD par million de jetons :

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**Hooks par projet.** Pour essayer Tidemark dans un seul projet :

```sh
python3 scripts/configure.py connect --project /path/to/project
```

Autres options de `configure.py` :

- `--provider claude` ou `--provider codex` : connecter un seul client.
- `--app PATH` : utiliser une app installée ailleurs.
- `disconnect` : annuler la connexion.

Chaque modification sauvegarde d’abord le fichier et conserve vos autres hooks et votre ligne d’état. Une ligne d’état existante basée sur une commande est enveloppée, et sa sortie reste affichée.

**Emplacement des CLI.** Tidemark cherche `codex`, `claude` et `agy` dans leurs dossiers d’installation habituels et dans le `PATH`. Une app de la barre des menus n’hérite pas du `PATH` de votre shell : si un CLI se trouve à un endroit inhabituel, indiquez-le à Tidemark puis relancez l’app :

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

`CLAUDE_CONFIG_DIR`, `CODEX_HOME` et `GEMINI_HOME` sont respectés si vous avez déplacé ces dossiers.

## Désinstallation

```sh
./scripts/uninstall.sh          # retire les hooks et l’app
./scripts/uninstall.sh --purge  # supprime aussi les données et réglages de Tidemark
```

## Limites

- macOS uniquement.
- Les limites du forfait sont lues avec les outils de chaque client. Si un client change son format de sortie, la lecture peut s’interrompre jusqu’à une mise à jour de Tidemark. En attendant, le panneau garde la dernière valeur valide et affiche l’erreur.
- Antigravity n’a pas de hooks : ses conversations comptent pour les jetons et les limites, mais n’apparaissent pas dans la liste des sessions.
- Le coût est une estimation pour comparer, pas une facture.

## Développement

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # → build/Tidemark.app, signée ad hoc
./scripts/test.sh                            # tous les tests
open -n build/Tidemark.app --args --demo     # données de démonstration, rien n’est lu sur votre Mac
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # totaux de jetons dans le terminal
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today fr   # capture du panneau
```

Fichiers principaux : `Panel.swift` (interface), `Dashboard.swift` (état, notifications, sons), `TokenUsage.swift` (lecture des journaux et tarifs), `Events.swift` (événements de session et limites), `Hook.swift` (point d’entrée des hooks, sans interface), `CodexQuota.swift`, `ClaudeQuota.swift`, `AntigravityQuota.swift` et `Localization.swift`.

## Contribuer

Les issues et pull requests sont les bienvenues. Lancez `./scripts/test.sh` avant d’ouvrir une pull request.

Les textes de l’interface passent par `L("…")` avec le texte anglais comme clé. Ajoutez une ligne dans `Localization.swift` avec les neuf autres langues ; `Tests/strings_test.py` vérifie que tout est traduit.

## Licence

[MIT](../../LICENSE)

Tidemark est un projet indépendant, sans lien avec Anthropic, OpenAI ou Google et non approuvé par eux. Claude, Codex, Antigravity et Gemini sont des marques de leurs propriétaires respectifs.
