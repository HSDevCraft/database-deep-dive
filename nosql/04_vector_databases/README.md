# Module 04 — Vector Databases

> **Interview Weight:** ⭐⭐⭐⭐⭐ (Extremely hot topic in 2024–2025 for AI/ML, backend, and data engineering roles)

---

## Learning Objectives

- Understand what vectors and embeddings are and why they need specialized storage
- Explain the difference between exact KNN and approximate nearest neighbor (ANN) search
- Describe HNSW, IVF-Flat, and IVF-PQ indexing algorithms with trade-offs
- Compare major vector databases: Pinecone, Qdrant, Weaviate, Chroma, pgvector
- Know when to use a dedicated vector DB vs pgvector vs in-memory FAISS
- Design a production-grade semantic search or RAG system schema
- Answer the 10 most common vector DB interview questions

---

## Interviewer Lens

| What they're testing | Why it matters |
|---------------------|----------------|
| Do you know what embeddings are? | Foundation of all vector DB use cases |
| Can you explain ANN tradeoffs? | Core CS — precision vs latency vs memory |
| Do you know HNSW vs IVF? | Separates candidates who've used vector DBs from those who read about them |
| When would you use pgvector vs Pinecone? | System design judgment — not every problem needs a dedicated vector DB |
| Can you design a RAG system schema? | Now asked at every company building AI features |

---

## 1. What is a Vector Database?

A vector database stores **high-dimensional numeric vectors** (embeddings) and optimizes for **similarity search** — finding the K most similar vectors to a query vector. This is fundamentally different from finding exact matches (B-Tree) or keyword matches (inverted index).

### The Embedding Pipeline

```
Raw data (text/image/audio)
         ↓
   Embedding Model
   (BERT, CLIP, etc.)
         ↓
  Dense Vector [0.21, -0.84, 0.12, ..., 0.67]  ← 768 or 1536 dimensions
         ↓
  Vector Database (store + index)
         ↓
  Query: "find the 5 most similar vectors to this query vector"
```

### Why Not Just Use PostgreSQL Arrays?

```sql
-- Brute-force approach (works for small datasets)
SELECT id, content,
       embedding <-> query_vector AS distance  -- L2 distance
FROM documents
ORDER BY distance ASC
LIMIT 5;
```

**Problem:** This is O(n × d) — scanning every row, computing distance to every d-dimensional vector. At 1M vectors × 1536 dimensions = 1.5 billion float multiplications per query. Milliseconds becomes seconds.

**Solution:** Approximate Nearest Neighbor (ANN) indexes that trade slight accuracy for massive speed gains.

---

## 2. Similarity Metrics

| Metric | Formula | Best For | Range |
|--------|---------|----------|-------|
| **Cosine Similarity** | `cos(θ) = (A·B) / (\|A\| × \|B\|)` | Text, normalized embeddings | -1 to 1 (1 = identical) |
| **Dot Product** | `A·B = Σ(aᵢ × bᵢ)` | When magnitude matters (e.g., retrieval scores) | -∞ to ∞ |
| **Euclidean (L2)** | `√Σ(aᵢ - bᵢ)²` | Image embeddings, spatial data | 0 to ∞ (0 = identical) |
| **Manhattan (L1)** | `Σ\|aᵢ - bᵢ\|` | Sparse vectors | 0 to ∞ |

**Interview trap:** "Cosine and normalized dot product are equivalent." If you L2-normalize all vectors to unit length, cosine similarity = dot product. Many production systems normalize embeddings at insert time and use dot product (faster, no division).

```python
# Normalizing before storing = faster dot product at query time
import numpy as np
embedding = model.encode("some text")
normalized = embedding / np.linalg.norm(embedding)  # unit vector
```

---

## 3. ANN Indexing Algorithms

### 3.1 HNSW — Hierarchical Navigable Small World

**The most widely used algorithm.** Builds a multi-layer graph where higher layers are sparse (long-distance connections) and lower layers are dense (short-range connections).

