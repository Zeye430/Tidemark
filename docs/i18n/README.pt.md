# Tidemark

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · **Português** · [Русский](README.ru.md)

> Esta é uma tradução do [README](../../README.md) em inglês. Em caso de diferença, vale a versão em inglês.

Tidemark é um app da barra de menus do macOS que mostra quanto você está usando seus assistentes de programação com IA: tokens e custo estimado, quanto resta do limite do seu plano e quais sessões estão em execução, aguardando sua aprovação ou concluídas. Funciona com **Claude Code**, **Codex** e **Antigravity** e lê tudo de arquivos e ferramentas que já estão no seu Mac.

<p align="center">
  <img src="../screenshots/pt-light.png" width="360" alt="Tidemark no modo claro, visão de hoje">
  &nbsp;
  <img src="../screenshots/pt-dark.png" width="360" alt="Tidemark no modo escuro, visão de 7 dias">
</p>

## Recursos

- **Uso de tokens.** Hoje, os últimos 7 dias ou os últimos 30 dias, divididos em entrada, saída, gravação de cache e leitura de cache, com custo estimado pelo preço de tabela das APIs. *Hoje* mostra a parte de cada ferramenta no dia; *7 d* e *30 d* mostram um gráfico diário empilhado por ferramenta.
- **Limites do plano.** As janelas de 5 horas e semanal do Claude Code, Codex e Antigravity: porcentagem restante e tempo até a redefinição. Uma janela fica laranja abaixo de 20%.
- **Sessões.** Sessões paralelas do Claude Code e do Codex, com as que precisam de aprovação ou falharam no topo, além dos tokens que cada sessão usou hoje. Clique em uma sessão do Codex para abri-la, ou em uma do Claude Code para copiar o comando `claude --resume`.
- **Som e notificações.** Um som quando uma resposta termina (Vidro, Ping, Pop, Herói ou Submarino, ou desligado) e notificações opcionais do macOS.
- **Claro e escuro**, seguindo o sistema ou fixo.
- **Dez idiomas:** English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский.
- **Apenas local.** O Tidemark não tem servidor e não envia nada para lugar nenhum.

## Requisitos

- macOS 14 Sonoma ou posterior, Apple silicon ou Intel
- Command Line Tools do Xcode com Swift 5.10 ou posterior (`xcode-select --install`). O Xcode completo não é necessário.
- Pelo menos um destes: Claude Code, Codex ou Antigravity

## Instalação

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

O script compila o app a partir do código-fonte, copia para `/Applications` (ou `~/Applications`, se essa pasta não permitir gravação), conecta os hooks do Claude Code e do Codex e abre o Tidemark. Procure o ícone de ondas na barra de menus.

Opções:

| Opção | Efeito |
| --- | --- |
| `--dest DIR` | Instalar em outro lugar que não `/Applications` |
| `--no-hooks` | Não mexer nos ajustes do Claude Code e do Codex. O uso de tokens e o Antigravity continuam funcionando; as sessões e o limite da linha de status do Claude, não. |

Para atualizar depois, faça `git pull` e rode `./scripts/install.sh` de novo.

### Depois de instalar

1. **Reinicie o Claude Code e o Codex** para que carreguem os hooks. No Codex, abra `/hooks` e confie nos handlers do Tidemark quando for solicitado.
2. **Ative as notificações** (opcional) pelo sino no canto superior direito do painel e permita no aviso do macOS.
3. **Escolha idioma, aparência e som** no menu da engrenagem.

O Tidemark se adiciona aos itens de início na primeira abertura. Você pode desativar isso no menu da engrenagem.

## O que é lido

