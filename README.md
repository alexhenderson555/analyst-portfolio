# Proshli — Analyst Portfolio

Портфолио системного аналитика на материале реального pet-проекта **Proshli** ([proshli.ru](https://proshli.ru)) — премиум job-search SaaS для русскоязычных IT-специалистов.

Продукт агрегирует вакансии из HH.ru, Habr Career, Telegram-каналов и корпоративных сайтов, ранжирует их под резюме пользователя через эмбеддинги + LLM-реранкер и доставляет персональные дайджесты в Telegram/email.

В этом репозитории собраны артефакты, которые я производил по ходу анализа и проектирования отдельных функций.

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

## Контакты

**Феськов Алексей Сергеевич** · System Analyst
Telegram: [@alexhenderson](https://t.me/alexhenderson) · alexeyfeskov555@gmail.com
