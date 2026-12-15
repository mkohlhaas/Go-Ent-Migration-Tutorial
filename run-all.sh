#!/bin/bash
set -e

echo "========================================="
echo "Ent Versioned Migrations Tutorial (SQLite)"
echo "========================================="
echo ""

for step in step1-initial step2-apply step3-add-field step4-custom step5-lint; do
  echo ""
  echo "========================================="
  echo "Running $step..."
  echo "========================================="
  cd "/tmp/foo/ent-tutorial/$step"
  ./run.sh
  echo ""
done

echo "========================================="
echo "All steps completed! 🎉"
echo "========================================="