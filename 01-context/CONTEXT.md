# Proshli — System Context (C4 Level 1)

## Цель документа

Зафиксировать границы продукта, акторов и внешние системы. Документ используется на старте проекта для согласования объёма с командой разработки и стейкхолдерами, а также при онбординге новых разработчиков и аналитиков.

## Диаграмма

```mermaid
flowchart TB
    seeker(["👤 Соискатель<br/><i>IT-специалист</i>"])
    employer(["🏢 Работодатель<br/><i>HR / тимлид</i>"])
    admin(["🛡️ Администратор<br/><i>модерация канала</i>"])

    subgraph proshli["<b>Proshli</b> — IT job-search SaaS"]
        web["Web<br/>Next.js"]
        api[("API<br/>FastAPI")]
        worker[("Celery Workers<br/>агрегация, скоринг, дайджесты")]
        bot["Telegram Bot<br/>Telethon"]
        db[("PostgreSQL 16<br/>+ pgvector")]
    end

    hh[("HH.ru<br/>REST API")]
    habr[("Habr Career<br/>scraping")]
    tg[("Telegram<br/>каналы + публикация")]
    claude[("Anthropic Claude<br/>LLM")]
    voyage[("Voyage AI<br/>embeddings 1024-d")]
    yk[("ЮKassa<br/>оплата подписок")]
    smtp[("Email Provider<br/>SMTP")]

    seeker -->|"поиск, отклик,<br/>чат, дайджесты"| web
    employer -->|"публикация вакансий"| web
    admin -->|"approve кандидатов<br/>в @proshli"| bot

    web --> api
    bot --> api
    api --> db
    worker --> db

    worker -->|"hourly"| hh
    worker -->|"hourly"| habr
    worker --> tg
    bot --> tg
    api --> claude
    worker --> claude
    api --> voyage
    api -->|"checkout"| yk
    yk -.->|"webhook<br/>payment.succeeded"| api
    worker --> smtp
```

## Актёры

| Актёр | Роль | Каналы взаимодействия |
|---|---|---|
| Соискатель | Ищет работу, ведёт kanban откликов | Web, Telegram-бот, Email |
| Работодатель | Размещает вакансии, смотрит аналитику | Web |
| Администратор | Модерирует публикации в канал [@proshli](https://t.me/proshli) | Telegram-бот (inline-кнопки) |

## Внешние системы

| Система | Назначение | Тип интеграции |
|---|---|---|
| HH.ru | Источник вакансий | REST API + OAuth |
| Habr Career | Источник вакансий | Web scraping (планируемая официальная API) |
| Telegram | Источник вакансий (каналы) + публикация | Bot API + Telethon (MTProto) |
| Anthropic Claude | Реранжирование, AI-чат, AI-редактор резюме | REST API |
| Voyage AI | Эмбеддинги резюме и вакансий | REST API |
| ЮKassa | Приём платежей и автопродление | REST API + Webhook |
| SMTP Provider | Доставка email-дайджестов | SMTP |

## Out of scope

- Видео-собеседования внутри платформы
- Интеграция с внутренними ATS работодателей
- Нативное мобильное приложение (на текущей стадии — только PWA)
- Финансовая отчётность и закрывающие документы (передаётся в ЮKassa)

## Допущения и ограничения

- HH.ru API имеет лимиты на количество запросов и не отдаёт полнотекстовое описание для всех типов вакансий — это компенсируется парсингом публичных страниц как fallback.
- Telegram-каналы добавляются вручную; модель monetization канала @proshli — органический рост через подбор контента.
- Voyage embeddings зависят от внешнего провайдера; в SLA продукта закладывается graceful degradation на keyword-search.
