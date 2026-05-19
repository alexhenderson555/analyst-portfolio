-- =============================================================================
-- Proshli — Analytical SQL Queries
-- =============================================================================
-- Назначение: типовые продуктовые и операционные запросы для дашбордов
--             и для разбора инцидентов с ингестом / доставкой.
-- Целевая БД: PostgreSQL 16
-- Автор:      А. Феськов (System Analyst)
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. DAU / WAU / MAU соискателей за последние 30 дней
-- -----------------------------------------------------------------------------
-- Используется для базовой ретеншн-аналитики.
-- Источник — event_log, заполняется middleware на каждом авторизованном запросе.
-- -----------------------------------------------------------------------------
WITH daily AS (
    SELECT
        date_trunc('day', el.ts)::date AS day,
        COUNT(DISTINCT el.user_id)     AS dau
    FROM event_log el
    JOIN users u ON u.id = el.user_id
    WHERE el.ts >= now() - interval '30 days'
      AND u.role = 'seeker'
    GROUP BY 1
)
SELECT
    day,
    dau,
    SUM(dau) OVER (
        ORDER BY day
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS wau_7d,
    SUM(dau) OVER (
        ORDER BY day
        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
    ) AS mau_30d
FROM daily
ORDER BY day DESC;


-- -----------------------------------------------------------------------------
-- 2. Конверсия Free → Pro по неделе регистрации (cohort funnel)
-- -----------------------------------------------------------------------------
-- Cohort определяется неделей регистрации.
-- Конверсия — оплата Pro/Employer в течение 30 дней после регистрации.
-- -----------------------------------------------------------------------------
WITH cohort AS (
    SELECT
        date_trunc('week', created_at)::date AS cohort_week,
        id                                    AS user_id,
        created_at
    FROM users
    WHERE role = 'seeker'
      AND created_at >= now() - interval '12 weeks'
),
paid AS (
    SELECT DISTINCT
        c.user_id,
        c.cohort_week
    FROM cohort c
    JOIN subscriptions s
      ON s.user_id   = c.user_id
     AND s.status    = 'active'
     AND s.plan_slug IN ('pro', 'employer')
     AND s.current_period_end >  c.created_at
     AND s.current_period_end <= c.created_at + interval '30 days'
)
SELECT
    c.cohort_week,
    COUNT(DISTINCT c.user_id) AS signups,
    COUNT(DISTINCT p.user_id) AS converted_within_30d,
    ROUND(
        100.0 * COUNT(DISTINCT p.user_id)
              / NULLIF(COUNT(DISTINCT c.user_id), 0),
        2
    ) AS conversion_pct
FROM cohort c
LEFT JOIN paid p USING (user_id, cohort_week)
GROUP BY c.cohort_week
ORDER BY c.cohort_week DESC;


-- -----------------------------------------------------------------------------
-- 3. Топ-20 самых востребованных навыков среди новых вакансий за 7 дней
-- -----------------------------------------------------------------------------
-- Источник: vacancies.parsed_skills (jsonb массив строк).
-- Используется для редакционных обзоров и контент-маркетинга в TG-канале.
-- -----------------------------------------------------------------------------
SELECT
    skill,
    COUNT(*) AS vacancy_count
FROM vacancies v,
     LATERAL jsonb_array_elements_text(v.parsed_skills) AS skill
WHERE v.published_at >= now() - interval '7 days'
GROUP BY skill
ORDER BY vacancy_count DESC
LIMIT 20;


-- -----------------------------------------------------------------------------
-- 4. Воронка пользователя: signup → resume → application → interview
-- -----------------------------------------------------------------------------
-- Возвращает абсолютные значения и pass-rate каждого шага воронки
-- по когорте регистраций за последние 30 дней.
-- -----------------------------------------------------------------------------
WITH signups AS (
    SELECT id AS user_id
    FROM users
    WHERE role = 'seeker'
      AND created_at >= now() - interval '30 days'
),
with_resume AS (
    SELECT DISTINCT user_id
    FROM resumes
    WHERE user_id IN (SELECT user_id FROM signups)
),
with_application AS (
    SELECT DISTINCT user_id
    FROM vacancy_applications
    WHERE status IN ('applied', 'interview', 'offer')
      AND user_id IN (SELECT user_id FROM signups)
),
with_interview AS (
    SELECT DISTINCT user_id
    FROM vacancy_applications
    WHERE status IN ('interview', 'offer')
      AND user_id IN (SELECT user_id FROM signups)
)
SELECT 'signup'            AS step,
       (SELECT COUNT(*) FROM signups)         AS users,
       100.0                                  AS pct_of_signup
UNION ALL
SELECT 'uploaded_resume',
       (SELECT COUNT(*) FROM with_resume),
       ROUND(100.0 * (SELECT COUNT(*) FROM with_resume)
                   / NULLIF((SELECT COUNT(*) FROM signups), 0), 2)
UNION ALL
SELECT 'applied',
       (SELECT COUNT(*) FROM with_application),
       ROUND(100.0 * (SELECT COUNT(*) FROM with_application)
                   / NULLIF((SELECT COUNT(*) FROM signups), 0), 2)
UNION ALL
SELECT 'interview_or_offer',
       (SELECT COUNT(*) FROM with_interview),
       ROUND(100.0 * (SELECT COUNT(*) FROM with_interview)
                   / NULLIF((SELECT COUNT(*) FROM signups), 0), 2);


-- -----------------------------------------------------------------------------
-- 5. Качество ингеста: дубликаты и невалидные вакансии за сутки
-- -----------------------------------------------------------------------------
-- Используется для мониторинга Celery-агрегатора.
-- Если доля дублей или пустых обязательных полей растёт — алерт инженеру.
-- -----------------------------------------------------------------------------
SELECT
    source,
    COUNT(*)                                              AS total_ingested_24h,
    COUNT(*) FILTER (WHERE salary_from IS NULL
                       AND salary_to   IS NULL)           AS no_salary,
    COUNT(*) FILTER (WHERE parsed_skills IS NULL
                       OR  jsonb_array_length(parsed_skills) = 0)
                                                          AS no_skills,
    COUNT(*) FILTER (WHERE embedding IS NULL)             AS no_embedding,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE embedding IS NULL)
              / NULLIF(COUNT(*), 0),
        2
    )                                                     AS pct_no_embedding
