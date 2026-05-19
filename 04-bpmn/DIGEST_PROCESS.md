# BPMN — Процесс «Доставка персонального дайджеста»

## Цель документа

Описать сквозной процесс формирования и доставки персонального дайджеста вакансий пользователю. Документ используется для согласования зон ответственности между backend-командой, продуктом и аналитиком, для проектирования метрик наблюдаемости и для построения SLA по доставке.

## Контекст

Пользователь подписан на ежедневный дайджест с доставкой в Telegram и/или email. Каждый день в 09:00 МСК Celery-beat запускает задачу, которая батчем готовит и рассылает персонализированные подборки вакансий по списку подписчиков.

## Диаграмма (BPMN-swimlanes)

```mermaid
flowchart TB
    classDef event fill:#FFE699,stroke:#806000,color:#000
    classDef task fill:#DEEBF6,stroke:#2E5C8A,color:#000
    classDef gateway fill:#F8CBAD,stroke:#843C0C,color:#000
    classDef error fill:#F4CCCC,stroke:#990000,color:#000
    classDef notif fill:#E2EFDA,stroke:#385723,color:#000

    subgraph SCHED["⏰ Celery Beat (Scheduler)"]
        s1(("09:00 МСК<br/>cron")):::event
        s2["send_digests(<br/>frequency='daily')"]:::task
    end

    subgraph WORKER["⚙️ Celery Worker"]
        w1["SELECT users<br/>WHERE digest_pref.frequency='daily'<br/>AND user.role='seeker'"]:::task
        w2{"Есть<br/>пользователи?"}:::gateway
        w3["FOR EACH user<br/>(батч по 20)"]:::task
        w4["Загрузить<br/>resume.embedding"]:::task
        w5{"Резюме<br/>загружено?"}:::gateway
        w6["Cosine top-N (N=10)<br/>по vacancies за 24h"]:::task
        w7{"Найдены<br/>вакансии?"}:::gateway
        w8["Сформировать сообщение<br/>по шаблону"]:::task
        w9{"Канал<br/>доставки?"}:::gateway
        w10["Отправить в Telegram"]:::task
        w11["Отправить email"]:::task
        w12["INSERT event_log<br/>(digest_dispatched)"]:::task
        w13(("Конец")):::event
    end

    subgraph NOTIF["📬 Альтернативные ветки"]
        n1["Пропустить.<br/>In-app уведомление:<br/>'Загрузите резюме'"]:::notif
        n2["Пропустить.<br/>event_log<br/>(digest_skipped)"]:::notif
    end

    subgraph ERR["⚠️ Обработка ошибок"]
        e1["TG chat blocked<br/>→ via_telegram=false<br/>→ email fallback"]:::error
        e2["SMTP error<br/>→ Celery retry × 3<br/>→ alert oncall"]:::error
        e3["Voyage timeout<br/>→ skip user в этом цикле<br/>→ retry в следующем"]:::error
    end

    s1 --> s2 --> w1 --> w2
    w2 -- "нет" --> w13
    w2 -- "да" --> w3 --> w4 --> w5
    w5 -- "нет" --> n1 --> w13
    w5 -- "да" --> w6 --> w7
    w7 -- "нет" --> n2 --> w13
    w7 -- "да" --> w8 --> w9
    w9 -- "Telegram only" --> w10
    w9 -- "Email only" --> w11
    w9 -- "оба" --> w10 & w11
    w10 -.->|"ошибка"| e1
    w11 -.->|"ошибка"| e2
    w6 -.->|"ошибка"| e3
    w10 --> w12
    w11 --> w12
    w12 --> w13
```

## Участники процесса

| Lane | Ответственность |
|---|---|
| **Celery Beat** | Запуск процесса по расписанию (09:00 МСК ежедневно, 08:00 МСК еженедельно по ПН) |
| **Celery Worker** | Скоринг и формирование сообщений, оркестрация доставки |
| **Telegram Bot** | Доставка сообщения пользователю через Bot API |
| **SMTP Provider** | Доставка email |
| **EventLog** | Аудит доставок для аналитики и расчёта SLA |

## Ключевые шаги

1. **Триггер по расписанию.** Cron-задача в Celery Beat запускается строго в 09:00 МСК (timezone-aware, не UTC).
2. **Батч пользователей.** Выборка пользователей с активной подпиской на дайджест дневной частоты, ограниченная сегментом `role = 'seeker'`.
3. **Цикл по пользователям.** Обработка идёт асинхронно, gather-семантикой по 20 пользователей за раз для контроля нагрузки на Voyage API.
4. **Скоринг.** Cosine similarity между `resume.embedding` и вакансиями за последние 24 часа. Если у вакансии нет embedding — она не участвует.
5. **Доставка.** Параллельно в TG и email, если оба канала включены.
6. **Логирование.** Каждая доставка пишется в `event_log` для расчёта delivery rate.

## SLA

| Метрика | Цель | Способ замера |
|---|---|---|
| Среднее время от триггера до доставки последнему пользователю | ≤ 15 минут (для 10 000 активных подписчиков) | Prometheus histogram `digest_delivery_seconds` |
| Delivery rate Telegram | ≥ 95% | `delivered / dispatched` за 24 часа |
| Delivery rate Email | ≥ 98% | `delivered / dispatched` за 24 часа |
| Доля пользователей без вакансий в выдаче | ≤ 5% | `digest_skipped (empty_results) / total_dispatched` |

## Точки отказа и retry-стратегия

| Шаг | Тип ошибки | Стратегия |
|---|---|---|
| Telegram send | `ChatBlockedError` / `UserDeactivated` | `digest_preference.via_telegram = false`, отправить только email |
| Telegram send | `RetryAfter` (rate-limit) | Exponential backoff, max 3 retries |
| Telegram send | `MessageTooLong` | Усечение по шаблону до 4096 символов + ссылка «ещё N вакансий на сайте» |
| SMTP send | Connection error / 5xx | Celery task retry, 3 попытки с интервалом 5 минут |
| SMTP send | Permanent bounce (550) | `digest_preference.via_email = false`, уведомить пользователя в UI |
| LLM (если используется в шаблоне) | Timeout | Деградация на чистый cosine (без LLM-обоснования в дайджесте) |
| Voyage (если переэмбеддинг резюме) | Timeout | Использовать stale embedding, флаг в логе |

## Метрики наблюдаемости (Prometheus)

| Метрика | Тип | Лейблы |
|---|---|---|
| `digest_dispatched_total` | counter | `frequency`, `channel` |
| `digest_delivery_seconds_bucket` | histogram | `channel` |
| `digest_delivery_failed_total` | counter | `channel`, `reason` |
| `digest_skipped_total` | counter | `reason` (`no_resume`, `empty_results`, `voyage_timeout`) |

## Алерты

- `delivery_rate < 90%` за 1 час → P2, в Slack-канал #oncall
- Общее время цикла `> 30 минут` → P3, в @oncall_bot
- `digest_skipped_total{reason='empty_results'} / total > 15%` за 7 дней → P3, на продакт-команду (проблема с релевантностью)

## Открытые вопросы

- Нужно ли «дайджест в выходные» отдельным сценарием или просто пауза?
- Каков upper bound батча на 1 worker — сейчас 20, есть ли смысл увеличивать с ростом базы?
