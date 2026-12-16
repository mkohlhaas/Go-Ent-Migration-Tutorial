# Step 5: Verifying Migration Safety

This step performs structured migration safety review for SQLite databases.

---

## The Atlas Pro Limitation

> **`atlas migrate lint` requires Atlas Pro (paid/cloud) — not available in Community Edition.**

| Feature | Atlas Community | Atlas Pro |
|---------|----------------|-----------|
| `migrate diff` | ✅ Free | ✅ |
| `migrate apply` | ✅ Free | ✅ |
| `migrate hash` | ✅ Free | ✅ |
| **`migrate lint`** | ❌ **Pro only** | ✅ |

Since this tutorial uses **SQLite** (and Atlas Pro lint doesn't support SQLite anyway), we use a **structured manual review** instead.

---

## What This Step Does

1. **Structured safety review** of each migration file:
   - Destructive operations (DROP TABLE, DROP COLUMN)
   - Lock-heavy operations (table rebuilds)
   - NOT NULL columns without DEFAULT
   - Backfill verification
   - Foreign key changes
   - Unique constraint changes

2. **Applies all migrations to a fresh database** — verifies they work from scratch

3. **Shows final schema and complete migration history**

---

## For PostgreSQL: Free Automated Alternatives

If you use **PostgreSQL**, you have free linting options:

| Tool | Command | Rules |
|------|---------|-------|
| **MigrationPilot** | `npx migrationpilot check ./migrations` | 112 rules, real PG parser |
| **Squawk** | `squawk lint ./migrations` | ~30 rules, Postgres-focused |
| **pg-migration-lint** | `pg-migration-lint ./migrations` | ~20 rules |

All are **free, open-source, no cloud account required**.

---

## Run It

```bash
cd step5-lint
./run.sh
```

---

## Expected Output

```
🔍 Reviewing migrations for safety patterns...

--- Reviewing: 20261215193310_initial.sql ---
[SQL shown]
🔎 Safety checks:
  ✅ No destructive operations
  ✅ No table rebuilds
  ✅ NOT NULL columns have DEFAULT or are on new tables
  ✅ No foreign key changes
  ⚠️  UNIQUE CHANGE: Unique constraint modified - verify no duplicates

--- Reviewing: 20261215210000_add_published_custom.sql ---
[SQL shown]
🔎 Safety checks:
  ✅ No destructive operations
  ✅ No table rebuilds
  ✅ NOT NULL columns have DEFAULT
  ✅ Backfill present for new NOT NULL column
  ✅ No foreign key changes
  ✅ No unique constraint changes

⚠️  1 potential issues found - review carefully before production

🗄️  Applying all migrations to fresh database...
[applies successfully]

📊 Final database schema: [shown]
📋 Complete migration history: [shown]

✅ Tutorial complete!
```

---

## Key Takeaway

> **Automated linting = PostgreSQL (MigrationPilot, Squawk)**  
> **SQLite = Structured manual review (this step)**

The review logic in `run.sh` is portable — adapt it for your CI/CD pipeline regardless of database.