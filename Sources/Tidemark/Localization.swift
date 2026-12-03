import Foundation

/// Interface languages. `system` follows the first supported macOS preferred language.
enum Language: String, CaseIterable, Sendable {
    case system
    case zhHans = "zh-Hans", zhHant = "zh-Hant", en, ja, ko, es, fr, de, pt, ru

    /// Each language's own name, so people can find theirs in any interface language.
    var nativeName: String {
        switch self {
        case .system: L("跟随系统")
        case .zhHans: "简体中文"
        case .zhHant: "繁體中文"
        case .en: "English"
        case .ja: "日本語"
        case .ko: "한국어"
        case .es: "Español"
        case .fr: "Français"
        case .de: "Deutsch"
        case .pt: "Português"
        case .ru: "Русский"
        }
    }

    /// The concrete language for this setting.
    var resolved: Language {
        guard self == .system else { return self }
        for identifier in Locale.preferredLanguages {
            let id = identifier.lowercased()
            if id.hasPrefix("zh") {
                return id.contains("hant") || id.hasSuffix("-tw") || id.hasSuffix("-hk") || id.hasSuffix("-mo") ? .zhHant : .zhHans
            }
            let code = String(id.prefix { $0 != "-" && $0 != "_" })
            if let match = Language.allCases.first(where: { $0 != .system && $0.rawValue == code }) { return match }
        }
        return .en
    }

    var locale: Locale { Locale(identifier: resolved == .system ? "en" : resolved.rawValue) }

    /// Column in `Localization.table`; Simplified Chinese is the key itself.
    fileprivate var column: Int? {
        switch resolved {
        case .zhHans, .system: nil
        case .zhHant: 0
        case .en: 1
        case .ja: 2
        case .ko: 3
        case .es: 4
        case .fr: 5
        case .de: 6
        case .pt: 7
        case .ru: 8
        }
    }
}

/// Looks up the interface text for a Simplified Chinese source string and fills `%d`/`%@` arguments.
func L(_ key: String, _ arguments: CVarArg...) -> String {
    let text = Localization.text(for: key)
    return arguments.isEmpty ? text : String(format: text, locale: Localization.language.locale, arguments: arguments)
}

enum Localization {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var selected = Language.system

    /// The language setting; read from any thread.
    static var language: Language {
        get { lock.withLock { selected } }
        set { lock.withLock { selected = newValue } }
    }

    static func text(for key: String) -> String {
        guard let column = language.column, let row = table[key], column < row.count else { return key }
        return row[column]
    }

    static func weekday(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = language.locale
        formatter.setLocalizedDateFormatFromTemplate("EEE")
        return formatter.string(from: date)
    }

