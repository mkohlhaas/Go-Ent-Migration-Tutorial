#!/bin/bash
set -e

echo "=== Step 4: Custom Migrations ==="
echo ""
echo "This step demonstrates editing a migration file for complex changes."
echo "Example: Adding a column with a default value and backfilling data."
echo ""

# Copy database from previous step if it exists (enables step-by-step workflow)
if [ -f "../step3-add-field/ent.db" ]; then
    echo "📂 Copying database from step3-add-field..."
    cp ../step3-add-field/ent.db ent.db
else
    echo "⚠️  No database found from step3-add-field. Run step3-add-field first for incremental migration demo."
    echo "   Creating fresh database (will apply all migrations from scratch)..."
fi

# Show current migration files
echo "📁 Current migrations:"
ls -la ent/migrate/migrations/

# Regenerate Ent code to pick up the new 'published' field
echo ""
echo "📦 Regenerating Ent code (for 'published' field)..."
ent generate ./ent/schema

# Plan migration with Atlas (this will generate a standard migration)
echo ""
echo "📋 Planning migration with Atlas..."
atlas migrate diff add_published \
  --dir "file://ent/migrate/migrations" \
  --to "ent://ent/schema" \
  --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"

echo ""
echo "Atlas-generated migration:"
cat ent/migrate/migrations/*_add_published.sql

# Now let's customize it - add backfill logic
echo ""
echo "🔧 Customizing migration (adding backfill for existing rows)..."
# Read the generated migration, then create a custom version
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

# Re-hash after adding new migration
echo ""
echo "🔐 Updating migration hash..."
atlas migrate hash --dir "file://ent/migrate/migrations"

# Apply it
echo ""
echo "🗄️  Applying custom migration..."
atlas migrate apply \
  --dir "file://ent/migrate/migrations" \
  --url "sqlite://ent.db?cache=shared&_fk=1"

echo ""
echo "📊 Updated database schema (blogs table):"
sqlite3 ent.db ".schema blogs"

echo ""
echo "🏃 Running Go app..."
go run main.go

echo ""
echo "✅ Step 4 complete!"
echo ""
echo "Migration history:"
sqlite3 ent.db "SELECT version, description FROM atlas_schema_revisions;"
echo ""
echo "Next: cd ../step5-lint && ./run.sh"