```
Layer 2 (sparse):   [A] ─────────────────── [E]
Layer 1 (medium):   [A] ──── [C] ──── [D] ── [E]
Layer 0 (dense):    [A]─[B]─[C]─[D]─[E]─[F]─[G]
```

**Search procedure:**
1. Enter at the top layer, greedily navigate to the nearest node
2. Drop to the next layer, continue greedy search from the landing point
3. Repeat until layer 0, where you do a more thorough local search

**Key parameters:**
| Parameter | Effect | Default |
|-----------|--------|---------|
| `M` | Max connections per node — controls graph density | 16 |
| `ef_construction` | Search width during build — higher = better quality, slower build | 200 |
| `ef` (query) | Search width at query time — higher = better recall, slower query | 50 |

**Trade-offs:**
- ✅ Excellent recall (>95% @10 neighbors)
- ✅ Fast queries (O(log n))
- ❌ High memory usage (stores graph edges)
- ❌ Slow index build time
- ❌ Can't be merged — must rebuild or use hierarchical approach

---

### 3.2 IVF-Flat — Inverted File Index

Divides the vector space into `nlist` clusters (via k-means). At query time, search only the closest `nprobe` clusters.

```
Cluster 1 ● ○ ● ○ ○          ← only search these clusters at query time
Cluster 2 ● ● ○ ○ ●
Cluster 3 ○ ○ ● ● ○   ← query falls nearest this centroid → search it
...
Cluster N ○ ● ○ ● ●
```

**Key parameters:**
| Parameter | Effect |
|-----------|--------|
| `nlist` | Number of clusters — more clusters = finer partitioning |
| `nprobe` | Clusters to search at query time — higher = better recall, slower |

**Trade-offs:**
- ✅ Much lower memory than HNSW
- ✅ Faster to build
- ❌ Lower recall unless `nprobe` is large
- ❌ Degrades at cluster boundaries

---

### 3.3 IVF-PQ — With Product Quantization

Extends IVF by **compressing vectors** using Product Quantization. Splits each vector into `M` sub-vectors, each quantized to one of `2^nbits` centroids.

**Example:** 768-dim vector → 8 sub-vectors of 96 dims each → each encoded as 1 byte → 8 bytes vs original 3072 bytes (384x compression!)

**Trade-offs:**
- ✅ Massive memory savings (10x–100x vs flat storage)
- ✅ Scales to billions of vectors
- ❌ Approximate distances (lossy compression)
- ❌ Lower recall than HNSW or IVF-Flat

---

### 3.4 ANNOY (Approximate Nearest Neighbors Oh Yeah)

Used by Spotify. Builds random projection trees — at each node, split points by a random hyperplane.

- ✅ Read-only indexes are fast and memory-mappable
- ❌ No updates — must rebuild the entire index to add vectors

---

### Algorithm Comparison Matrix

| Algorithm | Build Speed | Query Speed | Recall | Memory | Updates |
|-----------|------------|------------|--------|--------|---------|
| **Brute Force** | O(1) | O(n×d) | 100% | Low | Easy |
| **HNSW** | Slow | Very Fast | ~95% | High | Limited |
| **IVF-Flat** | Fast | Fast | ~90% | Medium | Rebuild |
| **IVF-PQ** | Fast | Very Fast | ~85% | Very Low | Rebuild |
| **ANNOY** | Fast | Fast | ~85% | Low | No |

---

## 4. Major Vector Databases

### 4.1 pgvector (PostgreSQL Extension)

**Best for:** Teams already on PostgreSQL, smaller scale (<5M vectors), wanting SQL + vector search in one place.

