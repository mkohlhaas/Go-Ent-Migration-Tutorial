#!/bin/bash
set -e

echo "=== Step 3: Add Field & Plan Incremental Migration ==="
echo ""
echo "This step:"
echo "  1. Schema has 'age' field added to User (see ent/schema/user.go)"
echo "  2. Regenerates Ent code"
echo "  3. Plans incremental migration with Atlas"
echo "  4. Applies it to the database"
echo ""

# Copy database from previous step if it exists (enables step-by-step workflow)
if [ -f "../step2-apply/ent.db" ]; then
    echo "📂 Copying database from step2-apply..."
    cp ../step2-apply/ent.db ent.db
else
    echo "⚠️  No database found from step2-apply. Run step2-apply first for incremental migration demo."
    echo "   Creating fresh database (will apply all migrations from scratch)..."
fi

# Regenerate Ent code
echo "📦 Regenerating Ent code..."
ent generate ./ent/schema

# Plan incremental migration
echo "📋 Planning 'add_age' migration..."
atlas migrate diff add_age \
  --dir "file://ent/migrate/migrations" \
  --to "ent://ent/schema" \
  --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"

echo ""
echo "New migration file:"
cat ent/migrate/migrations/*_add_age.sql

# Re-hash after adding new migration
echo ""
echo "🔐 Updating migration hash..."
atlas migrate hash --dir "file://ent/migrate/migrations"

# Apply migration
echo ""
echo "🗄️  Applying migration to ent.db..."
atlas migrate apply \
  --dir "file://ent/migrate/migrations" \
  --url "sqlite://ent.db?cache=shared&_fk=1"

echo ""
echo "📊 Updated database schema (users table):"
sqlite3 ent.db ".schema users"

echo ""
echo "🏃 Running Go app..."
go run main.go

echo ""
echo "✅ Step 3 complete!"
echo ""
echo "Migration history:"
sqlite3 ent.db "SELECT version, description FROM atlas_schema_revisions;"
echo ""
echo "Next: cd ../step4-custom && ./run.sh"