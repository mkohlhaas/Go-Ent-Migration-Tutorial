#!/bin/bash
set -e

echo "========================================="
echo "Production Workflow: Persistent Database"
echo "========================================="
echo ""
echo "This simulates real production deployment:"
echo "  - Same database survives all migrations"
echo "  - Data persists across schema changes"
echo "  - Migration history accumulates"
echo "  - Seed data only added ONCE (Step 2)"
echo ""

# Clean start
rm -f ent.db shared-ent.db
rm -rf shared-migrations

# ============================================================
# STEP 1: Plan initial migration (no DB needed)
# ============================================================
echo "========================================="
echo "STEP 1: Plan Initial Migration"
echo "========================================="
cd step1-initial
./run.sh

# Copy migration files to shared location
mkdir -p ../shared-migrations
cp -r ent/migrate/migrations/* ../shared-migrations/
cd ..

# ============================================================
# STEP 2: Create database, apply initial migration, SEED DATA
# ============================================================
echo ""
echo "========================================="
echo "STEP 2: Create DB + Apply Initial + Seed Data"
echo "========================================="
cd step2-apply

# Use shared migrations
rm -rf ent/migrate/migrations
cp -r ../shared-migrations ent/migrate/migrations

# Run step 2 (creates ent.db, applies migration, runs app which seeds data)
./run.sh

# Copy database to shared location for next steps
cp ent.db ../shared-ent.db

# Show seeded data
echo ""
echo "📊 Seeded data in database:"
sqlite3 ent.db "SELECT name, email FROM users;"
sqlite3 ent.db "SELECT title, body FROM blogs;"

cd ..

# ============================================================
# STEP 3: Add 'age' field to existing database with data
# ============================================================
echo ""
echo "========================================="
echo "STEP 3: Add 'age' Field (Data Persists!)"
echo "========================================="
cd step3-add-field

# Use shared migrations + shared database
rm -rf ent/migrate/migrations
cp -r ../shared-migrations ent/migrate/migrations
cp ../shared-ent.db ent.db

# Run migration ONLY (no Go app - it would re-seed)
echo "📦 Regenerating Ent code..."
ent generate ./ent/schema

echo "📋 Planning 'add_age' migration..."
atlas migrate diff add_age \
  --dir "file://ent/migrate/migrations" \
  --to "ent://ent/schema" \
  --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"

echo ""
echo "New migration file:"
cat ent/migrate/migrations/*_add_age.sql

echo ""
echo "🔐 Updating migration hash..."
atlas migrate hash --dir "file://ent/migrate/migrations"

echo ""
echo "🗄️  Applying migration (NO re-seed)..."
atlas migrate apply \
  --dir "file://ent/migrate/migrations" \
  --url "sqlite://ent.db?cache=shared&_fk=1"

# Copy updated migrations + database forward
cp ent/migrate/migrations/* ../shared-migrations/
cp ent.db ../shared-ent.db

# Verify data persisted + new column
echo ""
echo "📊 Data after adding 'age' column (age is NULL for existing users):"
sqlite3 ent.db "SELECT name, email, age FROM users;"
sqlite3 ent.db "SELECT title FROM blogs;"

cd ..

# ============================================================
# STEP 4: Add 'published' with custom backfill
# ============================================================
echo ""
echo "========================================="
echo "STEP 4: Custom Migration - 'published' + Backfill"
echo "========================================="
cd step4-custom

# Use shared migrations + shared database
rm -rf ent/migrate/migrations
cp -r ../shared-migrations ent/migrate/migrations
cp ../shared-ent.db ent.db

# Run migration ONLY (no Go app)
echo "📦 Regenerating Ent code (for 'published' field)..."
ent generate ./ent/schema

echo "📋 Planning migration with Atlas..."
atlas migrate diff add_published \
  --dir "file://ent/migrate/migrations" \
  --to "ent://ent/schema" \
  --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"

echo ""
echo "Atlas-generated migration:"
cat ent/migrate/migrations/*_add_published.sql

# Customize it - add backfill logic
echo ""
echo "🔧 Customizing migration (adding backfill for existing rows)..."
cat > ent/migrate/migrations/20261215210000_add_published_custom.sql << 'EOF'
-- Add column "published" to table: "blogs" with default and backfill
ALTER TABLE `blogs` ADD COLUMN `published` boolean NOT NULL DEFAULT 1;

-- Backfill: mark all existing posts as published
UPDATE `blogs` SET `published` = 1 WHERE `published` IS NULL;
EOF

# Remove the atlas-generated one
rm -f ent/migrate/migrations/*_add_published.sql

echo ""
echo "📝 Custom migration:"
cat ent/migrate/migrations/*_add_published_custom.sql

echo ""
echo "🔐 Updating migration hash..."
atlas migrate hash --dir "file://ent/migrate/migrations"

echo ""
echo "🗄️  Applying custom migration (NO re-seed)..."
atlas migrate apply \
  --dir "file://ent/migrate/migrations" \
  --url "sqlite://ent.db?cache=shared&_fk=1"

# Copy forward
cp ent/migrate/migrations/* ../shared-migrations/
cp ent.db ../shared-ent.db

# Verify data persisted + new column with default
echo ""
echo "📊 Data after adding 'published' (backfilled to TRUE):"
sqlite3 ent.db "SELECT name, email, age FROM users;"
sqlite3 ent.db "SELECT title, published FROM blogs;"

cd ..

# ============================================================
# STEP 5: Verify full migration history
# ============================================================
echo ""
echo "========================================="
echo "STEP 5: Verify Safety & Full History"
echo "========================================="
cd step5-lint

# Use shared migrations + shared database
rm -rf ent/migrate/migrations
cp -r ../shared-migrations ent/migrate/migrations
cp ../shared-ent.db ent.db

./run.sh

cd ..

# ============================================================
# FINAL SUMMARY
# ============================================================
echo ""
echo "========================================="
echo "✅ PRODUCTION WORKFLOW COMPLETE"
echo "========================================="
echo ""
echo "📁 Final database: step5-lint/ent.db"
echo "📁 All migrations: shared-migrations/"
echo ""
echo "Migration history:"
sqlite3 step5-lint/ent.db "SELECT version, description, applied FROM atlas_schema_revisions;"
echo ""
echo "Final data (3 users, 3 blogs, all survived 3 migrations):"
sqlite3 step5-lint/ent.db "SELECT name, email, age FROM users;"
sqlite3 step5-lint/ent.db "SELECT title, body, published FROM blogs;"
echo ""
echo "========================================="
echo "Key Insight: Same database, same data, evolved through migrations!"
echo "  1. Initial schema → seeded 3 users + 3 blogs"
echo "  2. Added 'age' column → NULL for existing users (no default)"
echo "  3. Added 'published' column → backfilled to TRUE for existing blogs"
echo "========================================="