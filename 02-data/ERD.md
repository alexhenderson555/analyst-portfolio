# Proshli — Entity Relationship Diagram

## Цель документа

Описать ключевые сущности предметной области и их связи. Документ используется при согласовании модели данных между backend, frontend и аналитиком, а также как референс для написания миграций и SQL-запросов аналитики.

## Диаграмма

```mermaid
erDiagram
    USER ||--o| SEEKER_PROFILE : has
    USER ||--o| EMPLOYER_PROFILE : has
    USER ||--o{ RESUME : owns
    USER ||--o{ RESUME_VERSION : drafts
    USER ||--o{ VACANCY_APPLICATION : tracks
    USER ||--o| SUBSCRIPTION : has
    USER ||--o| DIGEST_PREFERENCE : configures
    USER ||--o{ EVENT_LOG : generates

    PLAN ||--o{ SUBSCRIPTION : "purchased as"

    VACANCY ||--o{ VACANCY_APPLICATION : "applied to"
    RESUME ||--o{ MATCH_REASONING : "scored against"
    VACANCY ||--o{ MATCH_REASONING : "scored against"
    VACANCY ||--o{ PUBLICATION_QUEUE_ITEM : "queued for"
    VACANCY ||--o{ CHANNEL_CANDIDATE : "promoted as"

    USER {
        uuid id PK
        string email UK
        string password_hash
        enum role "seeker | employer | admin"
        timestamp created_at
    }

    SEEKER_PROFILE {
        uuid user_id PK_FK
        string full_name
        string target_role
        int experience_years
        string location
    }

    EMPLOYER_PROFILE {
        uuid user_id PK_FK
        string company_name
        string inn
        string industry
    }

    RESUME {
        uuid id PK
        uuid user_id FK
        text raw_text
        jsonb parsed_skills
        vector embedding "pgvector(1024)"
        timestamp updated_at
    }

    RESUME_VERSION {
        uuid id PK
        uuid user_id FK
        string name
        string target_role
        jsonb content_json
        timestamp created_at
    }

    VACANCY {
        uuid id PK
        string source "hh | habr | tg | corp"
        string external_id
        string title
        string company
        string location
        int salary_from
        int salary_to
        jsonb parsed_skills
        text ai_summary
        bool is_promoted
        vector embedding "pgvector(1024)"
        timestamp published_at
    }

    VACANCY_APPLICATION {
        uuid id PK
        uuid user_id FK
        uuid vacancy_id FK
        enum status "saved|applied|interview|offer|rejected"
        text notes
        timestamp updated_at
    }

    PLAN {
        string slug PK "free | pro | employer"
        int price_rub
        int ai_daily_limit
        bool semantic_search
        string digest_frequency
    }

    SUBSCRIPTION {
        uuid id PK
        uuid user_id FK
        string plan_slug FK
        enum status "pending|active|past_due|canceled"
        timestamp current_period_end
        string yookassa_payment_method_id
    }

    DIGEST_PREFERENCE {
        uuid user_id PK_FK
        enum frequency "daily | weekly"
        bool via_telegram
        bool via_email
        string telegram_chat_id
    }

    MATCH_REASONING {
        uuid id PK
        uuid resume_id FK
        uuid vacancy_id FK
        float rerank_score
        text reasoning_ru
        text reasoning_en
        string model
        timestamp cached_at
    }

    PUBLICATION_QUEUE_ITEM {
        uuid id PK
        uuid vacancy_id FK
        enum target "group | channel"
        int topic_id
        enum status "pending | published | failed"
        text rendered_text
        timestamp queued_at
    }

    CHANNEL_CANDIDATE {
        uuid id PK
        uuid vacancy_id FK
        date batch_date
        float score
        enum status "pending | approved | rejected"
    }

    EVENT_LOG {
        bigserial id PK
        uuid user_id FK
        uuid session_id
        string event
        string target_kind
        uuid target_id
        jsonb meta
        timestamp ts
    }
```

## Ключевые решения по модели

| Решение | Обоснование |
|---|---|
| `RESUME.embedding`, `VACANCY.embedding` — `pgvector(1024)` | Семантический поиск через cosine similarity без отдельного векторного хранилища |
| `MATCH_REASONING` как кэш LLM | LLM-реранкирование дорогое; ключ `(resume_id, vacancy_id)` инвалидируется при изменении резюме |
| `SUBSCRIPTION.yookassa_payment_method_id` | Хранится для автопродления — необходимо учитывать в PCI-аудите |
| Отдельная `EVENT_LOG` | Изоляция аналитики от транзакционной модели; планируется партиционирование по `ts` (daily) |
| Unique `VACANCY (source, external_id)` | Дедупликация при агрегации из нескольких источников |
| `RESUME` ↔ `RESUME_VERSION` | `RESUME` — рабочая копия (с эмбеддингом), `RESUME_VERSION` — драфты в редакторе резюме без эмбеддинга |

## Индексы

| Таблица | Индекс | Цель |
|---|---|---|
| `vacancies` | `(source, external_id)` UNIQUE | Дедуп |
| `vacancies` | `(published_at DESC)` | Сортировка по свежести |
| `vacancies` | `embedding` ivfflat (vector_cosine_ops) | Семантический поиск |
| `vacancy_applications` | `(user_id, status)` | Канбан-доска пользователя |
| `event_log` | `(user_id, ts DESC)` | История действий |
| `event_log` | `(event, ts DESC)` | Продуктовая аналитика |
| `match_reasoning` | `(resume_id, vacancy_id)` UNIQUE | Кэш |

## Открытые вопросы

- Хранить ли историю смены тарифа (`subscription_history`) или достаточно текущего состояния? — обсудить со стейкхолдером по биллингу.
- Где партиционировать `event_log` — по `ts` (daily) или `user_id` (hash)? Зависит от паттерна запросов аналитики, нужны замеры на нагрузке.
- Нужно ли soft-delete на `vacancies` или достаточно `is_active` флага?
