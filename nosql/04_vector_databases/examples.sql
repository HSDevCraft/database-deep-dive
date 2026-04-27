-- =============================================================================
-- Module 04: Vector Databases — pgvector Runnable Examples
-- Requires: PostgreSQL 14+ with pgvector extension
-- Install:  CREATE EXTENSION vector;
-- Docs:     https://github.com/pgvector/pgvector
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS vector;

-- =============================================================
-- 1. BASIC SCHEMA: Documents with embeddings
-- =============================================================

DROP TABLE IF EXISTS documents CASCADE;
DROP TABLE IF EXISTS query_log CASCADE;

CREATE TABLE documents (
    doc_id          BIGSERIAL PRIMARY KEY,
    title           TEXT NOT NULL,
    content         TEXT NOT NULL,
    source          VARCHAR(100),
    author          VARCHAR(200),
    published_at    DATE,
    token_count     INT,
    embedding_model VARCHAR(100) DEFAULT 'text-embedding-3-small',
    -- vector(N): N must match the output dimension of your embedding model
    -- OpenAI text-embedding-3-small  = 1536 dims
    -- OpenAI text-embedding-ada-002  = 1536 dims
    -- sentence-transformers/all-MiniLM = 384 dims
    -- Using 5 dims here for demo (runnable without a real model)
    embedding       vector(5),
    created_at      TIMESTAMP DEFAULT NOW()
);

-- Seed with sample 5-dimensional embeddings
INSERT INTO documents (title, content, source, author, published_at, token_count, embedding) VALUES
    ('Introduction to Machine Learning',
     'Machine learning is a subset of AI that enables systems to learn from data.',
     'textbook', 'Alice Chen', '2023-06-01', 142,
     '[0.82, 0.14, -0.23, 0.61, 0.31]'),

    ('Deep Learning Fundamentals',
     'Deep learning uses neural networks with many layers to model complex patterns.',
     'textbook', 'Bob Kumar', '2023-07-15', 165,
     '[0.79, 0.21, -0.18, 0.58, 0.35]'),   -- semantically close to ML

    ('Database Indexing Strategies',
     'Indexes speed up data retrieval by creating auxiliary data structures.',
     'blog', 'Carol Lee', '2023-08-01', 98,
     '[0.12, 0.85, 0.67, -0.22, 0.43]'),   -- semantically different

    ('Introduction to SQL',
     'SQL is a domain-specific language for managing relational databases.',
     'tutorial', 'Dave Park', '2023-09-10', 112,
     '[0.09, 0.88, 0.72, -0.19, 0.38]'),   -- similar to DB content

    ('Neural Networks and Backpropagation',
     'Backpropagation is the algorithm used to train neural networks efficiently.',
     'research', 'Eve Wilson', '2024-01-20', 230,
     '[0.84, 0.11, -0.25, 0.63, 0.28]'),   -- very close to ML/DL

    ('Vector Databases and Embeddings',
     'Vector databases store high-dimensional embeddings for similarity search.',
     'blog', 'Frank Torres', '2024-02-05', 187,
     '[0.55, 0.48, 0.22, 0.41, 0.52]'),    -- somewhat between domains

    ('CAP Theorem in Distributed Systems',
     'The CAP theorem states distributed systems can only guarantee two of three properties.',
     'textbook', 'Grace Mehta', '2023-10-12', 178,
     '[0.08, 0.91, 0.69, -0.25, 0.35]'),   -- DB-adjacent

    ('Transformer Architecture Explained',
     'Transformers use self-attention mechanisms to process sequential data in parallel.',
     'research', 'Henry Wu', '2024-01-05', 312,
     '[0.81, 0.15, -0.21, 0.59, 0.33]');   -- ML-adjacent

-- =============================================================
-- 2. INDEXES
-- =============================================================

-- HNSW index (recommended for most use cases — pgvector >= 0.5.0)
-- vector_cosine_ops: optimize for cosine distance (<=>)
CREATE INDEX idx_docs_hnsw_cosine
ON documents USING hnsw (embedding vector_cosine_ops)
WITH (m = 16, ef_construction = 64);

-- Alternative: IVF-Flat index (older approach)
-- Requires running ANALYZE first for the planner
-- CREATE INDEX idx_docs_ivf ON documents USING ivfflat (embedding vector_l2_ops)
-- WITH (lists = 10);  -- sqrt(row_count) is a good starting point

-- GIN index on source for hybrid filtering
CREATE INDEX idx_docs_source ON documents(source);

-- =============================================================
-- 3. DISTANCE OPERATORS
-- =============================================================

