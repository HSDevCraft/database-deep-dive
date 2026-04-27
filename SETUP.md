# ⚙️ Setup Guide

Complete setup instructions for running all course materials locally or in the cloud.

---

## Table of Contents

- [Prerequisites](#prerequisites)
- [Option 1: Docker (Recommended)](#option-1-docker-recommended)
- [Option 2: Local Installation](#option-2-local-installation)
- [Option 3: Cloud Databases (Free Tiers)](#option-3-cloud-databases-free-tiers)
- [Loading Sample Datasets](#loading-sample-datasets)
- [Connecting with a GUI Client](#connecting-with-a-gui-client)
- [Verifying Your Setup](#verifying-your-setup)

---

## Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| Docker Desktop | 24+ | Spin up all databases instantly |
| Git | 2.40+ | Clone and version control |
| psql (optional) | 16+ | PostgreSQL CLI client |
| mongosh (optional) | 2+ | MongoDB shell |
| redis-cli (optional) | 7+ | Redis CLI |

---

## Option 1: Docker (Recommended)

The fastest way to get all three databases running.

### Start all databases

```bash
# PostgreSQL 16
docker run -d \
  --name pg-interview \
  -e POSTGRES_USER=admin \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=interview_prep \
  -p 5432:5432 \
  postgres:16

# MongoDB 7
docker run -d \
  --name mongo-interview \
  -e MONGO_INITDB_ROOT_USERNAME=admin \
  -e MONGO_INITDB_ROOT_PASSWORD=mongo \
  -p 27017:27017 \
  mongo:7

# Redis 7
docker run -d \
  --name redis-interview \
  -p 6379:6379 \
  redis:7 redis-server --requirepass redis
```

### Or use Docker Compose

```bash
# From the repo root:
docker-compose -f datasets/docker-compose.yml up -d
```

### Stop / restart

```bash
docker stop pg-interview mongo-interview redis-interview
docker start pg-interview mongo-interview redis-interview
```

---

## Option 2: Local Installation

### PostgreSQL

**macOS:**
```bash
brew install postgresql@16
brew services start postgresql@16
createdb interview_prep
```

**Ubuntu / Debian:**
```bash
sudo apt update && sudo apt install -y postgresql-16
sudo systemctl start postgresql
sudo -u postgres createdb interview_prep
```

**Windows:**
Download the installer from https://www.postgresql.org/download/windows/ and follow the wizard.

---

### MongoDB

**macOS:**
```bash
brew tap mongodb/brew
brew install mongodb-community@7.0
brew services start mongodb-community@7.0
```

**Ubuntu:**
```bash
curl -fsSL https://pgp.mongodb.com/server-7.0.asc | sudo gpg -o /usr/share/keyrings/mongodb-server-7.0.gpg --dearmor
echo "deb [ signed-by=/usr/share/keyrings/mongodb-server-7.0.gpg ] https://repo.mongodb.org/apt/ubuntu jammy/mongodb-org/7.0 multiverse" | sudo tee /etc/apt/sources.list.d/mongodb-org-7.0.list
sudo apt update && sudo apt install -y mongodb-org
sudo systemctl start mongod
```

---

### Redis

**macOS:**
```bash
brew install redis
brew services start redis
```

**Ubuntu:**
```bash
sudo apt install -y redis-server
sudo systemctl start redis-server
```

---

## Option 3: Cloud Databases (Free Tiers)

Use these if you prefer not to install anything locally:

| Service | Platform | Free Tier |
|---------|----------|-----------|
| **Neon** | PostgreSQL | 512 MB, always free → https://neon.tech |
| **Supabase** | PostgreSQL | 500 MB, 2 projects free → https://supabase.com |
| **MongoDB Atlas** | MongoDB | 512 MB shared cluster → https://cloud.mongodb.com |
| **Redis Cloud** | Redis | 30 MB free → https://redis.com/try-free |
| **PlanetScale** | MySQL-compatible | 5 GB free → https://planetscale.com |

### Connecting to Neon (example)

```bash
# Install psql, then:
psql "postgresql://user:password@ep-xyz.us-east-2.aws.neon.tech/interview_prep?sslmode=require"
```

---

## Loading Sample Datasets

After your database is running, load the seed data:

```bash
# PostgreSQL — load all project seed data
psql -h localhost -U admin -d interview_prep -f datasets/seed_all.sql

# Or load individual project datasets
psql -h localhost -U admin -d interview_prep -f datasets/library_seed.sql
psql -h localhost -U admin -d interview_prep -f datasets/ecommerce_seed.sql
psql -h localhost -U admin -d interview_prep -f datasets/analytics_seed.sql
psql -h localhost -U admin -d interview_prep -f datasets/social_media_seed.sql

# MongoDB
mongosh "mongodb://admin:mongo@localhost:27017/interview_prep?authSource=admin" datasets/mongo_seed.js

# Redis
redis-cli -a redis < datasets/redis_seed.txt
```

---

## Connecting with a GUI Client

Recommended free GUI tools:

| Tool | Databases | Platform |
|------|-----------|----------|
| **DBeaver** (recommended) | PostgreSQL, MySQL, MongoDB | Mac/Win/Linux |
| **TablePlus** | PostgreSQL, MySQL, Redis | Mac/Win |
| **DataGrip** (JetBrains) | All | Mac/Win/Linux |
| **pgAdmin 4** | PostgreSQL only | Mac/Win/Linux |
| **MongoDB Compass** | MongoDB only | Mac/Win/Linux |

### DBeaver connection strings

**PostgreSQL:**
- Host: `localhost`  Port: `5432`
- Database: `interview_prep`
- User: `admin`  Password: `postgres`

**MongoDB:**
- URL: `mongodb://admin:mongo@localhost:27017/interview_prep?authSource=admin`

**Redis:**
- Host: `localhost`  Port: `6379`
- Password: `redis`

---

## Verifying Your Setup

Run these quick checks to confirm everything works:

```sql
-- PostgreSQL: should return current timestamp
SELECT NOW(), version();
```

```bash
# MongoDB: should return { ok: 1 }
mongosh --eval "db.adminCommand({ ping: 1 })"

# Redis: should return PONG
redis-cli -a redis ping
```

You're ready to start! Head to [sql/01_basics/](./sql/01_basics/) to begin the course.
