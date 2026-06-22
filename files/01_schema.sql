-- =============================================================
-- Content Writer Agent — PostgreSQL Schema
-- Supports: Mywall, Grynow (multi-tenant by website_id)
-- Requires: PostgreSQL 15+ with pgvector extension
-- =============================================================

-- Extensions
CREATE EXTENSION IF NOT EXISTS vector;           -- pgvector: similarity search on embeddings
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";      -- for UUID generation if needed later

-- =============================================================
-- ENUMS
-- =============================================================

CREATE TYPE seo_type_enum      AS ENUM ('on_page', 'off_page');
CREATE TYPE content_type_enum  AS ENUM ('blog', 'webpage', 'listicle');
CREATE TYPE blog_status_enum   AS ENUM ('existing', 'draft', 'under_review', 'approved', 'published', 'archived');
CREATE TYPE job_status_enum    AS ENUM ('pending', 'researching', 'writing', 'under_review', 'rework', 'approved', 'published');
CREATE TYPE decision_enum      AS ENUM ('approve', 'rework');

-- =============================================================
-- TABLE: websites
-- The two tenants. All other tables FK to this.
-- =============================================================

CREATE TABLE websites (
    id          SERIAL PRIMARY KEY,
    name        VARCHAR(100) NOT NULL UNIQUE,   -- 'Mywall', 'Grynow'
    domain      VARCHAR(255) NOT NULL,
    description TEXT,
    is_active   BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ     NOT NULL DEFAULT NOW()
);

-- =============================================================
-- TABLE: business_logic
-- All brand knowledge for each website. Chunked into logical
-- units by category so the RAG agent can retrieve the relevant
-- pieces rather than dumping the entire brand doc each time.
--
-- Categories (not enforced by DB, enforced by app):
--   brand_voice     → writing personality, preferred words, forbidden words
--   target_audience → ICP, demographics, pain points, desires
--   products        → product/service descriptions, features, pricing tiers
--   usp             → unique selling propositions, differentiators
--   competitors     → competitor names, positioning, what to avoid copying
--   tone_guide      → formality level, do's and don'ts
--   faq             → common questions + ideal answers to weave in
--   seo_guidelines  → preferred title structures, meta patterns, CTA phrases
-- =============================================================

CREATE TABLE business_logic (
    id          SERIAL PRIMARY KEY,
    website_id  INTEGER         NOT NULL REFERENCES websites(id) ON DELETE CASCADE,
    category    VARCHAR(50)     NOT NULL,
    title       VARCHAR(255)    NOT NULL,   -- short label, e.g. "Primary target audience"
    content     TEXT            NOT NULL,   -- the actual knowledge chunk
    embedding   vector(1536),              -- OpenAI ada-002 / text-embedding-3-small
    is_active   BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ     NOT NULL DEFAULT NOW()
);

-- =============================================================
-- TABLE: blogs
-- Stores both existing (imported) blogs and AI-generated ones.
-- The same table handles all content types (blog/webpage/listicle).
-- =============================================================

CREATE TABLE blogs (
    id              SERIAL PRIMARY KEY,
    website_id      INTEGER             NOT NULL REFERENCES websites(id) ON DELETE CASCADE,
    title           VARCHAR(500)        NOT NULL,
    slug            VARCHAR(500),
    content         TEXT,               -- full markdown or HTML content
    meta_description VARCHAR(320),
    content_type    content_type_enum   NOT NULL DEFAULT 'blog',
    seo_type        seo_type_enum,
    keywords        TEXT[],             -- keyword array, e.g. ARRAY['interior design', 'wall decor']
    word_count      INTEGER,
    status          blog_status_enum    NOT NULL DEFAULT 'draft',
    is_ai_generated BOOLEAN             NOT NULL DEFAULT FALSE,
    source_url      VARCHAR(500),       -- set when importing existing live blogs
    embedding       vector(1536),       -- for "similar content" RAG queries
    published_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ         NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ         NOT NULL DEFAULT NOW()
);

-- =============================================================
-- TABLE: internal_links
-- SEO-maintained URL map per website. The writing agent loads
-- all active links for the selected website and is instructed
-- to inject contextually relevant ones.
-- relevance_tags: helps the agent decide WHERE to inject the link
-- =============================================================

