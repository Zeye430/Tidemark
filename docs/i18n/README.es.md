# Tidemark

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · **Español** · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt.md) · [Русский](README.ru.md)

> Esta es una traducción del [README](../../README.md) en inglés. Si hay diferencias, la versión en inglés es la correcta.

Tidemark es una app de la barra de menús de macOS que muestra cuánto estás usando tus asistentes de programación con IA: tokens y coste estimado, el límite que te queda en tu plan y qué sesiones están en curso, esperando tu aprobación o terminadas. Funciona con **Claude Code**, **Codex** y **Antigravity**, y lee todo de archivos y herramientas que ya están en tu Mac.

<p align="center">
  <img src="../screenshots/es-light.png" width="360" alt="Tidemark en modo claro, vista de hoy">
  &nbsp;
  <img src="../screenshots/es-dark.png" width="360" alt="Tidemark en modo oscuro, vista de 7 días">
</p>

## Funciones

- **Uso de tokens.** Hoy, los últimos 7 días o los últimos 30 días, desglosado en entrada, salida, escritura de caché y lectura de caché, con un coste estimado según los precios de la API. *Hoy* muestra qué parte del día corresponde a cada herramienta; *7 d* y *30 d* muestran un gráfico diario apilado por herramienta.
- **Límites del plan.** Las ventanas de 5 horas y semanal de Claude Code, Codex y Antigravity: porcentaje restante y tiempo hasta el reinicio. Una ventana se vuelve naranja por debajo del 20 %.
- **Sesiones.** Las sesiones paralelas de Claude Code y Codex; primero las que necesitan tu aprobación o fallaron, con los tokens que usó cada sesión hoy. Haz clic en una sesión de Codex para abrirla, o en una de Claude Code para copiar su comando `claude --resume`.
- **Sonido y notificaciones.** Un sonido al terminar una respuesta (Cristal, Ping, Pop, Héroe o Submarino, o ninguno) y notificaciones opcionales de macOS.
- **Modo claro y oscuro**, según el sistema o fijo.
- **Diez idiomas:** English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский.
- **Solo local.** Tidemark no tiene servidor y no envía nada a ningún sitio.

## Requisitos

- macOS 14 Sonoma o posterior, Apple silicon o Intel
- Command Line Tools de Xcode con Swift 5.10 o posterior (`xcode-select --install`). No hace falta Xcode completo.
- Al menos uno de: Claude Code, Codex o Antigravity

## Instalación

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

El script compila la app desde el código fuente, la copia en `/Applications` (o en `~/Applications` si esa carpeta no admite escritura), conecta los hooks de Claude Code y Codex y abre Tidemark. Busca el icono de olas en la barra de menús.

Opciones:

| Opción | Efecto |
| --- | --- |
| `--dest DIR` | Instalar en otro lugar que no sea `/Applications` |
| `--no-hooks` | No tocar los ajustes de Claude Code ni de Codex. El uso de tokens y Antigravity siguen funcionando; las sesiones y el límite de la línea de estado de Claude, no. |

Para actualizar, haz `git pull` y vuelve a ejecutar `./scripts/install.sh`.

### Después de instalar

1. **Reinicia Claude Code y Codex** para que carguen los hooks. En Codex, abre `/hooks` y confía en los handlers de Tidemark cuando te lo pida.
2. **Activa las notificaciones** (opcional) con la campana de la esquina superior derecha del panel y permítelas en el aviso de macOS.
3. **Elige idioma, apariencia y sonido** en el menú del engranaje.

Tidemark se añade a los ítems de inicio la primera vez que se abre. Puedes desactivarlo en el menú del engranaje.

## Qué lee

