-- =============================================================
-- Seed Data
-- Run AFTER 01_schema.sql
-- Fill in the content column for each business_logic row —
-- these are scaffolded templates, not real copy.
-- =============================================================

-- Websites
INSERT INTO websites (name, domain, description) VALUES
    ('Mywall',  'mywall.in',  'Interior design and wall decor platform'),
    ('Grynow',  'grynow.in',  'Influencer marketing and creator economy platform');


-- =============================================================
-- MYWALL — business logic template
-- website_id = 1 (Mywall)
-- Replace placeholder text with real brand content.
-- =============================================================

INSERT INTO business_logic (website_id, category, title, content) VALUES

(1, 'brand_voice',
 'Core brand personality',
 'TODO: Describe Mywall''s brand personality in 3–5 adjectives and what that means in writing. E.g. "warm, aspirational, accessible" — not corporate, not too casual. First-person plural ("we"), contractions OK.'),

(1, 'brand_voice',
 'Preferred and forbidden words',
 'TODO: List words Mywall prefers (e.g. "transform", "elevate", "curate") and words to avoid (e.g. "cheap", "basic", "just"). Include any product names that must be spelled a specific way.'),

(1, 'target_audience',
 'Primary audience — homeowners',
 'TODO: Demographics, psychographics, decision triggers. E.g. "Urban homeowners aged 27–45, renting or recently bought their first home, motivated by wanting their space to feel intentional without spending on full renovation."'),

(1, 'target_audience',
 'Secondary audience — interior designers',
 'TODO: Describe the trade buyer / professional persona if applicable.'),

(1, 'products',
 'Product catalogue overview',
 'TODO: High-level description of Mywall''s product range — wallpapers, wall panels, murals, etc. List main SKU categories, price range positioning (affordable / mid / premium), and key differentiators vs generic stores.'),

(1, 'usp',
 'Unique selling propositions',
 'TODO: 3–5 concrete USPs. E.g. "Ships within 48 hours", "Peel-and-stick installation — no tools", "1000+ exclusive designer prints", "30-day hassle-free returns".'),

(1, 'competitors',
 'Competitor landscape',
 'TODO: List main competitors and how Mywall differs. Include: competitor name, their positioning, what Mywall does better. This helps the agent avoid writing copy that sounds like a competitor.'),

(1, 'tone_guide',
 'Tone do''s and don''ts',
 'TODO: Specific rules. E.g. "Do: use concrete examples and real room types (bedroom, home office). Don''t: use superlatives without evidence (''best'', ''world-class''). Do: address the reader directly (''your bedroom''). Don''t: use passive voice.'),

(1, 'seo_guidelines',
 'Title and meta patterns',
 'TODO: Preferred H1 structures, meta description length, CTA phrases used at end of blogs. E.g. "Titles: lead with the benefit, include keyword in first 60 chars. Meta: 150–160 chars, include a soft CTA like ''Shop the look''.".'),

(1, 'faq',
 'Common reader questions',
 'TODO: 10–15 questions readers typically ask about wall decor, installation, choosing patterns etc. The writing agent will weave answers into content naturally.');


-- =============================================================
-- GRYNOW — business logic template
-- website_id = 2 (Grynow)
-- =============================================================

INSERT INTO business_logic (website_id, category, title, content) VALUES

(2, 'brand_voice',
 'Core brand personality',
 'TODO: Grynow''s brand voice. E.g. "direct, data-informed, founder-friendly" — speaks to brand managers and creators alike. Avoids buzzword overload. Uses numbers to build credibility.'),

(2, 'brand_voice',
 'Preferred and forbidden words',
 'TODO: Grynow preferred vocabulary (e.g. "ROI", "authentic reach", "creator") and terms to avoid (e.g. "follower farming", "vanity metrics" as positive things).'),

(2, 'target_audience',
 'Primary audience — brand managers / marketing teams',
 'TODO: Who at the brand side is reading Grynow content? What are their KPIs, pain points, and what are they trying to achieve with influencer campaigns?'),

(2, 'target_audience',
 'Secondary audience — content creators / influencers',
 'TODO: The creator persona — size (nano/micro/macro), niches, what they want from a platform.'),

(2, 'products',
 'Platform features overview',
 'TODO: What does Grynow offer? Campaign discovery, analytics, creator-brand matching, payment processing, etc. Describe each module briefly.'),

(2, 'usp',
 'Unique selling propositions',
 'TODO: Grynow''s USPs vs competitors like Plixxo, Winkl, OPA. E.g. "AI-matched creator discovery", "end-to-end campaign management", "real-time performance analytics".'),

(2, 'competitors',
 'Competitor landscape',
 'TODO: Main influencer marketing platforms in India. What they do, where Grynow is stronger, positioning gaps to exploit in content.'),

(2, 'tone_guide',
 'Tone do''s and don''ts',
 'TODO: Grynow-specific rules. E.g. "Do: cite statistics and case study numbers. Don''t: over-promise campaign outcomes. Do: write for both sides of the marketplace in the same piece where relevant."'),

(2, 'seo_guidelines',
 'Title and meta patterns',
 'TODO: Grynow title conventions, keyword priorities (influencer marketing India, creator economy, brand collaborations), CTA phrases.'),

(2, 'faq',
 'Common reader questions',
 'TODO: Questions both brands and creators ask — pricing models, campaign timelines, platform integrations, payout terms, etc.');


-- =============================================================
-- Sample internal links — replace with real URLs
-- =============================================================

INSERT INTO internal_links (website_id, anchor_text, url, target_page_title, relevance_tags) VALUES
(1, 'bedroom wallpaper ideas',       '/collections/bedroom-wallpaper',  'Bedroom Wallpaper Collection',   ARRAY['bedroom', 'wallpaper', 'ideas']),
(1, 'peel and stick wall panels',    '/collections/peel-stick-panels',  'Peel & Stick Panels',            ARRAY['panels', 'diy', 'installation', 'renting']),
(1, 'shop all wall decor',           '/collections/all',                'All Wall Decor',                  ARRAY['shop', 'collection', 'browse']),

(2, 'influencer marketing platform', '/platform',                       'Grynow Platform Overview',       ARRAY['platform', 'overview', 'features']),
(2, 'find creators for your brand',  '/brands/get-started',             'Start a Campaign',               ARRAY['brands', 'campaign', 'discovery']),
(2, 'join as a creator',             '/creators/sign-up',               'Creator Sign Up',                ARRAY['creators', 'join', 'register']);