-- Demonstrate all three distance operators on a sample query vector
SELECT
    doc_id,
    title,
    source,
    -- <=> cosine distance (0 = identical direction, 1 = orthogonal, 2 = opposite)
    ROUND((embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector)::NUMERIC, 4) AS cosine_dist,
    -- <-> L2 (Euclidean) distance
    ROUND((embedding <-> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector)::NUMERIC, 4) AS l2_dist,
    -- <#> negative dot product (negate to get similarity, higher = more similar)
    ROUND((embedding <#> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector)::NUMERIC, 4) AS neg_dot_product
FROM documents
ORDER BY cosine_dist ASC;

-- =============================================================
-- 4. SIMILARITY SEARCH — Top-K Nearest Neighbors
-- =============================================================

-- Find 3 most similar documents to an ML-related query vector
SELECT
    doc_id,
    title,
    source,
    author,
    -- Convert distance to similarity: 1 - cosine_distance
    ROUND((1 - (embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector))::NUMERIC, 4) AS similarity
FROM documents
ORDER BY embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector
LIMIT 3;

-- =============================================================
-- 5. HYBRID SEARCH: Vector Similarity + Metadata Filter
-- =============================================================

-- Find similar documents, BUT only from 'research' or 'textbook' sources
SELECT
    doc_id,
    title,
    source,
    ROUND((1 - (embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector))::NUMERIC, 4) AS similarity
FROM documents
WHERE source IN ('research', 'textbook')             -- metadata pre-filter
ORDER BY embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector
LIMIT 5;

-- Find similar documents published after a certain date
SELECT
    doc_id,
    title,
    published_at,
    ROUND((1 - (embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector))::NUMERIC, 4) AS similarity
FROM documents
WHERE published_at >= '2024-01-01'
ORDER BY embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector
LIMIT 3;

-- =============================================================
-- 6. SIMILARITY THRESHOLD — Filter by minimum similarity score
-- =============================================================

-- Only return documents with cosine similarity >= 0.90
WITH search_results AS (
    SELECT
        doc_id,
        title,
        source,
        1 - (embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector) AS similarity
    FROM documents
    ORDER BY embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector
    LIMIT 20  -- over-fetch before filtering by threshold
)
SELECT * FROM search_results
WHERE similarity >= 0.90
ORDER BY similarity DESC;

-- =============================================================
-- 7. MULTI-TENANT SCHEMA — Isolate embeddings per tenant
-- =============================================================

DROP TABLE IF EXISTS tenant_documents;

CREATE TABLE tenant_documents (
    doc_id      BIGSERIAL PRIMARY KEY,
    tenant_id   INT NOT NULL,              -- partition/filter by tenant
    content     TEXT NOT NULL,
    embedding   vector(5),
    metadata    JSONB DEFAULT '{}'
);

-- Index: always include tenant_id in filter for performance
-- Note: pgvector indexes don't support partial HNSW — use IVF-Flat with WHERE clause
-- or rely on HNSW + metadata filter push-down

CREATE INDEX idx_tenant_docs_hnsw ON tenant_documents
    USING hnsw (embedding vector_cosine_ops)
    WITH (m = 16, ef_construction = 64);

INSERT INTO tenant_documents (tenant_id, content, embedding, metadata) VALUES
    (1, 'Tenant A doc about ML',  '[0.80, 0.15, -0.20, 0.60, 0.30]', '{"topic":"ml"}'),
    (1, 'Tenant A doc about SQL', '[0.10, 0.88, 0.70, -0.20, 0.40]', '{"topic":"db"}'),
    (2, 'Tenant B doc about ML',  '[0.82, 0.14, -0.22, 0.58, 0.32]', '{"topic":"ml"}'),
    (2, 'Tenant B doc about ops', '[0.15, 0.75, 0.65, -0.18, 0.45]', '{"topic":"ops"}');

-- Tenant-scoped search (secure: tenant_id in WHERE prevents cross-tenant leakage)
SELECT doc_id, content, metadata,
       ROUND((1 - (embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector))::NUMERIC, 4) AS similarity
FROM tenant_documents
WHERE tenant_id = 1       -- ALWAYS filter by tenant first
ORDER BY embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector
LIMIT 5;

-- =============================================================
-- 8. RAG (Retrieval-Augmented Generation) SCHEMA
-- =============================================================

DROP TABLE IF EXISTS chunks;
DROP TABLE IF EXISTS source_documents;

CREATE TABLE source_documents (
    document_id     BIGSERIAL PRIMARY KEY,
    filename        VARCHAR(500) NOT NULL,
    file_type       VARCHAR(20),          -- 'pdf', 'docx', 'html', 'txt'
    total_tokens    INT,
    indexing_status VARCHAR(20) DEFAULT 'pending',
    indexed_at      TIMESTAMP,
    metadata        JSONB DEFAULT '{}'
);

CREATE TABLE chunks (
    chunk_id        BIGSERIAL PRIMARY KEY,
    document_id     INT NOT NULL REFERENCES source_documents(document_id) ON DELETE CASCADE,
    chunk_index     INT NOT NULL,         -- position within document (0-based)
    content         TEXT NOT NULL,        -- the actual text to return to the LLM
    token_count     INT NOT NULL,         -- for context window management
    embedding       vector(5),            -- use vector(1536) for OpenAI
    embedding_model VARCHAR(100) NOT NULL DEFAULT 'text-embedding-3-small',
    created_at      TIMESTAMP DEFAULT NOW(),
    UNIQUE (document_id, chunk_index)
);

CREATE INDEX idx_chunks_hnsw ON chunks
    USING hnsw (embedding vector_cosine_ops)
    WITH (m = 16, ef_construction = 64);

CREATE INDEX idx_chunks_document ON chunks(document_id);
CREATE INDEX idx_chunks_model    ON chunks(embedding_model);

-- Seed
INSERT INTO source_documents (filename, file_type, total_tokens, indexing_status, indexed_at) VALUES
    ('ml_guide.pdf',        'pdf',  15000, 'indexed', NOW()),
    ('database_design.pdf', 'pdf',  12000, 'indexed', NOW());

INSERT INTO chunks (document_id, chunk_index, content, token_count, embedding) VALUES
    (1, 0, 'Machine learning is a subset of artificial intelligence.', 45, '[0.82, 0.14, -0.23, 0.61, 0.31]'),
    (1, 1, 'Supervised learning uses labeled training data.',           38, '[0.79, 0.19, -0.20, 0.58, 0.34]'),
    (1, 2, 'Neural networks are inspired by biological neurons.',       42, '[0.81, 0.16, -0.21, 0.62, 0.29]'),
    (2, 0, 'A primary key uniquely identifies each row in a table.',   44, '[0.11, 0.87, 0.68, -0.21, 0.41]'),
    (2, 1, 'Normalization reduces data redundancy in relational DBs.', 40, '[0.09, 0.89, 0.71, -0.18, 0.39]');

-- RAG retrieval query: find relevant chunks for a question
-- In production: embed the user's question and pass as query vector
SELECT
    c.chunk_id,
    sd.filename,
    c.chunk_index,
    c.content,
    c.token_count,
    ROUND((1 - (c.embedding <=> '[0.80, 0.15, -0.22, 0.60, 0.30]'::vector))::NUMERIC, 4) AS similarity
FROM chunks c
JOIN source_documents sd ON c.document_id = sd.document_id
WHERE sd.indexing_status = 'indexed'
ORDER BY c.embedding <=> '[0.80, 0.15, -0.22, 0.60, 0.30]'::vector
LIMIT 5;

-- =============================================================
-- 9. QUERY LOG — Track retrieval for debugging and evaluation
-- =============================================================

CREATE TABLE query_log (
    log_id          BIGSERIAL PRIMARY KEY,
    user_id         INT,
    query_text      TEXT NOT NULL,
    query_vector    vector(5),
    top_k           INT DEFAULT 5,
    filter_applied  JSONB,
    results         JSONB,               -- store returned chunk_ids + scores
    latency_ms      INT,
    queried_at      TIMESTAMP DEFAULT NOW()
);

-- =============================================================
-- 10. MONITORING: Index health and distance distribution
-- =============================================================

-- Check index type on documents table
SELECT
    indexname,
    indexdef
FROM pg_indexes
WHERE tablename = 'documents';

-- Analyze cosine distance distribution (useful for setting similarity thresholds)
SELECT
    ROUND(percentile_cont(0.50) WITHIN GROUP (ORDER BY dist)::NUMERIC, 4) AS median_dist,
    ROUND(percentile_cont(0.90) WITHIN GROUP (ORDER BY dist)::NUMERIC, 4) AS p90_dist,
    ROUND(percentile_cont(0.99) WITHIN GROUP (ORDER BY dist)::NUMERIC, 4) AS p99_dist,
    ROUND(MIN(dist)::NUMERIC, 4)                                           AS min_dist,
    ROUND(MAX(dist)::NUMERIC, 4)                                           AS max_dist
FROM (
    SELECT embedding <=> '[0.80, 0.15, -0.20, 0.60, 0.30]'::vector AS dist
    FROM documents
) t;

-- ef_search tuning: higher ef = better recall, slower query
-- Set per session (does not persist)
SET hnsw.ef_search = 100;   -- default is 40; increase for better recall at query time

-- =============================================================
-- 11. AVERAGE EMBEDDING — Centroid of a cluster of vectors
-- =============================================================

-- Find the centroid embedding of all ML-related documents
SELECT AVG(embedding)::vector AS ml_centroid
FROM documents
WHERE source IN ('textbook', 'research');

-- Then use the centroid as a query to find related documents
WITH centroid AS (
    SELECT AVG(embedding)::vector AS vec
    FROM documents
    WHERE source IN ('textbook', 'research')
)
SELECT d.doc_id, d.title,
       ROUND((1 - (d.embedding <=> c.vec))::NUMERIC, 4) AS similarity
FROM documents d, centroid c
ORDER BY d.embedding <=> c.vec
LIMIT 5;
