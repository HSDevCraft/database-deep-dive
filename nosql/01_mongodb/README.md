# NoSQL Module 01 — MongoDB

> Document databases for flexible, hierarchical data. Know the data model, aggregation pipeline, and when MongoDB beats SQL.

---

## Learning Objectives

- Model data for MongoDB (embedding vs referencing)
- Write aggregation pipeline queries for analytics
- Create and use MongoDB indexes effectively
- Know when MongoDB is the right choice vs PostgreSQL

---

## 🎯 Interviewer Lens

MongoDB questions test whether you understand *document-oriented thinking* — not just "NoSQL = no tables". Key interview angles:

1. **When to embed vs reference** — the core schema design decision
2. **Aggregation pipeline** — MongoDB's equivalent of SQL GROUP BY and window functions
3. **Index strategy** — compound indexes, text indexes, TTL indexes
4. **Trade-offs** — what you lose (ACID joins, schema enforcement) vs gain (flexibility, horizontal scale)

---

## 1. The Document Model

MongoDB stores data as BSON documents (Binary JSON):

```json
{
  "_id": ObjectId("64a1b2c3d4e5f6a7b8c9d0e1"),
  "order_id": "ORD-2024-001",
  "customer": {
    "customer_id": "CUST-123",
    "name": "Alice Cooper",
    "email": "alice@example.com"
  },
  "items": [
    { "product_id": "PROD-001", "name": "Laptop Pro", "qty": 1, "price": 1299.99 },
    { "product_id": "PROD-002", "name": "Mouse", "qty": 2, "price": 29.99 }
  ],
  "total": 1359.97,
  "status": "completed",
  "order_date": ISODate("2024-03-15T10:30:00Z"),
  "shipping_address": {
    "street": "123 Main St",
    "city": "New York",
    "country": "US"
  }
}
```

---

## 2. Embedding vs Referencing — The Core Design Decision

| Strategy | Use When | Example |
|----------|----------|---------|
| **Embed** | Data always accessed together | Order + line items |
| **Embed** | 1-to-few relationship | User + addresses (max ~5) |
| **Embed** | Subdocument rarely changes | Product category hierarchy |
| **Reference** | Data accessed independently | User + orders (1-to-many) |
| **Reference** | 1-to-very-many | Author + thousands of tweets |
| **Reference** | Many-to-many | Students + courses |

```javascript
// EMBED: order with items (always fetched together)
{
  order_id: "ORD-001",
  items: [                    // embedded array — one document read
    { product_id: "P1", qty: 2, price: 29.99 },
    { product_id: "P2", qty: 1, price: 99.99 }
  ]
}

// REFERENCE: user references orders (independent access patterns)
// users collection
{ _id: ObjectId("..."), name: "Alice", email: "alice@co.com" }

// orders collection (references user by ID)
{ order_id: "ORD-001", user_id: ObjectId("..."), total: 129.98 }
```

---

## 3. CRUD Operations

```javascript
// INSERT
db.orders.insertOne({
  order_id: "ORD-2024-001",
  customer_name: "Alice",
  total: 1299.99,
  status: "pending",
  created_at: new Date()
});

db.orders.insertMany([
  { order_id: "ORD-2024-002", customer_name: "Bob", total: 49.99 },
  { order_id: "ORD-2024-003", customer_name: "Carol", total: 349.99 }
]);

// FIND (equivalent to SELECT)
db.orders.find({ status: "completed" });                    // WHERE status = 'completed'
db.orders.find({ total: { $gt: 100 } });                   // WHERE total > 100
db.orders.find({ status: "completed", total: { $gte: 500 } }); // AND condition
db.orders.find({ $or: [{ status: "pending" }, { total: { $lt: 10 } }] }); // OR

// Projection (SELECT specific fields)
db.orders.find(
  { status: "completed" },
  { customer_name: 1, total: 1, _id: 0 }   // 1=include, 0=exclude
);

// Sorting, limiting, skipping
db.orders.find().sort({ total: -1 }).limit(10);            // ORDER BY total DESC LIMIT 10
db.orders.find().sort({ total: -1 }).skip(10).limit(10);  // Page 2

// UPDATE
db.orders.updateOne(
  { order_id: "ORD-2024-001" },
  { $set: { status: "shipped", shipped_at: new Date() } }
);

db.orders.updateMany(
  { status: "pending", created_at: { $lt: new Date("2024-01-01") } },
  { $set: { status: "cancelled" } }
);

// Increment / push to array
db.users.updateOne(
  { user_id: "CUST-123" },
  {
    $inc: { login_count: 1 },             // increment field
    $push: { recent_searches: "laptop" }  // add to array
  }
);

// DELETE
db.orders.deleteOne({ order_id: "ORD-2024-001" });
db.orders.deleteMany({ status: "cancelled", created_at: { $lt: new Date("2023-01-01") } });
```

