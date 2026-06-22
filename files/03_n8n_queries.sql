-- =============================================================
-- n8n Query Reference
-- Copy these into n8n's Execute Query (Postgres) nodes.
-- Parameters use $1, $2 notation — map them from n8n expressions.
-- =============================================================


-- -----------------------------------------------
-- STEP 1: Orchestrator — resolve website_id
-- Node: Postgres (Execute Query)
-- Input:  {{ $json.website_name }}   e.g. "Mywall"
-- Output: website_id used in all downstream queries
-- -----------------------------------------------
SELECT id AS website_id, name, domain, description
FROM websites
WHERE name = $1 AND is_active = TRUE;


-- -----------------------------------------------
-- STEP 2: Orchestrator — create content job
-- Node: Postgres (Execute Query)
-- Call this immediately after resolving website_id.
-- Gives you a job_id to track the whole pipeline.
-- $1  website_id
-- $2  seo_type        ('on_page' | 'off_page')
-- $3  content_type    ('blog' | 'webpage' | 'listicle')
-- $4  topic
-- $5  keywords[]      e.g. ARRAY['interior design', 'bedroom']
-- $6  layout_brief
-- $7  created_by      SEO's name/email
-- -----------------------------------------------
INSERT INTO content_jobs
    (website_id, seo_type, content_type, topic, keywords, layout_brief, created_by, status)
VALUES
    ($1, $2::seo_type_enum, $3::content_type_enum, $4, $5, $6, $7, 'researching')
RETURNING id AS job_id;


-- -----------------------------------------------
-- STEP 3a: Knowledge Graph agent — full RAG fetch
-- Node: Postgres (Execute Query)
-- Loads all active business logic for the website.
-- Pass into the AI Agent's system prompt as context.
-- $1  website_id
-- -----------------------------------------------
SELECT
    category,
    title,
    content
FROM business_logic
WHERE website_id = $1
  AND is_active = TRUE
ORDER BY category, id;


-- -----------------------------------------------
-- STEP 3b: Knowledge Graph agent — vector similarity search
-- Node: Postgres (Execute Query)  ← run AFTER embedding the topic
-- Use this to retrieve the MOST relevant chunks for a given query.
-- $1  query_embedding (vector)  — embed the topic/keywords first
--                                 using n8n's OpenAI Embeddings node,
--                                 then pass as {{ $json.embedding }}
-- $2  website_id
-- $3  result limit (try 8–12)
-- -----------------------------------------------
SELECT
    category,
    title,
    content,
    1 - (embedding <=> $1::vector) AS similarity
FROM business_logic
WHERE website_id = $2
  AND is_active = TRUE
  AND embedding IS NOT NULL
ORDER BY embedding <=> $1::vector
LIMIT $3;


-- -----------------------------------------------
-- STEP 3c: Competitor research — existing blogs on topic
-- Pulls published blogs from the same website for style
-- reference and to avoid topic duplication.
-- $1  website_id
-- $2  query_embedding
-- $3  similarity threshold (try 0.75)
-- -----------------------------------------------
SELECT
    title,
    slug,
    keywords,
    word_count,
    LEFT(content, 500) AS content_preview,
    1 - (embedding <=> $2::vector) AS similarity
FROM blogs
WHERE website_id = $1
  AND status = 'published'
  AND embedding IS NOT NULL
  AND 1 - (embedding <=> $2::vector) >= $3
ORDER BY embedding <=> $2::vector
LIMIT 5;


-- -----------------------------------------------
-- STEP 4: Writing agent — fetch internal link map
-- Node: Postgres (Execute Query)
-- Returns all active links for the website.
-- The writing agent injects contextually relevant ones.
-- $1  website_id
-- -----------------------------------------------
SELECT
    anchor_text,
    url,
    target_page_title,
    relevance_tags
FROM internal_links
WHERE website_id = $1
  AND is_active = TRUE
ORDER BY anchor_text;


