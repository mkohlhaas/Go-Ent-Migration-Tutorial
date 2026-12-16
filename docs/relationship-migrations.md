# Relationship Migrations: Why They're Harder Than Column Changes

> **Adding a column = data model change**  
> **Changing a relationship = data model + integrity + query API change**

---

## The Coupling Problem

When you change a relationship cardinality (O2O ↔ O2M, O2M ↔ M2M), **three layers must change in lockstep**:

```
┌─────────────────────────────────────────────────────────────────────┐
│  ENT SCHEMA (Go)                                                    │
│  ──────────────────────                                             │
│  edge.To("profile").Unique()    ───►  edge.To("profiles")          │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│  SQL MIGRATION                                                      │
│  ─────────────────                                                  │
│  DROP UNIQUE CONSTRAINT profiles_user_id_key                        │
│  CREATE INDEX idx_profiles_user_id ON profiles(user_id)            │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│  APP CODE                                                           │
│  ─────────                                                          │
│  user.Profile     ───►  user.Profiles                               │
│  .QueryProfile()  ───►  .QueryProfiles()                            │
│  GraphQL/API: single object  ───►  array                            │
└─────────────────────────────────────────────────────────────────────┘
```

**Easy to miss one layer** — and the app breaks.

---

## What Changes at SQL Level

| Aspect | O2O (One-to-One) | O2M (One-to-Many) |
|--------|------------------|-------------------|
| **Foreign key location** | Either side (Ent picks) | Always on "many" side |
| **Unique constraint** | **Yes** on FK column | **No** unique constraint |
| **Index** | Unique index on FK | Regular (non-unique) index on FK |
| **Data rule** | At most 1 child per parent | Many children per parent |

### Example: `User` — `Profile`

**O2O (current):**
```sql
-- profiles table
user_id BIGINT UNIQUE REFERENCES users(id)  -- unique FK
```

**O2M (target):**
```sql
-- profiles table  
user_id BIGINT REFERENCES users(id)  -- no UNIQUE
```

---

## Migration Steps Required

### 1. Drop the unique constraint (safe — relaxes restriction)
```sql
ALTER TABLE profiles DROP CONSTRAINT profiles_user_id_key;
```

### 2. Data validation (critical for O2M → O2O, optional for O2O → O2M)
- **O2O → O2M**: Existing data is *always valid* (no duplicates possible under O2O)
- **O2M → O2O**: Must **deduplicate or reject** rows violating uniqueness first

### 3. Update Ent schema
```go
// Before (O2O)
func (User) Edges() []ent.Edge {
    return []ent.Edge{
        edge.To("profile", Profile.Type).Unique(),
    }
}

// After (O2M)
func (User) Edges() []ent.Edge {
    return []ent.Edge{
        edge.To("profiles", Profile.Type),  // plural, no .Unique()
    }
}
```

### 4. Regenerate migration
```bash
atlas migrate diff o2o_to_o2m \
  --dir file://migrations \
  --to "ent://./ent/schema" \
  --dev-url "postgres://..."
```

---

## Production Safety Checklist

| Step | O2O → O2M | O2M → O2O |
|------|-----------|-----------|
| **1. Backup** | ✅ Required | ✅ Required |
| **2. Check for duplicates** | N/A | `SELECT user_id, COUNT(*) FROM profiles GROUP BY user_id HAVING COUNT(*) > 1` |
| **3. Resolve duplicates** | N/A | Delete/archive/merge before migration |
| **4. Drop unique constraint** | ✅ Safe | ❌ Only after step 3 |
| **5. Add non-unique index** | ✅ Optional (perf) | ✅ Optional |
| **6. Deploy app code** | After migration | After migration + data fix |
| **7. Verify** | ✅ | ✅ |

---

## What Atlas Generates

| Direction | Generated SQL |
|-----------|---------------|
| **O2O → O2M** | `DROP CONSTRAINT` + `CREATE INDEX` (non-unique) |
| **O2M → O2O** | `CREATE UNIQUE INDEX` — **DANGEROUS** (fails if duplicates exist) |

**MigrationPilot will flag:**
- `DROP CONSTRAINT` → safe (relaxing)
- `CREATE UNIQUE INDEX` → high risk (will block if duplicates exist)

---

## Recommended Workflow

```bash
# 1. Generate migration from Ent schema change
atlas migrate diff o2o_to_o2m --dir file://migrations --to "ent://..." --dev-url "..."

# 2. REVIEW the generated SQL carefully:
#    - DROP UNIQUE CONSTRAINT (safe for O2O→O2M)
#    - CREATE INDEX (non-unique)
#    - NO data migration needed for O2O→O2M

# 3. Lint
migrationpilot lint ./migrations

# 4. Test on PRODUCTION DATA COPY
atlas migrate apply --dir file://migrations --url "postgres://staging-copy"

# 5. Deploy app code (handles plural edge)

# 6. Apply to prod
atlas migrate apply --dir file://migrations --url "postgres://prod"
```

---

## Key Insight

> **The migration is the *easy* part.**  
> The app code ripple effect (queries, edges, serialization, GraphQL, tests) is where the real work lives.

| Change Type | Migration Complexity | App Code Ripple |
|-------------|---------------------|-----------------|
| Add column (`age`) | Low | Low (1 field) |
| Add relationship | Medium | Medium (new edge) |
| **Change cardinality** | **Medium-High** | **High (singular→plural everywhere)** |
| Split/merge entities | High | Very High |

---

## When to Use This Pattern

| If you're... | Do this |
|--------------|---------|
| Changing `edge.To("x").Unique()` → `edge.To("x")` | Follow O2O→O2M workflow |
| Changing `edge.To("x")` → `edge.To("x").Unique()` | **Stop** — audit data first, then O2M→O2O workflow |
| Adding new relationship | Standard `atlas migrate diff` + app code |
| Removing relationship | Standard `atlas migrate diff` + app code cleanup |

---

## Summary

| Factor | Simple Column | Relationship Change |
|--------|---------------|---------------------|
| SQL statements | 1 `ALTER TABLE` | `DROP CONSTRAINT` + `CREATE INDEX` |
| Data validation | None | Required for O2M→O2O |
| App code changes | 1 field | Singular→plural, queries, API, tests |
| Rollback risk | Low | High (data integrity) |
| Testing scope | Unit + integration | Full regression suite |

**Treat relationship changes as multi-layer refactors, not simple migrations.**