---

## 4. Query Operators

```javascript
// Comparison
{ age: { $eq: 30 } }    // =
{ age: { $ne: 30 } }    // !=
{ age: { $gt: 30 } }    // >
{ age: { $gte: 30 } }   // >=
{ age: { $lt: 30 } }    // <
{ age: { $lte: 30 } }   // <=
{ status: { $in: ["active", "pending"] } }    // IN
{ status: { $nin: ["banned", "deleted"] } }   // NOT IN

// Logical
{ $and: [{ status: "active" }, { age: { $gte: 18 } }] }
{ $or: [{ plan: "premium" }, { credits: { $gt: 100 } }] }
{ $not: { status: "banned" } }
{ $nor: [{ status: "banned" }, { age: { $lt: 13 } }] }

// Array operators
{ tags: "mongodb" }                            // array contains element
{ tags: { $all: ["mongodb", "database"] } }   // array contains all
{ items: { $elemMatch: { qty: { $gt: 2 }, price: { $lt: 50 } } } }  // element matches conditions
{ items: { $size: 3 } }                       // array has exactly 3 elements

// Field existence
{ manager_id: { $exists: true } }
{ commission: { $exists: false } }

// Type checking
{ age: { $type: "int" } }
{ created_at: { $type: "date" } }

// Regex
{ name: { $regex: /^alice/i } }    // LIKE 'alice%' (case-insensitive)
```

---

## 5. Aggregation Pipeline

The aggregation pipeline is MongoDB's equivalent of SQL GROUP BY, JOINs, and window functions.

```
Collection → [$match] → [$group] → [$sort] → [$limit] → Result
```

### Common Stages

```javascript
// $match: filter (like WHERE)
{ $match: { status: "completed", total: { $gte: 100 } } }

// $group: aggregate (like GROUP BY)
{ $group: {
    _id: "$customer_id",                   // GROUP BY customer_id
    order_count: { $sum: 1 },             // COUNT(*)
    total_spent: { $sum: "$total" },      // SUM(total)
    avg_order: { $avg: "$total" },        // AVG(total)
    max_order: { $max: "$total" },        // MAX(total)
    min_date: { $min: "$order_date" }     // MIN(order_date)
}}

// $sort: order results
{ $sort: { total_spent: -1 } }  // ORDER BY total_spent DESC

// $limit and $skip: pagination
{ $limit: 10 }
{ $skip: 20 }

// $project: shape output (like SELECT)
{ $project: {
    _id: 0,
    customer_id: "$_id",
    total_spent: 1,
    avg_order: { $round: ["$avg_order", 2] }
}}

// $unwind: flatten arrays
{ $unwind: "$items" }  // creates one document per array element

// $lookup: JOIN with another collection
{ $lookup: {
    from: "customers",
    localField: "customer_id",
    foreignField: "_id",
    as: "customer_info"
}}

// $addFields: add computed fields
{ $addFields: {
    total_with_tax: { $multiply: ["$total", 1.1] },
    year: { $year: "$order_date" }
}}

// $facet: multiple aggregation pipelines in one pass
{ $facet: {
    "by_status":   [{ $group: { _id: "$status", count: { $sum: 1 } } }],
    "by_month":    [{ $group: { _id: { $month: "$order_date" }, count: { $sum: 1 } } }],
    "total_stats": [{ $group: { _id: null, total_revenue: { $sum: "$total" } } }]
}}
```

### Full Pipeline Example — Monthly Revenue Report