CREATE TABLE internal_links (
    id                  SERIAL PRIMARY KEY,
    website_id          INTEGER         NOT NULL REFERENCES websites(id) ON DELETE CASCADE,
    anchor_text         VARCHAR(255)    NOT NULL,
    url                 VARCHAR(500)    NOT NULL,
    target_page_title   VARCHAR(500),
    relevance_tags      TEXT[],         -- e.g. ARRAY['bedroom', 'wallpaper', 'trends']
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW()
);

-- =============================================================
-- TABLE: content_jobs
-- One row per SEO form submission. Tracks the full lifecycle of
-- a content piece through the n8n pipeline.
-- n8n_resume_webhook: the URL n8n generates for the Wait node —
--   the review email sends this to the SEO so clicking Approve
--   or Rework POSTs to it and resumes the workflow.
-- =============================================================

CREATE TABLE content_jobs (
    id                  SERIAL PRIMARY KEY,
    website_id          INTEGER             NOT NULL REFERENCES websites(id) ON DELETE CASCADE,
    blog_id             INTEGER             REFERENCES blogs(id) ON DELETE SET NULL,
    seo_type            seo_type_enum       NOT NULL,
    content_type        content_type_enum   NOT NULL,
    topic               VARCHAR(500)        NOT NULL,
    keywords            TEXT[],
    layout_brief        TEXT,               -- freeform layout / structural notes from SEO
    status              job_status_enum     NOT NULL DEFAULT 'pending',
    rework_count        INTEGER             NOT NULL DEFAULT 0,
    n8n_execution_id    VARCHAR(255),       -- links to the n8n execution for debugging
    n8n_resume_webhook  VARCHAR(500),       -- generated by n8n Wait node, sent in review email
    created_by          VARCHAR(255),       -- SEO's name or email
    created_at          TIMESTAMPTZ         NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ         NOT NULL DEFAULT NOW()
);

-- =============================================================
-- TABLE: seo_decisions
-- Audit trail of every approval or rework, including feedback
-- notes. The rework feedback is also passed back to the writing
-- agent as context so it doesn't repeat the same mistakes.
-- =============================================================

CREATE TABLE seo_decisions (
    id              SERIAL PRIMARY KEY,
    content_job_id  INTEGER         NOT NULL REFERENCES content_jobs(id) ON DELETE CASCADE,
    blog_id         INTEGER         REFERENCES blogs(id) ON DELETE SET NULL,
    decision        decision_enum   NOT NULL,
    feedback        TEXT,
    decided_by      VARCHAR(255),
    decided_at      TIMESTAMPTZ     NOT NULL DEFAULT NOW()
);

-- =============================================================
-- INDEXES — general
-- =============================================================

CREATE INDEX idx_business_logic_website     ON business_logic(website_id);
CREATE INDEX idx_business_logic_category    ON business_logic(website_id, category) WHERE is_active = TRUE;
CREATE INDEX idx_blogs_website_status       ON blogs(website_id, status);
CREATE INDEX idx_blogs_published            ON blogs(website_id, published_at DESC) WHERE status = 'published';
CREATE INDEX idx_internal_links_website     ON internal_links(website_id) WHERE is_active = TRUE;
CREATE INDEX idx_content_jobs_status        ON content_jobs(website_id, status);
CREATE INDEX idx_content_jobs_execution     ON content_jobs(n8n_execution_id) WHERE n8n_execution_id IS NOT NULL;
CREATE INDEX idx_seo_decisions_job          ON seo_decisions(content_job_id);

-- =============================================================
-- INDEXES — vector similarity (HNSW)
-- m=16 ef_construction=64 is a good starting point.
-- Increase ef_construction to 128+ for higher recall if needed.
-- Partial indexes (WHERE clause) keep the index lean.
-- =============================================================

CREATE INDEX idx_business_logic_embedding ON business_logic
    USING hnsw (embedding vector_cosine_ops)
    WITH (m = 16, ef_construction = 64)
    WHERE embedding IS NOT NULL AND is_active = TRUE;

CREATE INDEX idx_blogs_embedding ON blogs
    USING hnsw (embedding vector_cosine_ops)
    WITH (m = 16, ef_construction = 64)
    WHERE embedding IS NOT NULL AND status = 'published';

-- =============================================================
-- FUNCTION + TRIGGERS — auto-update updated_at
-- =============================================================

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_websites_updated_at
    BEFORE UPDATE ON websites
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_business_logic_updated_at
    BEFORE UPDATE ON business_logic
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_blogs_updated_at
    BEFORE UPDATE ON blogs
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_content_jobs_updated_at
    BEFORE UPDATE ON content_jobs
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