| | Tokens | Limites do plano | Sessões |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | `rate_limits` da linha de status, ou `/usage` do `claude` como alternativa | Hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` → `account/rateLimits/read` | Hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- O app de desktop, a IDE e a extensão do VS Code do Antigravity compartilham o mesmo backend `agy`, então os três são contabilizados. Cada conversa é atribuída à pasta em que foi aberta, segundo o `conversation_summaries.db` do Antigravity. Conversas antigas do Gemini CLI em `~/.gemini/tmp` também entram na conta.
- Os registros são lidos de forma incremental a cada 30 segundos e resumidos em `usage-index.json`; depois da primeira varredura, só as linhas novas são lidas. Os últimos 62 dias são mantidos.
- Uma mesma resposta repetida nos registros é contada uma vez só.
- Os hooks guardam apenas o id da sessão, a pasta do projeto, o nome do evento, o status e o horário, nunca prompts ou respostas.
- Consultar os limites não consome cota: `agy usage` e `/usage` só informam.

Todos os dados do Tidemark ficam em `~/Library/Application Support/Tidemark`, que pode ser aberto pelo menu da engrenagem.

## Configuração

**Preços.** Os custos são estimativas pelo preço de tabela das APIs da Anthropic e do Google Gemini; não é o valor cobrado numa assinatura. Os modelos do Codex não têm preço embutido e aparecem sem preço. Para adicionar ou substituir preços, coloque um `pricing.json` na pasta de dados, em USD por milhão de tokens:

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**Hooks por projeto.** Para testar o Tidemark em um único projeto:

```sh
python3 scripts/configure.py connect --project /path/to/project
```

Outras opções do `configure.py`:

- `--provider claude` ou `--provider codex`: conectar só um cliente.
- `--app PATH`: usar um app instalado em outro local.
- `disconnect`: desfazer a conexão.

Cada alteração faz antes um backup do arquivo e mantém seus outros hooks e sua linha de status. Uma linha de status baseada em comando é envolvida, e a saída dela continua aparecendo.

**Local dos CLIs.** O Tidemark procura `codex`, `claude` e `agy` nas pastas de instalação usuais e no `PATH`. Um app da barra de menus não herda o `PATH` do seu shell; se um CLI estiver num lugar incomum, informe ao Tidemark e reabra o app:

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

`CLAUDE_CONFIG_DIR`, `CODEX_HOME` e `GEMINI_HOME` são respeitados se você moveu essas pastas.

## Desinstalação

```sh
./scripts/uninstall.sh          # remove os hooks e o app
./scripts/uninstall.sh --purge  # também apaga os dados e ajustes do Tidemark
```

## Limitações

- Apenas macOS.
- Os limites do plano são lidos pelas ferramentas de cada cliente. Se um cliente mudar o formato da saída, a leitura pode parar até o Tidemark ser atualizado. Enquanto isso, o painel mantém a última leitura válida e mostra o erro.
- O Antigravity não tem hooks, então suas conversas contam para tokens e limites, mas não aparecem na lista de sessões.
- O custo é uma estimativa para comparação, não uma fatura.

## Desenvolvimento

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # → build/Tidemark.app, assinado ad hoc
./scripts/test.sh                            # todos os testes
open -n build/Tidemark.app --args --demo     # dados de demonstração, não lê nada do seu Mac
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # totais de tokens no terminal
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today pt   # captura do painel
```

Arquivos principais: `Panel.swift` (interface), `Dashboard.swift` (estado, notificações, sons), `TokenUsage.swift` (leitura dos registros e preços), `Events.swift` (eventos de sessão e limites), `Hook.swift` (ponto de entrada dos hooks, sem interface), `CodexQuota.swift`, `ClaudeQuota.swift`, `AntigravityQuota.swift` e `Localization.swift`.

## Como contribuir

Issues e pull requests são bem-vindos. Rode `./scripts/test.sh` antes de abrir um pull request.

Os textos da interface passam por `L("…")` com o texto em inglês como chave. Adicione uma linha em `Localization.swift` com os outros nove idiomas; o `Tests/strings_test.py` verifica se tudo está traduzido.

## Licença

[MIT](../../LICENSE)

O Tidemark é um projeto independente, sem vínculo com a Anthropic, a OpenAI ou o Google e sem endosso deles. Claude, Codex, Antigravity e Gemini são marcas de seus respectivos proprietários.