```sql
-- Enable extension
CREATE EXTENSION IF NOT EXISTS vector;

-- Store 1536-dim OpenAI embeddings alongside structured data
CREATE TABLE documents (
    id          BIGSERIAL PRIMARY KEY,
    content     TEXT NOT NULL,
    metadata    JSONB,
    embedding   vector(1536),
    created_at  TIMESTAMP DEFAULT NOW()
);

-- HNSW index (pgvector >= 0.5.0)
CREATE INDEX ON documents USING hnsw (embedding vector_cosine_ops)
WITH (m = 16, ef_construction = 64);

-- IVF-Flat index (older, less preferred)
CREATE INDEX ON documents USING ivfflat (embedding vector_l2_ops)
WITH (lists = 100);

-- Cosine similarity search (nearest neighbors)
SELECT id, content,
       1 - (embedding <=> '[0.1, 0.2, ...]'::vector) AS similarity
FROM documents
ORDER BY embedding <=> '[0.1, 0.2, ...]'::vector  -- <=> = cosine distance
LIMIT 10;

-- Hybrid search: vector similarity + metadata filter
SELECT id, content,
       embedding <=> query_vec AS distance
FROM documents
WHERE metadata->>'source' = 'wikipedia'
  AND created_at > '2024-01-01'
ORDER BY embedding <=> query_vec
LIMIT 5;
```

**pgvector operators:**
| Operator | Distance Metric |
|----------|----------------|
| `<->` | L2 (Euclidean) |
| `<#>` | Negative dot product |
| `<=>` | Cosine distance |

---

### 4.2 Qdrant

**Best for:** Production ANN search, rich filtering, self-hosted or cloud, Rust-based (fast).

```python
from qdrant_client import QdrantClient
from qdrant_client.models import VectorParams, Distance, PointStruct, Filter, FieldCondition, MatchValue

client = QdrantClient(host="localhost", port=6333)

# Create collection
client.create_collection(
    collection_name="documents",
    vectors_config=VectorParams(size=1536, distance=Distance.COSINE),
)

# Upsert vectors with payload
client.upsert(
    collection_name="documents",
    points=[
        PointStruct(
            id=1,
            vector=[0.1, 0.2, ...],  # 1536 dims
            payload={"content": "...", "source": "wikipedia", "year": 2024}
        )
    ]
)

# Filtered similarity search
results = client.search(
    collection_name="documents",
    query_vector=[0.1, 0.2, ...],
    query_filter=Filter(
        must=[FieldCondition(key="source", match=MatchValue(value="wikipedia"))]
    ),
    limit=5
)
```

**Qdrant key concepts:**
- **Collection** = table equivalent
- **Point** = row (id + vector + payload)
- **Payload** = JSONB metadata, filterable
- **Sparse vectors** supported for hybrid BM25 + dense search
- **Named vectors** — one point can have multiple vector types

---

### 4.3 Pinecone

**Best for:** Managed cloud service, zero infra overhead, large scale.

```python
from pinecone import Pinecone, ServerlessSpec

pc = Pinecone(api_key="YOUR_API_KEY")

# Create index
pc.create_index(
    name="documents",
    dimension=1536,
    metric="cosine",
    spec=ServerlessSpec(cloud="aws", region="us-east-1")
)

index = pc.Index("documents")

# Upsert
index.upsert(vectors=[
    {"id": "doc1", "values": [0.1, 0.2, ...], "metadata": {"source": "wiki"}},
    {"id": "doc2", "values": [0.3, 0.4, ...], "metadata": {"source": "arxiv"}},
])

# Query with filter
results = index.query(
    vector=[0.1, 0.2, ...],
    top_k=5,
    filter={"source": {"$eq": "wiki"}},
    include_metadata=True
)
```

**Pinecone concepts:**
- **Namespace** = logical partition within an index (e.g., per-tenant isolation)
- **Pod-based vs Serverless** — serverless is cheaper at low scale, pods give predictable latency
- No direct SQL; all operations through the SDK

---

### 4.4 Weaviate

**Best for:** Hybrid search (BM25 + vector), built-in vectorization, GraphQL query interface.

```python
import weaviate

client = weaviate.Client("http://localhost:8080")

# Define schema
client.schema.create_class({
    "class": "Document",
    "vectorizer": "text2vec-openai",  # auto-vectorizes on insert
    "properties": [
        {"name": "content", "dataType": ["text"]},
        {"name": "source",  "dataType": ["string"]},
    ]
})

# Hybrid search (BM25 keyword + vector semantic)
result = client.query.get("Document", ["content", "source"]) \
    .with_hybrid(query="machine learning transformers", alpha=0.75) \
    .with_limit(5) \
    .do()
# alpha=1.0 → pure vector; alpha=0.0 → pure BM25; 0.75 = 75% vector
```