    // Columns: 繁體中文, English, 日本語, 한국어, Español, Français, Deutsch, Português, Русский
    static let table: [String: [String]] = [
        // Time
        "刚刚": ["剛剛", "just now", "たった今", "방금", "ahora", "à l’instant", "gerade eben", "agora", "только что"],
        "%d 秒": ["%d 秒", "%ds", "%d秒", "%d초", "%d s", "%d s", "%d s", "%d s", "%d с"],
        "%d 分": ["%d 分", "%dm", "%d分", "%d분", "%d min", "%d min", "%d Min.", "%d min", "%d мин"],
        "%d 小时": ["%d 小時", "%dh", "%d時間", "%d시간", "%d h", "%d h", "%d Std.", "%d h", "%d ч"],
        "%d 天": ["%d 天", "%dd", "%d日", "%d일", "%d d", "%d j", "%d T.", "%d d", "%d д"],
        "%d 天 %d 小时": ["%d 天 %d 小時", "%dd %dh", "%d日%d時間", "%d일 %d시간", "%d d %d h", "%d j %d h", "%d T. %d Std.", "%d d %d h", "%d д %d ч"],
        "%d 小时 %d 分": ["%d 小時 %d 分", "%dh %dm", "%d時間%d分", "%d시간 %d분", "%d h %d min", "%d h %d min", "%d Std. %d Min.", "%d h %d min", "%d ч %d мин"],
        "%d 分钟": ["%d 分鐘", "%d min", "%d分", "%d분", "%d min", "%d min", "%d Min.", "%d min", "%d мин"],

        // Header and settings menu
        "开启回复完成通知": ["開啟回覆完成通知", "Notify when a reply finishes", "応答完了時に通知", "응답 완료 시 알림 켜기", "Avisar al terminar una respuesta", "Notifier à la fin d’une réponse", "Bei fertiger Antwort benachrichtigen", "Notificar ao concluir uma resposta", "Уведомлять о готовом ответе"],
        "关闭回复完成通知": ["關閉回覆完成通知", "Stop reply notifications", "応答完了の通知をオフ", "응답 완료 알림 끄기", "Dejar de avisar al terminar", "Ne plus notifier les réponses", "Antwort-Mitteilungen aus", "Parar de notificar respostas", "Не уведомлять о готовых ответах"],
        "开启通知": ["開啟通知", "Turn on notifications", "通知をオン", "알림 켜기", "Activar notificaciones", "Activer les notifications", "Mitteilungen aktivieren", "Ativar notificações", "Включить уведомления"],
        "关闭通知": ["關閉通知", "Turn off notifications", "通知をオフ", "알림 끄기", "Desactivar notificaciones", "Désactiver les notifications", "Mitteilungen deaktivieren", "Desativar notificações", "Выключить уведомления"],
        "外观": ["外觀", "Appearance", "外観", "화면 모드", "Apariencia", "Apparence", "Erscheinungsbild", "Aparência", "Оформление"],
        "语言": ["語言", "Language", "言語", "언어", "Idioma", "Langue", "Sprache", "Idioma", "Язык"],
        "跟随系统": ["跟隨系統", "System", "システムに合わせる", "시스템 설정", "Sistema", "Système", "System", "Sistema", "Как в системе"],
        "浅色": ["淺色", "Light", "ライト", "라이트", "Claro", "Clair", "Hell", "Claro", "Светлое"],
        "深色": ["深色", "Dark", "ダーク", "다크", "Oscuro", "Sombre", "Dunkel", "Escuro", "Тёмное"],
        "开机时自动启动": ["開機時自動啟動", "Open at login", "ログイン時に起動", "로그인 시 열기", "Abrir al iniciar sesión", "Ouvrir à la connexion", "Bei Anmeldung öffnen", "Abrir ao iniciar sessão", "Открывать при входе"],
        "回复完成提示音": ["回覆完成提示音", "Reply sound", "応答完了サウンド", "응답 완료 소리", "Sonido de respuesta", "Son de réponse", "Antwort-Ton", "Som de resposta", "Звук ответа"],
        "关闭": ["關閉", "Off", "オフ", "끄기", "Desactivado", "Désactivé", "Aus", "Desativado", "Выкл."],
        "玻璃": ["玻璃", "Glass", "ガラス", "유리", "Cristal", "Verre", "Glas", "Vidro", "Стекло"],
        "叮": ["叮", "Ping", "ピン", "핑", "Ping", "Ping", "Ping", "Ping", "Пинг"],
        "啵": ["啵", "Pop", "ポップ", "팝", "Pop", "Pop", "Pop", "Pop", "Хлопок"],
        "号角": ["號角", "Hero", "ヒーロー", "히어로", "Héroe", "Héros", "Held", "Herói", "Герой"],
        "潜艇": ["潛艇", "Submarine", "潜水艦", "잠수함", "Submarino", "Sous-marin", "U-Boot", "Submarino", "Субмарина"],
        "立即刷新": ["立即重新整理", "Refresh now", "今すぐ更新", "지금 새로고침", "Actualizar ahora", "Actualiser maintenant", "Jetzt aktualisieren", "Atualizar agora", "Обновить сейчас"],
        "打开数据目录": ["打開資料夾", "Open data folder", "データフォルダを開く", "데이터 폴더 열기", "Abrir carpeta de datos", "Ouvrir le dossier des données", "Datenordner öffnen", "Abrir pasta de dados", "Открыть папку данных"],
        "退出 %@": ["結束 %@", "Quit %@", "%@を終了", "%@ 종료", "Salir de %@", "Quitter %@", "%@ beenden", "Sair do %@", "Выйти из %@"],
        "设置": ["設定", "Settings", "設定", "설정", "Ajustes", "Réglages", "Einstellungen", "Ajustes", "Настройки"],

        // Ranges (the picker uses the short forms)
        "今日": ["今日", "Today", "今日", "오늘", "Hoy", "Auj.", "Heute", "Hoje", "Сегодня"],
        "7 天": ["7 天", "7d", "7日", "7일", "7 d", "7 j", "7 T", "7 d", "7 д"],
        "30 天": ["30 天", "30d", "30日", "30일", "30 d", "30 j", "30 T", "30 d", "30 д"],

        // Token totals
        "今日 Token": ["今日 Token", "Tokens today", "今日のトークン", "오늘 토큰", "Tokens de hoy", "Jetons du jour", "Tokens heute", "Tokens de hoje", "Токены за сегодня"],
        "7 天 Token": ["7 天 Token", "Tokens, last 7 days", "7日間のトークン", "7일 토큰", "Tokens, 7 días", "Jetons sur 7 jours", "Tokens, 7 Tage", "Tokens, 7 dias", "Токены за 7 дней"],
        "30 天 Token": ["30 天 Token", "Tokens, last 30 days", "30日間のトークン", "30일 토큰", "Tokens, 30 días", "Jetons sur 30 jours", "Tokens, 30 Tage", "Tokens, 30 dias", "Токены за 30 дней"],
        "%d 次请求": ["%d 次請求", "%d requests", "%d リクエスト", "요청 %d회", "%d solicitudes", "%d requêtes", "%d Anfragen", "%d solicitações", "Запросов: %d"],
        "正在读取本机会话记录…": ["正在讀取本機對話紀錄…", "Reading local session logs…", "ローカルのセッション記録を読み込み中…", "로컬 세션 기록을 읽는 중…", "Leyendo registros locales…", "Lecture des journaux locaux…", "Lokale Protokolle werden gelesen…", "Lendo registros locais…", "Чтение локальных журналов…"],
        "较昨日": ["較昨日", "vs. yesterday", "前日比", "어제 대비", "vs. ayer", "vs hier", "ggü. gestern", "vs. ontem", "к вчера"],
        "较上一周期": ["較上一週期", "vs. previous", "前期間比", "이전 기간 대비", "vs. anterior", "vs période préc.", "ggü. Vorperiode", "vs. anterior", "к прошлому"],
        "费用按 API 列表价估算，订阅实际不按此计费": ["費用按 API 牌價估算，訂閱實際不按此計費", "Cost at API list prices; subscriptions aren’t billed this way", "API 定価による概算で、サブスクリプションの請求額ではありません", "API 정가 기준 추정치이며 구독 요금과는 다릅니다", "Coste según precios de la API; la suscripción no se factura así", "Coût au tarif API ; l’abonnement n’est pas facturé ainsi", "Kosten nach API-Listenpreis; Abos werden anders abgerechnet", "Custo pelo preço da API; a assinatura não é cobrada assim", "Оценка по ценам API; подписка оплачивается иначе"],
        "按 API 列表价估算": ["按 API 牌價估算", "At API list prices", "API 定価で概算", "API 정가 기준 추정", "Según precios de la API", "Au tarif API", "Nach API-Listenpreis", "Pelo preço da API", "По ценам API"],
        "%@ 未计价": ["%@ 未計價", "%@ unpriced", "%@ 価格なし", "%@ 가격 없음", "%@ sin precio", "%@ sans tarif", "%@ ohne Preis", "%@ sem preço", "%@ без цены"],
        "缓存读取": ["快取讀取", "Cache read", "キャッシュ読取", "캐시 읽기", "Lectura caché", "Lecture cache", "Cache lesen", "Leitura cache", "Чтение кэша"],
        "缓存写入": ["快取寫入", "Cache write", "キャッシュ書込", "캐시 쓰기", "Escritura caché", "Écriture cache", "Cache schreiben", "Gravação cache", "Запись в кэш"],
        "输出": ["輸出", "Output", "出力", "출력", "Salida", "Sortie", "Ausgabe", "Saída", "Вывод"],
        "输入": ["輸入", "Input", "入力", "입력", "Entrada", "Entrée", "Eingabe", "Entrada", "Ввод"],

        // Today's share and trend
        "今日各家占比": ["今日各家佔比", "Today’s share", "今日の割合", "오늘 비중", "Reparto de hoy", "Répartition du jour", "Anteile heute", "Divisão de hoje", "Доли за сегодня"],
        "按 token 数": ["按 token 數", "by tokens", "トークン数ベース", "토큰 기준", "por tokens", "en jetons", "nach Tokens", "por tokens", "по токенам"],
        "无活动": ["無活動", "No activity", "利用なし", "활동 없음", "Sin actividad", "Aucune activité", "Keine Aktivität", "Sem atividade", "Нет активности"],
        "未计价": ["未計價", "Unpriced", "価格なし", "가격 없음", "Sin precio", "Sans tarif", "Ohne Preis", "Sem preço", "Без цены"],
        "最近 %d 天": ["最近 %d 天", "Last %d days", "直近%d日", "최근 %d일", "Últimos %d días", "%d derniers jours", "Letzte %d Tage", "Últimos %d dias", "Последние %d дн."],
        "今天": ["今天", "Today", "今日", "오늘", "Hoy", "Auj.", "Heute", "Hoje", "Сегодня"],

        // Quota
        "订阅额度 · 剩余": ["訂閱額度 · 剩餘", "Plan limits · remaining", "プラン上限・残り", "구독 한도 · 남음", "Límites del plan · restante", "Limites du forfait · restant", "Kontingent · verbleibend", "Limites do plano · restante", "Лимиты тарифа · осталось"],
        "刷新各家的订阅额度": ["重新整理各家的訂閱額度", "Refresh plan limits", "プラン上限を更新", "구독 한도 새로고침", "Actualizar límites", "Actualiser les limites", "Kontingente aktualisieren", "Atualizar limites", "Обновить лимиты"],
        "刷新额度": ["重新整理額度", "Refresh limits", "上限を更新", "한도 새로고침", "Actualizar límites", "Actualiser les limites", "Kontingente aktualisieren", "Atualizar limites", "Обновить лимиты"],
        "Gemini 模型": ["Gemini 模型", "Gemini models", "Gemini モデル", "Gemini 모델", "Modelos Gemini", "Modèles Gemini", "Gemini-Modelle", "Modelos Gemini", "Модели Gemini"],
        "Claude 与 GPT 模型": ["Claude 與 GPT 模型", "Claude and GPT models", "Claude と GPT モデル", "Claude 및 GPT 모델", "Modelos Claude y GPT", "Modèles Claude et GPT", "Claude- und GPT-Modelle", "Modelos Claude e GPT", "Модели Claude и GPT"],
        "5 小时": ["5 小時", "5 hours", "5時間", "5시간", "5 horas", "5 heures", "5 Std.", "5 horas", "5 часов"],
        "每周": ["每週", "Weekly", "週間", "주간", "Semanal", "Semaine", "Woche", "Semanal", "Неделя"],
        "刚刚更新": ["剛剛更新", "updated just now", "たった今更新", "방금 업데이트", "actualizado ahora", "mis à jour à l’instant", "gerade aktualisiert", "atualizado agora", "только что обновлено"],
        "%@前更新": ["%@前更新", "updated %@ ago", "%@前に更新", "%@ 전 업데이트", "actualizado hace %@", "mis à jour il y a %@", "vor %@ aktualisiert", "atualizado há %@", "обновлено %@ назад"],
        "读取中…": ["讀取中…", "Loading…", "読み込み中…", "불러오는 중…", "Cargando…", "Chargement…", "Wird geladen…", "Carregando…", "Загрузка…"],
        "会话已接通": ["會話已接通", "Session connected", "セッション接続済み", "세션 연결됨", "Sesión conectada", "Session connectée", "Sitzung verbunden", "Sessão conectada", "Сеанс подключён"],
        "等待额度数据": ["等待額度資料", "Waiting for data", "データ待ち", "데이터 대기 중", "Esperando datos", "En attente des données", "Warte auf Daten", "Aguardando dados", "Ожидание данных"],
        "重置时间 %@": ["重置時間 %@", "Resets %@", "リセット %@", "초기화 %@", "Se restablece %@", "Réinitialisation %@", "Zurückgesetzt %@", "Redefine em %@", "Сброс %@"],
        "未使用": ["未使用", "Unused", "未使用", "미사용", "Sin usar", "Inutilisé", "Ungenutzt", "Não usado", "Не использ."],
        "等待刷新": ["等待重新整理", "Awaiting refresh", "更新待ち", "갱신 대기", "Pendiente", "En attente", "Ausstehend", "Pendente", "Ожидание"],
        "未找到 %@ CLI": ["找不到 %@ CLI", "%@ CLI not found", "%@ CLI が見つかりません", "%@ CLI를 찾을 수 없음", "No se encontró la CLI de %@", "CLI %@ introuvable", "%@-CLI nicht gefunden", "CLI do %@ não encontrada", "CLI %@ не найден"],
        "读取 %@ 额度超时": ["讀取 %@ 額度逾時", "%@ limit check timed out", "%@ の上限取得がタイムアウトしました", "%@ 한도 조회 시간 초과", "Tiempo agotado al leer los límites de %@", "Délai dépassé pour les limites %@", "Zeitüberschreitung beim Lesen von %@", "Tempo esgotado ao ler os limites do %@", "Тайм-аут чтения лимитов %@"],
        "无法读取 %@ 额度，请检查登录和网络": ["無法讀取 %@ 額度，請檢查登入和網路", "Couldn’t read %@ limits; check sign-in and network", "%@ の上限を取得できません。ログインとネットワークを確認してください", "%@ 한도를 읽을 수 없습니다. 로그인과 네트워크를 확인하세요", "No se pudieron leer los límites de %@; revisa la sesión y la red", "Impossible de lire les limites %@ ; vérifiez la connexion et le réseau", "%@-Kontingent nicht lesbar; Anmeldung und Netzwerk prüfen", "Não foi possível ler os limites do %@; verifique o login e a rede", "Не удалось прочитать лимиты %@; проверьте вход и сеть"],
        "未找到 agy，打开一次 Antigravity 后会自动安装": ["找不到 agy，打開一次 Antigravity 後會自動安裝", "agy not found; opening Antigravity once installs it", "agy が見つかりません。Antigravity を一度開くとインストールされます", "agy를 찾을 수 없습니다. Antigravity를 한 번 열면 설치됩니다", "No se encontró agy; abre Antigravity una vez para instalarlo", "agy introuvable ; ouvrez Antigravity une fois pour l’installer", "agy nicht gefunden; Antigravity einmal öffnen, um es zu installieren", "agy não encontrado; abra o Antigravity uma vez para instalá-lo", "agy не найден; откройте Antigravity один раз для установки"],
        "未找到 Claude 额度读取脚本": ["找不到 Claude 額度讀取指令碼", "Claude usage helper not found", "Claude の上限取得スクリプトが見つかりません", "Claude 한도 도우미를 찾을 수 없음", "No se encontró el script de uso de Claude", "Script d’usage Claude introuvable", "Claude-Hilfsskript nicht gefunden", "Script de uso do Claude não encontrado", "Скрипт лимитов Claude не найден"],
        "Claude 需要信任工作区，请在终端运行一次 Claude 以同步额度": ["Claude 需要信任工作區，請在終端機執行一次 Claude 以同步額度", "Claude needs workspace trust. Run Claude in a terminal once to sync usage.", "Claude にワークスペースの信頼が必要です。ターミナルで Claude を一度実行してください", "Claude 작업 공간 신뢰가 필요합니다. 터미널에서 Claude를 한 번 실행하세요", "Claude necesita confiar en el espacio de trabajo; ejecútalo una vez en una terminal", "Claude doit faire confiance à l’espace de travail ; lancez-le une fois dans un terminal", "Claude braucht Vertrauen für den Arbeitsbereich; einmal im Terminal starten", "O Claude precisa confiar no espaço de trabalho; execute-o uma vez no terminal", "Claude нужно доверие к рабочей папке; запустите его один раз в терминале"],
        "无法读取 Claude 额度，请重试或运行 /usage": ["無法讀取 Claude 額度，請重試或執行 /usage", "Couldn’t read Claude usage. Retry or run /usage.", "Claude の上限を取得できません。再試行するか /usage を実行してください", "Claude 한도를 읽을 수 없습니다. 다시 시도하거나 /usage를 실행하세요", "No se pudo leer el uso de Claude; reintenta o ejecuta /usage", "Impossible de lire l’usage Claude ; réessayez ou lancez /usage", "Claude-Nutzung nicht lesbar; erneut versuchen oder /usage ausführen", "Não foi possível ler o uso do Claude; tente de novo ou rode /usage", "Не удалось прочитать лимиты Claude; повторите или выполните /usage"],

        // Sessions
        "会话": ["會話", "Sessions", "セッション", "세션", "Sesiones", "Sessions", "Sitzungen", "Sessões", "Сеансы"],
        "%d 个待处理": ["%d 個待處理", "Needs attention: %d", "要対応 %d 件", "확인 필요 %d개", "Pendientes: %d", "À traiter : %d", "Offen: %d", "Pendentes: %d", "Требуют внимания: %d"],
        "最近 24 小时": ["最近 24 小時", "Last 24 hours", "直近24時間", "최근 24시간", "Últimas 24 horas", "Dernières 24 h", "Letzte 24 Std.", "Últimas 24 horas", "За 24 часа"],
        "还没有会话": ["還沒有會話", "No sessions yet", "まだセッションがありません", "아직 세션이 없습니다", "Aún no hay sesiones", "Aucune session pour l’instant", "Noch keine Sitzungen", "Nenhuma sessão ainda", "Сеансов пока нет"],
        "接入 hooks 后，在 Claude Code 或 Codex 里发一条消息。": ["接入 hooks 後，在 Claude Code 或 Codex 裡傳一則訊息。", "After connecting hooks, send a message in Claude Code or Codex.", "hooks を接続したら、Claude Code か Codex でメッセージを送ってください。", "hooks를 연결한 뒤 Claude Code 또는 Codex에서 메시지를 보내세요.", "Tras conectar los hooks, envía un mensaje en Claude Code o Codex.", "Après avoir connecté les hooks, envoyez un message dans Claude Code ou Codex.", "Nach dem Verbinden der Hooks eine Nachricht in Claude Code oder Codex senden.", "Depois de conectar os hooks, envie uma mensagem no Claude Code ou Codex.", "Подключите hooks и отправьте сообщение в Claude Code или Codex."],
        "打开 Codex 会话": ["打開 Codex 會話", "Open Codex session", "Codex セッションを開く", "Codex 세션 열기", "Abrir sesión de Codex", "Ouvrir la session Codex", "Codex-Sitzung öffnen", "Abrir sessão do Codex", "Открыть сеанс Codex"],
        "复制 claude --resume 命令": ["複製 claude --resume 指令", "Copy claude --resume command", "claude --resume コマンドをコピー", "claude --resume 명령 복사", "Copiar comando claude --resume", "Copier la commande claude --resume", "Befehl claude --resume kopieren", "Copiar comando claude --resume", "Скопировать команду claude --resume"],
        "复制恢复命令": ["複製恢復指令", "Copy resume command", "再開コマンドをコピー", "재개 명령 복사", "Copiar comando para reanudar", "Copier la commande de reprise", "Fortsetzungsbefehl kopieren", "Copiar comando de retomada", "Скопировать команду возобновления"],
        "空闲": ["閒置", "Idle", "待機中", "대기", "Inactivo", "Inactif", "Leerlauf", "Ocioso", "Простой"],
        "运行中": ["執行中", "Working", "実行中", "실행 중", "En curso", "En cours", "Läuft", "Em execução", "Работает"],
        "后台运行中": ["背景執行中", "Running in background", "バックグラウンドで実行中", "백그라운드 실행 중", "En segundo plano", "En arrière-plan", "Im Hintergrund", "Em segundo plano", "В фоне"],
        "等你审批": ["等你核准", "Needs approval", "承認待ち", "승인 필요", "Requiere aprobación", "Approbation requise", "Freigabe nötig", "Aguardando aprovação", "Нужно одобрение"],
        "回复完成": ["回覆完成", "Reply ready", "応答完了", "응답 완료", "Respuesta lista", "Réponse prête", "Antwort fertig", "Resposta pronta", "Ответ готов"],
        "运行失败": ["執行失敗", "Failed", "失敗", "실패", "Error", "Échec", "Fehlgeschlagen", "Falhou", "Ошибка"],
        "已中断": ["已中斷", "Interrupted", "中断", "중단됨", "Interrumpido", "Interrompu", "Unterbrochen", "Interrompido", "Прервано"],
        "会话已关闭": ["會話已關閉", "Closed", "終了", "종료됨", "Cerrada", "Fermée", "Beendet", "Encerrada", "Закрыт"],
        "已达额度上限": ["已達額度上限", "Usage limit reached", "上限に達しました", "한도 도달", "Límite alcanzado", "Limite atteinte", "Limit erreicht", "Limite atingido", "Лимит исчерпан"],
        "登录验证失败": ["登入驗證失敗", "Sign-in failed", "ログイン認証に失敗", "로그인 인증 실패", "Error de inicio de sesión", "Échec de connexion", "Anmeldung fehlgeschlagen", "Falha no login", "Ошибка входа"],

        // Footer and feedback
        "演示数据": ["示範資料", "Demo data", "デモデータ", "데모 데이터", "Datos de demostración", "Données de démonstration", "Demodaten", "Dados de demonstração", "Демо-данные"],
        "数据只在本机读取，不会上传": ["資料只在本機讀取，不會上傳", "Data is read on this Mac only, never uploaded", "データはこの Mac 内でのみ読み取り、送信しません", "데이터는 이 Mac에서만 읽고 업로드하지 않습니다", "Los datos se leen solo en este Mac y no se suben", "Données lues sur ce Mac uniquement, jamais envoyées", "Daten werden nur auf diesem Mac gelesen, nie hochgeladen", "Os dados são lidos só neste Mac e nunca enviados", "Данные читаются только на этом Mac и не отправляются"],
        "无法更改登录项：%@": ["無法更改登入項目：%@", "Couldn’t change login item: %@", "ログイン項目を変更できません：%@", "로그인 항목을 변경할 수 없음: %@", "No se pudo cambiar el inicio: %@", "Impossible de modifier l’ouverture : %@", "Anmeldeobjekt nicht änderbar: %@", "Não foi possível alterar o início: %@", "Не удалось изменить автозапуск: %@"],
        "请在 系统设置 → 通用 → 登录项 中允许 %@": ["請在「系統設定 → 一般 → 登入項目」中允許 %@", "Allow %@ in System Settings → General → Login Items", "システム設定 → 一般 → ログイン項目 で %@ を許可してください", "시스템 설정 → 일반 → 로그인 항목에서 %@을(를) 허용하세요", "Permite %@ en Ajustes del Sistema → General → Ítems de inicio", "Autorisez %@ dans Réglages Système → Général → Ouverture", "%@ in Systemeinstellungen → Allgemein → Anmeldeobjekte erlauben", "Permita %@ em Ajustes do Sistema → Geral → Itens de Início", "Разрешите %@ в Настройках → Основные → Объекты входа"],
        "已设为开机自启": ["已設為開機自動啟動", "Will open at login", "ログイン時に起動します", "로그인 시 열림", "Se abrirá al iniciar sesión", "S’ouvrira à la connexion", "Wird bei Anmeldung geöffnet", "Abrirá ao iniciar sessão", "Будет открываться при входе"],
        "已取消开机自启": ["已取消開機自動啟動", "Won’t open at login", "ログイン時に起動しません", "로그인 시 열지 않음", "No se abrirá al iniciar sesión", "Ne s’ouvrira plus à la connexion", "Wird nicht bei Anmeldung geöffnet", "Não abrirá ao iniciar sessão", "Не будет открываться при входе"],
        "提示音：%@": ["提示音：%@", "Sound: %@", "サウンド：%@", "소리: %@", "Sonido: %@", "Son : %@", "Ton: %@", "Som: %@", "Звук: %@"],
        "已关闭提示音": ["已關閉提示音", "Sound off", "サウンドをオフにしました", "소리 끔", "Sonido desactivado", "Son désactivé", "Ton aus", "Som desativado", "Звук выключен"],
        "演示模式的通知设置": ["示範模式的通知設定", "Demo notification setting", "デモモードの通知設定", "데모 모드 알림 설정", "Ajuste de demostración", "Réglage de démonstration", "Demo-Einstellung", "Ajuste de demonstração", "Настройка демо-режима"],
        "已关闭通知": ["已關閉通知", "Notifications off", "通知をオフにしました", "알림 끔", "Notificaciones desactivadas", "Notifications désactivées", "Mitteilungen aus", "Notificações desativadas", "Уведомления выключены"],
        "已开启通知": ["已開啟通知", "Notifications on", "通知をオンにしました", "알림 켬", "Notificaciones activadas", "Notifications activées", "Mitteilungen an", "Notificações ativadas", "Уведомления включены"],
        "请在 系统设置 → 通知 中允许 %@": ["請在「系統設定 → 通知」中允許 %@", "Allow %@ in System Settings → Notifications", "システム設定 → 通知 で %@ を許可してください", "시스템 설정 → 알림에서 %@을(를) 허용하세요", "Permite %@ en Ajustes del Sistema → Notificaciones", "Autorisez %@ dans Réglages Système → Notifications", "%@ in Systemeinstellungen → Mitteilungen erlauben", "Permita %@ em Ajustes do Sistema → Notificações", "Разрешите %@ в Настройках → Уведомления"],
        "通知发送失败，请检查通知权限": ["通知傳送失敗，請檢查通知權限", "Couldn’t send notification; check permissions", "通知を送信できません。通知の許可を確認してください", "알림을 보내지 못했습니다. 권한을 확인하세요", "No se pudo notificar; revisa los permisos", "Échec de la notification ; vérifiez les autorisations", "Mitteilung fehlgeschlagen; Berechtigung prüfen", "Falha ao notificar; verifique as permissões", "Не удалось отправить уведомление; проверьте разрешения"],
        "演示会话 · %@": ["示範會話 · %@", "Demo session · %@", "デモセッション · %@", "데모 세션 · %@", "Sesión de demostración · %@", "Session de démo · %@", "Demo-Sitzung · %@", "Sessão de demonstração · %@", "Демо-сеанс · %@"],
        "无法生成恢复命令": ["無法產生恢復指令", "Couldn’t build the resume command", "再開コマンドを作成できません", "재개 명령을 만들 수 없음", "No se pudo crear el comando", "Impossible de créer la commande", "Befehl konnte nicht erstellt werden", "Não foi possível criar o comando", "Не удалось создать команду"],
        "已复制恢复命令": ["已複製恢復指令", "Resume command copied", "再開コマンドをコピーしました", "재개 명령 복사됨", "Comando copiado", "Commande copiée", "Befehl kopiert", "Comando copiado", "Команда скопирована"],
    ]
}