```javascript
db.orders.aggregate([
  // Step 1: Filter to completed orders in 2024
  { $match: {
      status: "completed",
      order_date: { $gte: new Date("2024-01-01"), $lt: new Date("2025-01-01") }
  }},

  // Step 2: Group by month
  { $group: {
      _id: { year: { $year: "$order_date" }, month: { $month: "$order_date" } },
      revenue: { $sum: "$total" },
      order_count: { $sum: 1 },
      avg_order_value: { $avg: "$total" }
  }},

  // Step 3: Shape output
  { $project: {
      _id: 0,
      year: "$_id.year",
      month: "$_id.month",
      revenue: { $round: ["$revenue", 2] },
      order_count: 1,
      avg_order_value: { $round: ["$avg_order_value", 2] }
  }},

  // Step 4: Sort chronologically
  { $sort: { year: 1, month: 1 } }
]);
```

### Top-N Customers by Spending

```javascript
db.orders.aggregate([
  { $group: {
      _id: "$customer_id",
      total_spent: { $sum: "$total" },
      order_count: { $sum: 1 }
  }},
  { $lookup: {
      from: "customers",
      localField: "_id",
      foreignField: "_id",
      as: "customer"
  }},
  { $unwind: "$customer" },
  { $project: {
      _id: 0,
      customer_name: "$customer.name",
      total_spent: 1,
      order_count: 1
  }},
  { $sort: { total_spent: -1 } },
  { $limit: 10 }
]);
```

---

## 6. Indexes in MongoDB

```javascript
// Single field index
db.orders.createIndex({ customer_id: 1 });         // ascending
db.orders.createIndex({ total: -1 });              // descending

// Compound index (order matters: most-selective first)
db.orders.createIndex({ customer_id: 1, order_date: -1 });

// Unique index
db.users.createIndex({ email: 1 }, { unique: true });

// Text index (for full-text search)
db.products.createIndex({ name: "text", description: "text" });
db.products.find({ $text: { $search: "laptop wireless" } });

// TTL index (auto-delete documents after expiry)
db.sessions.createIndex({ created_at: 1 }, { expireAfterSeconds: 3600 }); // 1 hour

// Partial index (index a subset of documents)
db.orders.createIndex(
  { customer_id: 1 },
  { partialFilterExpression: { status: "active" } }
);

// Explain plan (like EXPLAIN ANALYZE in SQL)
db.orders.find({ customer_id: "CUST-123" }).explain("executionStats");
```

---

## 7. When to Use MongoDB vs PostgreSQL

| Factor | MongoDB | PostgreSQL |
|--------|---------|-----------|
| Schema flexibility | ✅ Dynamic schema | ❌ Rigid schema |
| Hierarchical data | ✅ Native nesting | ❌ Joins required |
| ACID transactions | ✅ Multi-doc (v4+) | ✅ Full ACID |
| Complex analytics | ❌ Pipeline verbose | ✅ SQL cleaner |
| Horizontal scale | ✅ Built-in sharding | ⚠️ More complex |
| Full-text search | ⚠️ Basic | ⚠️ Basic (use Elasticsearch for both) |
| Relationships | ❌ Manual references | ✅ Foreign keys |
| Reporting/BI tools | ❌ Limited support | ✅ Universal support |

**Use MongoDB when:**
- Schema evolves frequently (early-stage product)
- Data is naturally hierarchical (orders with items, posts with comments)
- You need to scale writes horizontally across shards
- You need geospatial queries (MongoDB has native 2dsphere index)

**Use PostgreSQL when:**
- Data is relational with integrity constraints
- Complex multi-table analytics queries
- You need strong ACID guarantees
- Business intelligence tools need to connect

---

## Interview Insights

- **"Embed or reference?"** — the interview answer is always: *"What are the access patterns?"* Embed if always accessed together; reference if independently accessed or the subdocument grows unboundedly
- **Schema design in MongoDB is access-pattern-driven**, not normalization-driven
- **Multi-document transactions** were added in MongoDB 4.0 — prior to that, only single-document operations were atomic
- **$unwind + $group** = SQL UNNEST + GROUP BY — used to aggregate over embedded arrays
- **The aggregation pipeline is composable** — explain each stage separately in an interview