---

### 4.5 Chroma

**Best for:** Local development, prototyping, LangChain/LlamaIndex integrations.

```python
import chromadb

client = chromadb.Client()  # in-memory; or PersistentClient(path="./db")

collection = client.create_collection("documents")

collection.add(
    ids=["doc1", "doc2"],
    embeddings=[[0.1, 0.2, ...], [0.3, 0.4, ...]],
    documents=["text of doc1", "text of doc2"],
    metadatas=[{"source": "wiki"}, {"source": "arxiv"}]
)

results = collection.query(
    query_embeddings=[[0.1, 0.2, ...]],
    n_results=5,
    where={"source": "wiki"}
)
```

---

### 4.6 FAISS (Facebook AI Similarity Search)

**Best for:** In-process (Python/C++), research, when you control the infrastructure.

```python
import faiss
import numpy as np

d = 128          # vector dimension
nb = 100000      # database size
nq = 10          # query count

# Build index
quantizer = faiss.IndexFlatL2(d)
index = faiss.IndexIVFFlat(quantizer, d, nlist=100)  # IVF with 100 clusters
index.train(xb)   # train on representative vectors
index.add(xb)     # add all vectors

index.nprobe = 10  # search 10 clusters at query time
D, I = index.search(xq, k=5)  # D=distances, I=indices
```

---

### Database Comparison

| | pgvector | Qdrant | Pinecone | Weaviate | Chroma | FAISS |
|--|---------|--------|---------|---------|-------|-------|
| **Deployment** | Self-hosted | Self/Cloud | Managed Cloud | Self/Cloud | Local/Self | In-process |
| **Algorithm** | HNSW / IVF | HNSW | Proprietary | HNSW | HNSW | Many |
| **SQL queries** | ✅ Full SQL | ❌ | ❌ | GraphQL | ❌ | ❌ |
| **Hybrid search** | Manual | ✅ Sparse+Dense | ❌ | ✅ BM25+Vector | ❌ | ❌ |
| **Scale** | <5M | 100M+ | Unlimited | 100M+ | <1M | Billions |
| **Cost** | Free (self) | Free/Paid | Pay-per-use | Free/Paid | Free | Free |
| **Best for** | Existing PG apps | Production RAG | Fastest to prod | Hybrid search | Prototyping | Research |

---

## 5. Key Concepts

### 5.1 The Recall-Speed-Memory Triangle

You can optimize for any two, but not all three:
- **High recall + fast query** → HNSW with high `ef`, high `M` → lots of memory
- **High recall + low memory** → IVF-PQ → slower queries
- **Fast query + low memory** → IVF-PQ with low `nprobe` → lower recall

**Recall@K** = (relevant vectors in top-K results) / K × 100%

Typical production target: **Recall@10 ≥ 95%**

---

### 5.2 Hybrid Search

Combining vector similarity with keyword search (BM25/TF-IDF):

```
final_score = α × vector_score + (1 - α) × keyword_score
```

Or using **Reciprocal Rank Fusion (RRF)**:

```
rrf_score = Σ  1 / (k + rank_i)   where k=60 (constant)
```

RRF is preferred because it's rank-based (no score normalization needed).

---

### 5.3 Metadata Filtering

**Pre-filtering** (filter first, then search): accurate but can miss results if filter is too restrictive
**Post-filtering** (search first, then filter): fast but requires over-fetching

```python
# Qdrant: filter is applied during HNSW traversal (efficient)
results = client.search(
    collection_name="docs",
    query_vector=query,
    query_filter=Filter(must=[FieldCondition(key="tenant_id", match=MatchValue(value=42))]),
    limit=10
)
```

---

### 5.4 RAG System Schema Design

A production RAG (Retrieval-Augmented Generation) schema:

