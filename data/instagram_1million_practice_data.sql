-- Synthetic Instagram-style practice dataset
-- Adds approximately 1,011,000 rows across the 9 existing public tables.
-- Run this in pgAdmin Query Tool against the "instagram" database.
-- It ADDS rows; it does not delete existing records.
-- Uses short text values to avoid VARCHAR(20) overflow.

BEGIN;

-- 1) USERS: 10,000 new users
WITH base AS (
    SELECT COALESCE(MAX(id), 0)::bigint AS max_id FROM public.users
)
INSERT INTO public.users
    (created_at, updated_at, user_name, bio, status, phone, email_id, password, avatar)
SELECT
    CURRENT_TIMESTAMP - (g % 365) * INTERVAL '1 day',
    CURRENT_TIMESTAMP,
    'u' || (base.max_id + g)::text,
    'Demo user',
    'active',
    NULL,
    'u' || (base.max_id + g)::text || '@x.co',
    'demo_hash',
    'demo.png'
FROM base
CROSS JOIN generate_series(1, 10000) AS s(g);

-- 2) POSTS: 100,000 new posts
WITH base AS (
    SELECT COALESCE(MAX(id), 0)::bigint AS max_id FROM public.posts
),
u AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.users
)
INSERT INTO public.posts
    (created_at, updated_at, url, user_id, caption, lat, lon)
SELECT
    CURRENT_TIMESTAMP - (g % 365) * INTERVAL '1 day',
    CURRENT_TIMESTAMP,
    'p' || (base.max_id + g)::text,
    u.ids[1 + ((g - 1) % cardinality(u.ids))],
    'Demo post',
    (12.0 + ((g % 1000)::real / 10000)),
    (77.0 + ((g % 1000)::real / 10000))
FROM base
CROSS JOIN u
CROSS JOIN generate_series(1, 100000) AS s(g);

-- 3) COMMENTS: 300,000 new comments
WITH p AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.posts
),
u AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.users
)
INSERT INTO public.comments
    (created_at, updated_at, user_id, post_id, contents)
SELECT
    CURRENT_TIMESTAMP - (g % 365) * INTERVAL '1 day',
    CURRENT_TIMESTAMP,
    u.ids[1 + ((g - 1) % cardinality(u.ids))],
    p.ids[1 + ((g - 1) % cardinality(p.ids))],
    'Sample comment'
FROM p
CROSS JOIN u
CROSS JOIN generate_series(1, 300000) AS s(g);

-- 4) FOLLOWERS: 200,000 relationships
-- The generated leader/follower pairs are distinct within this batch.
WITH u AS (
    SELECT array_agg(id ORDER BY id) AS ids,
           cardinality(array_agg(id ORDER BY id)) AS n
    FROM public.users
)
INSERT INTO public.followers (created_at, leader_id, follower_id)
SELECT
    CURRENT_TIMESTAMP - (g % 365) * INTERVAL '1 day',
    u.ids[1 + (((g - 1) / (u.n - 1)) % u.n)],
    u.ids[1 + ((((g - 1) / (u.n - 1)) + 1 + ((g - 1) % (u.n - 1))) % u.n)]
FROM u
CROSS JOIN generate_series(1, 200000) AS s(g);

-- 5) LIKES: 300,000 rows; comment_id is populated because it is NOT NULL.
WITH p AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.posts
),
u AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.users
),
c AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.comments
)
INSERT INTO public.likes (created_at, user_id, post_id, comment_id)
SELECT
    CURRENT_TIMESTAMP - (g % 365) * INTERVAL '1 day',
    u.ids[1 + (((g - 1) / 100000) % cardinality(u.ids))],
    p.ids[1 + ((g - 1) % cardinality(p.ids))],
    c.ids[1 + ((g - 1) % cardinality(c.ids))]
FROM p
CROSS JOIN u
CROSS JOIN c
CROSS JOIN generate_series(1, 300000) AS s(g);

-- 6) HASHTAGS: 1,000 new hashtags
WITH base AS (
    SELECT COALESCE(MAX(id), 0)::bigint AS max_id FROM public.hastags
)
INSERT INTO public.hastags (created_at, title)
SELECT CURRENT_TIMESTAMP, 'tag' || (base.max_id + g)::text
FROM base
CROSS JOIN generate_series(1, 1000) AS s(g);

