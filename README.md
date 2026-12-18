# Сервис поиска работы · Портфолио системного аналитика

Как сервис подбирает вакансии под резюме и доставляет персональный дайджест. Здесь можно проследить путь от пользовательского сценария до данных, контракта API и критериев приёмки.

[Интерактивный обзор](https://alexeyfeskov.cv/#work/analyst-portfolio) · [Разбор решений](08-cases/CASES.md)

<img src="https://alexeyfeskov.cv/images/shots/analyst-portfolio-01-erd.webp" width="820" alt="Модель данных сервиса поиска вакансий">

## Маршрут для первого знакомства

1. [Границы системы](01-context/CONTEXT.md) и внешние сервисы.
2. [Доставка дайджеста](04-bpmn/DIGEST_PROCESS.md) и [диалог с ИИ](05-sequence/AI_CHAT.md).
3. [Требования к поиску](06-srs/SEMANTIC_SEARCH_SRS.md), [модель данных](02-data/ERD.md) и [API](07-api/openapi-fragment.yaml).

## Стек продукта (для контекста)

**Backend:** FastAPI · SQLAlchemy 2.0 (async) · PostgreSQL 16 + pgvector · Redis · Celery · Alembic
**Frontend:** Next.js 16 · React 19 · Tailwind v4 · next-intl · shadcn/ui
**LLM / AI:** Anthropic Claude (tool-use, reranking, AI-редактор резюме) · Voyage embeddings (1024-d)
**Интеграции:** HH.ru API · Habr Career · Telegram (Telethon) · ЮKassa
**Observability:** structlog · Sentry · Prometheus

## Состав портфолио

| # | Артефакт | Нотация | Файл |
|---|---|---|---|
| 1 | System Context Diagram | C4 Level 1 (Mermaid) | [01-context/CONTEXT.md](01-context/CONTEXT.md) |
| 2 | Entity Relationship Diagram | Mermaid ERD | [02-data/ERD.md](02-data/ERD.md) |
| 3a | Use Case Diagram | UML | [03-usecase/USE_CASE.md](03-usecase/USE_CASE.md) |
| 3b | User Stories | INVEST + AC | [03-usecase/USER_STORIES.md](03-usecase/USER_STORIES.md) |
| 4 | BPMN: «Доставка персонального дайджеста» | BPMN-swimlanes | [04-bpmn/DIGEST_PROCESS.md](04-bpmn/DIGEST_PROCESS.md) |
| 5 | UML Sequence: «AI-чат с tool-use фильтрацией» | UML Sequence | [05-sequence/AI_CHAT.md](05-sequence/AI_CHAT.md) |
| 6 | SRS: «Семантический поиск вакансий (Pro)» | functional spec + AC | [06-srs/SEMANTIC_SEARCH_SRS.md](06-srs/SEMANTIC_SEARCH_SRS.md) |
| 7a | API-контракт (фрагмент) | OpenAPI 3.1 | [07-api/openapi-fragment.yaml](07-api/openapi-fragment.yaml) |
| 7b | Аналитические SQL-запросы | PostgreSQL | [07-api/analytics-queries.sql](07-api/analytics-queries.sql) |
| 8 | Case Studies | Problem → Decision → Outcome | [08-cases/CASES.md](08-cases/CASES.md) |

## Как читать

Каждый артефакт самодостаточен и снабжён разделом «Цель документа», чтобы было ясно, в какой ситуации он используется. Диаграммы написаны на Mermaid и рендерятся прямо на GitHub без внешних инструментов.


[Алексей Феськов](https://alexeyfeskov.cv/) · [Telegram](https://t.me/alexhenderson) · [Email](mailto:hello@alhe.me)