```sql
-- Using pgvector
CREATE TABLE knowledge_base (
    chunk_id        BIGSERIAL PRIMARY KEY,
    document_id     INT NOT NULL,        -- original document
    chunk_index     INT NOT NULL,        -- position within document
    content         TEXT NOT NULL,       -- the actual text chunk
    token_count     INT,                 -- for LLM context window management
    embedding       vector(1536),        -- OpenAI text-embedding-3-small
    embedding_model VARCHAR(100),        -- track which model produced it
    metadata        JSONB,               -- source, author, date, url, etc.
    created_at      TIMESTAMP DEFAULT NOW(),
    UNIQUE (document_id, chunk_index)
);

CREATE INDEX idx_kb_hnsw ON knowledge_base
    USING hnsw (embedding vector_cosine_ops)
    WITH (m = 16, ef_construction = 64);

CREATE INDEX idx_kb_metadata ON knowledge_base USING GIN(metadata);
```

**Chunking strategies (interview question!):**
| Strategy | Chunk Size | Overlap | Best For |
|---------|-----------|---------|---------|
| Fixed-size | 512 tokens | 50 tokens | General purpose |
| Sentence | 1–5 sentences | 0–1 sentence | Q&A |
| Paragraph | 1 paragraph | 0 | Long-form docs |
| Semantic | Variable | Variable | High-precision RAG |
| Hierarchical | Parent + child | — | Multi-hop reasoning |

---

### 5.5 Multi-Tenancy in Vector DBs

```python
# Approach 1: Namespace isolation (Pinecone)
index.upsert(vectors=[...], namespace=f"tenant_{tenant_id}")
results = index.query(vector=[...], namespace=f"tenant_{tenant_id}")

# Approach 2: Metadata filter (Qdrant, pgvector)
results = client.search(
    query_filter=Filter(must=[
        FieldCondition(key="tenant_id", match=MatchValue(value=tenant_id))
    ])
)

# Approach 3: Separate collection per tenant (small tenant count only)
collection_name = f"documents_tenant_{tenant_id}"
```

---

## 6. Interview Questions & Model Answers

**Q1: What's the difference between a vector database and a traditional database?**

> A traditional database is optimized for exact lookups (B-Tree) or keyword matching (inverted index). A vector database is optimized for *similarity search* over high-dimensional embeddings — finding the K nearest neighbors by cosine or Euclidean distance. Traditional indexes like B-Tree don't scale to high-dimensional spaces due to the "curse of dimensionality."

---

**Q2: What is the "curse of dimensionality" and why does it matter?**

> In high-dimensional spaces (e.g., 768+ dimensions), all points tend to be approximately equidistant from each other. This makes traditional spatial partitioning useless — a k-d tree degrades to linear scan above ~20 dimensions. That's why we need purpose-built ANN algorithms like HNSW that exploit the graph structure of the vector space.

---

**Q3: How does HNSW work?**

> HNSW builds a multi-layered graph. Higher layers have fewer, longer-range connections (fast navigation); lower layers have dense, short-range connections (fine-grained search). At query time, you enter at the top layer, greedily walk toward the query vector, drop to the next layer, repeat until layer 0, where you collect the final K results. It's essentially a skip-list for vector spaces, achieving O(log n) average query time.

---

**Q4: When would you choose pgvector over Pinecone?**

> pgvector if: you're already on PostgreSQL, need SQL joins between vectors and structured data, dataset is under ~5M vectors, and team doesn't want another managed service to operate. Pinecone if: you need a fully managed service, dataset is large (>10M vectors), you need sub-10ms p99 latency at scale, or your team doesn't want to manage infrastructure.

---

**Q5: What is hybrid search and when should you use it?**

> Hybrid search combines dense vector similarity (semantic meaning) with sparse keyword search (BM25/TF-IDF). It's valuable when: exact term matches matter (product codes, names), documents contain technical jargon not in the embedding model's training data, or you need fallback for rare queries where vector similarity is poor. Typical approach: RRF or a linear combination with tunable alpha.

---

**Q6: How do you handle embedding model changes/upgrades?**