-- 7) HASHTAGS_POSTS: 50,000 post links
WITH p AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.posts
)
INSERT INTO public.hastags_posts (post_id, created_at)
SELECT
    p.ids[1 + ((g - 1) % cardinality(p.ids))],
    CURRENT_TIMESTAMP - (g % 365) * INTERVAL '1 day'
FROM p
CROSS JOIN generate_series(1, 50000) AS s(g);

-- 8) CAPTION_TAGS: 25,000 rows
WITH p AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.posts
),
u AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.users
)
INSERT INTO public.caption_tags (post_id, user_id, created_at)
SELECT
    p.ids[1 + ((g - 1) % cardinality(p.ids))],
    u.ids[1 + ((g - 1) % cardinality(u.ids))],
    CURRENT_TIMESTAMP - (g % 365) * INTERVAL '1 day'
FROM p
CROSS JOIN u
CROSS JOIN generate_series(1, 25000) AS s(g);

-- 9) POST_TAGS: 25,000 rows
WITH p AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.posts
),
u AS (
    SELECT array_agg(id ORDER BY id) AS ids FROM public.users
)
INSERT INTO public.post_tags
    (created_at, updated_at, post_id, user_id, lat, lon)
SELECT
    CURRENT_TIMESTAMP - (g % 365) * INTERVAL '1 day',
    CURRENT_TIMESTAMP,
    p.ids[1 + ((g - 1) % cardinality(p.ids))],
    u.ids[1 + ((g - 1) % cardinality(u.ids))],
    (12.0 + ((g % 1000)::real / 10000)),
    (77.0 + ((g % 1000)::real / 10000))
FROM p
CROSS JOIN u
CROSS JOIN generate_series(1, 25000) AS s(g);

-- Synchronize serial sequences with the largest IDs.
SELECT setval(pg_get_serial_sequence('public.users', 'id'),
              COALESCE((SELECT MAX(id) FROM public.users), 1), true);
SELECT setval(pg_get_serial_sequence('public.posts', 'id'),
              COALESCE((SELECT MAX(id) FROM public.posts), 1), true);
SELECT setval(pg_get_serial_sequence('public.comments', 'id'),
              COALESCE((SELECT MAX(id) FROM public.comments), 1), true);
SELECT setval(pg_get_serial_sequence('public.followers', 'id'),
              COALESCE((SELECT MAX(id) FROM public.followers), 1), true);
SELECT setval(pg_get_serial_sequence('public.likes', 'id'),
              COALESCE((SELECT MAX(id) FROM public.likes), 1), true);
SELECT setval(pg_get_serial_sequence('public.hastags', 'id'),
              COALESCE((SELECT MAX(id) FROM public.hastags), 1), true);
SELECT setval(pg_get_serial_sequence('public.hastags_posts', 'id'),
              COALESCE((SELECT MAX(id) FROM public.hastags_posts), 1), true);
SELECT setval(pg_get_serial_sequence('public.caption_tags', 'id'),
              COALESCE((SELECT MAX(id) FROM public.caption_tags), 1), true);
SELECT setval(pg_get_serial_sequence('public.post_tags', 'id'),
              COALESCE((SELECT MAX(id) FROM public.post_tags), 1), true);

COMMIT;

-- Verify the resulting row counts.
SELECT 'users' AS table_name, COUNT(*) FROM public.users
UNION ALL SELECT 'posts', COUNT(*) FROM public.posts
UNION ALL SELECT 'comments', COUNT(*) FROM public.comments
UNION ALL SELECT 'followers', COUNT(*) FROM public.followers
UNION ALL SELECT 'likes', COUNT(*) FROM public.likes
UNION ALL SELECT 'hastags', COUNT(*) FROM public.hastags
UNION ALL SELECT 'hastags_posts', COUNT(*) FROM public.hastags_posts
UNION ALL SELECT 'caption_tags', COUNT(*) FROM public.caption_tags
UNION ALL SELECT 'post_tags', COUNT(*) FROM public.post_tags;