| | Tokens | Límites del plan | Sesiones |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | `rate_limits` de la línea de estado, o `/usage` de `claude` como respaldo | Hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` → `account/rateLimits/read` | Hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- La app de escritorio, el IDE y la extensión de VS Code de Antigravity comparten un mismo backend `agy`, así que se cuentan los tres. Cada conversación se asigna a la carpeta en la que se abrió, según el `conversation_summaries.db` de Antigravity. También se cuentan los chats antiguos de Gemini CLI en `~/.gemini/tmp`.
- Los registros se leen de forma incremental cada 30 segundos y se resumen en `usage-index.json`; tras el primer escaneo solo se leen las líneas nuevas. Se conservan los últimos 62 días.
- Si una misma respuesta aparece varias veces en el registro, se cuenta una sola vez.
- Los hooks solo guardan el id de sesión, la carpeta del proyecto, el nombre del evento, el estado y la hora; nunca prompts ni respuestas.
- Consultar los límites no consume cuota: `agy usage` y `/usage` solo informan.

Todos los datos de Tidemark están en `~/Library/Application Support/Tidemark`. Puedes abrir la carpeta desde el menú del engranaje.

## Configuración

**Precios.** Los costes son estimaciones según los precios de lista de las API de Anthropic y Google Gemini; no es lo que se factura en una suscripción. Los modelos de Codex no tienen precio integrado y aparecen sin precio. Para añadir o cambiar precios, crea un `pricing.json` en la carpeta de datos, en USD por millón de tokens:

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**Hooks por proyecto.** Para probar Tidemark solo en un proyecto:

```sh
python3 scripts/configure.py connect --project /path/to/project
```

Otras opciones de `configure.py`:

- `--provider claude` o `--provider codex`: conectar solo un cliente.
- `--app PATH`: usar una app instalada en otra ubicación.
- `disconnect`: deshacer la conexión.

Cada cambio hace antes una copia de seguridad del archivo y conserva tus otros hooks y tu línea de estado. Si ya tenías una línea de estado basada en un comando, Tidemark la envuelve y su salida se sigue mostrando.

**Ubicación de los CLI.** Tidemark busca `codex`, `claude` y `agy` en sus carpetas de instalación habituales y en el `PATH`. Una app de la barra de menús no hereda el `PATH` de tu shell, así que si un CLI está en un lugar poco común, indícaselo y vuelve a abrir la app:

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

Si has movido esas carpetas, se respetan `CLAUDE_CONFIG_DIR`, `CODEX_HOME` y `GEMINI_HOME`.

## Desinstalación

```sh
./scripts/uninstall.sh          # quita los hooks y la app
./scripts/uninstall.sh --purge  # además borra los datos y ajustes de Tidemark
```

## Limitaciones

- Solo macOS.
- Los límites del plan se leen con las propias herramientas de cada cliente. Si un cliente cambia su formato de salida, la lectura puede fallar hasta que Tidemark se actualice. Mientras tanto, el panel conserva la última lectura válida y muestra el error.
- Antigravity no tiene hooks, así que sus conversaciones cuentan para tokens y límites pero no aparecen en la lista de sesiones.
- El coste es una estimación para comparar, no una factura.

## Desarrollo

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # → build/Tidemark.app, firmada ad hoc
./scripts/test.sh                            # todas las pruebas
open -n build/Tidemark.app --args --demo     # datos de demostración, no lee nada de tu Mac
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # totales de tokens en la terminal
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today es   # captura del panel
```

Archivos principales: `Panel.swift` (interfaz), `Dashboard.swift` (estado, notificaciones, sonidos), `TokenUsage.swift` (lectura de registros y precios), `Events.swift` (eventos de sesión y límites), `Hook.swift` (punto de entrada de los hooks, sin interfaz), `CodexQuota.swift`, `ClaudeQuota.swift`, `AntigravityQuota.swift` y `Localization.swift`.

## Contribuir

Se agradecen issues y pull requests. Ejecuta `./scripts/test.sh` antes de abrir un pull request.

Los textos de la interfaz pasan por `L("…")` con el texto en inglés como clave. Añade una fila en `Localization.swift` con los otros nueve idiomas; `Tests/strings_test.py` comprueba que todo esté traducido.

## Licencia

[MIT](../../LICENSE)

Tidemark es un proyecto independiente y no está afiliado ni respaldado por Anthropic, OpenAI ni Google. Claude, Codex, Antigravity y Gemini son marcas de sus respectivos propietarios.