> Three strategies: (1) Store the model name with each embedding — allows gradual migration; (2) Re-embed all data in parallel in a new index, then cut over atomically; (3) Use an abstraction layer that can query multiple indexes and merge results. Always track `embedding_model` as metadata. Zero-downtime migration requires dual-write during transition.

---

**Q7: How does filtering interact with ANN search?**

> Naive post-filtering: search ANN for top-K×N results, then apply the filter — risks returning fewer than K results if filter is selective. Pre-filtering (what Qdrant does): propagates the filter constraint into the HNSW graph traversal, ignoring filtered-out nodes. More accurate but can still struggle with very selective filters. Partition-based approach: maintain separate HNSW indexes per filter value (viable if filter cardinality is low).

---

**Q8: What is quantization in vector databases?**

> Quantization compresses vectors to reduce memory. Scalar quantization converts float32 to int8 (~4x reduction). Product Quantization (PQ) splits the vector into M sub-vectors and encodes each as a cluster centroid ID — achieves 16x–64x compression at the cost of approximate distances. Binary quantization converts each dimension to a single bit — 32x compression, fastest distance computation (popcount), but lower recall.

---

**Q9: Design a semantic search system for 10M product descriptions.**

> (1) Generate embeddings with a text-embedding model (e.g., text-embedding-3-small, 1536 dims) for all products at indexing time. (2) Store in Qdrant or pgvector with HNSW index (m=16, ef_construction=128). (3) At query time: embed the user query, search top-K with metadata filters (category, price range, in-stock). (4) Optional: add BM25 hybrid search for exact product name matches. (5) Re-rank top-K with a cross-encoder for precision. (6) Cache frequent query embeddings in Redis.

---

**Q10: What is the difference between bi-encoder and cross-encoder retrieval?**

> Bi-encoder: encodes query and document independently → embeddings computed offline, fast retrieval via ANN. Cross-encoder: concatenates query + document as input → computes relevance jointly → much more accurate but O(n) at inference time (can't precompute). Typical production pattern: bi-encoder for recall (retrieve top-100) → cross-encoder for precision (rerank to top-10).

---

## 7. Pattern Cheat Sheet

```
Use pgvector when:
  ✓ Already on PostgreSQL
  ✓ Need SQL JOINs with vector results
  ✓ < 5M vectors
  ✓ Simple cosine/L2 similarity

Use Qdrant/Weaviate when:
  ✓ Production-scale ANN search
  ✓ Complex metadata filtering
  ✓ Hybrid sparse+dense search
  ✓ Self-hosting required

Use Pinecone when:
  ✓ Fastest path to production
  ✓ Fully managed, no infra ops
  ✓ Large scale with SLA guarantees

Use FAISS when:
  ✓ Research / prototyping
  ✓ Full control over index type
  ✓ In-process (no network overhead)
  ✓ Billions of vectors (IVF-PQ)

Use Chroma when:
  ✓ Local development and prototyping
  ✓ LangChain / LlamaIndex integration
```

---

## 8. Practice Problems

**P1 (Easy):** Using pgvector, write a query to find the 5 most similar documents to a given `query_embedding`, filtered to documents created after 2024-01-01.

**P2 (Medium):** Design a pgvector schema for a multi-tenant RAG system. Each tenant's data must be isolated. Include chunking metadata, embedding model tracking, and appropriate indexes.

**P3 (Hard):** You have 50M product embeddings in Qdrant. Queries return results in 200ms — SLA requires 50ms. Walk through your optimization approach. Consider: index parameters, quantization, hardware, caching, and query strategy.

---

## 9. Key Takeaways

1. **Embeddings encode semantic meaning** — similar meanings → close vectors in the embedding space
2. **ANN trades recall for speed** — always specify your recall target before choosing an algorithm
3. **HNSW is the default choice** for <100M vectors with update requirements
4. **IVF-PQ** for billion-scale or memory-constrained environments
5. **pgvector** is often sufficient — don't introduce a dedicated vector DB unless you've outgrown it
6. **Hybrid search beats pure vector** for most production retrieval tasks
7. **Track your embedding model version** — you'll need to re-embed when you upgrade
8. **Filter push-down matters** — naive post-filtering breaks for selective filters
