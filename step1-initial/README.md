# Step 1: Initial Migration Planning

This step generates the **initial migration** from your Ent schema using Atlas.

---

## What `run.sh` Does

1. **Installs Ent binary** (v0.14.7+ for Go 1.24 compatibility)
2. **Generates Ent code** from `ent/schema/*.go`
3. **Creates migration directory**: `ent/migrate/migrations/`
4. **Runs Atlas to plan initial migration**

---

## The Atlas Command Explained

```bash
atlas migrate diff initial \
  --dir "file://ent/migrate/migrations" \
  --to "ent://ent/schema" \
  --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"
```

### Part by Part

| Part | Meaning |
|------|---------|
| `atlas migrate diff initial` | Create a new migration file named `initial` (gets timestamp prefix: `20241216120000_initial.sql`) |
| `--dir "file://ent/migrate/migrations"` | Where to write the migration file (local directory) |
| `--to "ent://ent/schema"` | **Target schema**: read Ent schema from `./ent/schema` (Go code) |
| `--dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"` | **Dev database**: temporary in-memory SQLite to compute the diff |

---

## What Actually Happens

1. **Atlas loads your Ent schema** via `ent://ent/schema` → runs `ent generate` internally to get SQL schema
2. **Creates a temporary in-memory SQLite DB** (the `--dev-url`)
3. **Applies current migrations** (none, since it's initial) to that temp DB
4. **Compares**: temp DB schema vs. Ent schema
5. **Generates SQL** to make temp DB match Ent schema = `CREATE TABLE` statements
6. **Writes** that SQL to `ent/migrate/migrations/<timestamp>_initial.sql`

---

## The `--dev-url` Parameters (SQLite-specific)

| Param | Purpose |
|-------|---------|
| `mode=memory` | In-memory DB (fast, ephemeral) |
| `cache=shared` | Allows multiple connections to share the same in-memory DB |
| `_fk=1` | Enables foreign key enforcement (SQLite defaults to OFF) |

---

## Output

**Input**: Your Go structs in `ent/schema/*.go`  
**Output**: `ent/migrate/migrations/20241216120000_initial.sql` containing:

```sql
-- Users table
CREATE TABLE users (...);
-- Blogs table  
CREATE TABLE blogs (...);
-- Foreign keys, indexes, etc.
```

---

## Why This Pattern?

| Goal | How Atlas Achieves It |
|------|----------------------|
| **Schema as code** | Ent schema (Go) = source of truth |
| **No manual SQL** | Atlas computes diff automatically |
| **Safe defaults** | Dev URL = throwaway DB, no risk to real data |
| **Versioned** | Timestamped files in `migrations/` = git history |
| **Reproducible** | Same command → same output (deterministic) |

---

## Next Step

After this, you **apply** it to a real DB (done in `step2-apply`):

```bash
atlas migrate apply \
  --dir "file://ent/migrate/migrations" \
  --url "sqlite://ent.db?cache=shared&_fk=1"
```

That creates `ent.db` with the tables.

---

## Run It

```bash
cd step1-initial
./run.sh
```