FROM vacancies
WHERE published_at >= now() - interval '24 hours'
GROUP BY source
ORDER BY total_ingested_24h DESC;


-- -----------------------------------------------------------------------------
-- 6. Эффективность LLM-реранкера: распределение match_score по дням
-- -----------------------------------------------------------------------------
-- Сравнение распределения match_score по результатам реранкинга для
-- обоснования ROI вызовов Claude.
-- -----------------------------------------------------------------------------
SELECT
    date_trunc('day', cached_at)::date           AS day,
    COUNT(*)                                     AS scorings,
    ROUND(AVG(rerank_score)::numeric, 3)         AS avg_score,
    ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY rerank_score)::numeric, 3) AS median_score,
    ROUND(percentile_cont(0.9) WITHIN GROUP (ORDER BY rerank_score)::numeric, 3) AS p90_score
FROM match_reasoning
WHERE cached_at >= now() - interval '14 days'
  AND model     = 'claude-opus-4-7'
GROUP BY 1
ORDER BY 1 DESC;


-- -----------------------------------------------------------------------------
-- 7. Доставляемость дайджестов: % успешных доставок по каналу
-- -----------------------------------------------------------------------------
-- Источник: event_log с событиями digest_dispatched и digest_failed.
-- Цель SLA: TG ≥ 95%, email ≥ 98%.
-- -----------------------------------------------------------------------------
SELECT
    date_trunc('day', ts)::date AS day,
    meta ->> 'channel'          AS channel,
    COUNT(*) FILTER (WHERE event = 'digest_dispatched') AS dispatched,
    COUNT(*) FILTER (WHERE event = 'digest_failed')     AS failed,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE event = 'digest_dispatched')
              / NULLIF(COUNT(*), 0),
        2
    ) AS delivery_rate_pct
FROM event_log
WHERE event IN ('digest_dispatched', 'digest_failed')
  AND ts >= now() - interval '14 days'
GROUP BY 1, 2
ORDER BY day DESC, channel;


-- -----------------------------------------------------------------------------
-- 8. Поведение Pro-пользователей: использование семантического поиска
-- -----------------------------------------------------------------------------
-- Сколько Pro-пользователей реально пользуются ключевой фичей подписки.
-- Если доля низкая — гипотеза о фиче, которую нужно перепридумать или продвигать.
-- -----------------------------------------------------------------------------
WITH pro_users AS (
    SELECT user_id
    FROM subscriptions
    WHERE status                = 'active'
      AND plan_slug              = 'pro'
      AND current_period_end > now()
),
semantic_users AS (
    SELECT DISTINCT user_id
    FROM event_log
    WHERE event = 'semantic_search_executed'
      AND ts   >= now() - interval '7 days'
      AND user_id IN (SELECT user_id FROM pro_users)
)
SELECT
    (SELECT COUNT(*) FROM pro_users)                AS total_pro,
    (SELECT COUNT(*) FROM semantic_users)           AS active_semantic_7d,
    ROUND(
        100.0 * (SELECT COUNT(*) FROM semantic_users)
              / NULLIF((SELECT COUNT(*) FROM pro_users), 0),
        2
    )                                               AS feature_adoption_pct;