-- -----------------------------------------------
-- STEP 5: Writing agent — save draft blog
-- Node: Postgres (Execute Query)
-- Called once the writing agent has produced the content.
-- Returns the blog_id to attach to the content job.
-- $1  website_id
-- $2  title
-- $3  content (full markdown)
-- $4  meta_description
-- $5  content_type
-- $6  seo_type
-- $7  keywords[]
-- $8  word_count
-- $9  job_id (content_jobs.id)
-- -----------------------------------------------
WITH new_blog AS (
    INSERT INTO blogs
        (website_id, title, content, meta_description,
         content_type, seo_type, keywords, word_count,
         status, is_ai_generated)
    VALUES
        ($1, $2, $3, $4,
         $5::content_type_enum, $6::seo_type_enum, $7, $8,
         'under_review', TRUE)
    RETURNING id
)
UPDATE content_jobs
SET
    blog_id  = (SELECT id FROM new_blog),
    status   = 'under_review'
WHERE id = $9
RETURNING blog_id, id AS job_id;


-- -----------------------------------------------
-- STEP 5b: Store the resume webhook URL
-- Node: Postgres (Execute Query)
-- After the Wait node is set up, store its webhook URL
-- so the review email can include it.
-- $1  resume_webhook_url
-- $2  n8n_execution_id
-- $3  job_id
-- -----------------------------------------------
UPDATE content_jobs
SET n8n_resume_webhook = $1,
    n8n_execution_id   = $2
WHERE id = $3;


-- -----------------------------------------------
-- STEP 6: SEO review — log the decision
-- Node: Postgres (Execute Query)
-- Called when the SEO clicks Approve or Rework in the email.
-- $1  job_id
-- $2  blog_id
-- $3  decision  ('approve' | 'rework')
-- $4  feedback  (null if approved, notes if rework)
-- $5  decided_by
-- -----------------------------------------------
INSERT INTO seo_decisions (content_job_id, blog_id, decision, feedback, decided_by)
VALUES ($1, $2, $3::decision_enum, $4, $5)
RETURNING id;


-- -----------------------------------------------
-- STEP 7a: On APPROVE — mark blog as approved
-- $1  blog_id
-- $2  job_id
-- -----------------------------------------------
UPDATE blogs        SET status = 'approved'  WHERE id = $1;
UPDATE content_jobs SET status = 'approved'  WHERE id = $2;


-- -----------------------------------------------
-- STEP 7b: On REWORK — increment rework counter
-- Returns rework_count so the orchestrator can decide
-- whether to allow another loop or escalate (e.g. cap at 3).
-- $1  job_id
-- -----------------------------------------------
UPDATE content_jobs
SET status       = 'rework',
    rework_count = rework_count + 1
WHERE id = $1
RETURNING rework_count;


-- -----------------------------------------------
-- STEP 7c: Rework — fetch all prior feedback for job
-- Pass this full history to the writing agent on rework
-- so it doesn't repeat already-flagged mistakes.
-- $1  job_id
-- -----------------------------------------------
SELECT
    d.decision,
    d.feedback,
    d.decided_by,
    d.decided_at
FROM seo_decisions d
WHERE d.content_job_id = $1
ORDER BY d.decided_at ASC;


-- -----------------------------------------------
-- STEP 8: On PUBLISH — mark as published
-- Called after the GitHub push succeeds.
-- $1  blog_id
-- $2  job_id
-- -----------------------------------------------
UPDATE blogs
SET status       = 'published',
    published_at = NOW()
WHERE id = $1;

UPDATE content_jobs
SET status = 'published'
WHERE id = $2;


-- -----------------------------------------------
-- UTILITY: Embed and store business logic
-- Run this outside the main pipeline when you add/update
-- business logic entries. Uses the OpenAI Embeddings node
-- in a separate n8n maintenance workflow.
-- $1  embedding (vector)
-- $2  business_logic.id
-- -----------------------------------------------
UPDATE business_logic
SET embedding = $1::vector
WHERE id = $2;

-- Same pattern for existing blogs after import:
UPDATE blogs
SET embedding = $1::vector
WHERE id = $2;


-- -----------------------------------------------
-- MONITORING: Job status overview
-- Useful for an n8n dashboard workflow or manual check.
-- -----------------------------------------------
SELECT
    w.name          AS website,
    cj.status,
    COUNT(*)        AS count
FROM content_jobs cj
JOIN websites w ON w.id = cj.website_id
GROUP BY w.name, cj.status
ORDER BY w.name, cj.status;
