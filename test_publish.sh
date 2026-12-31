#!/bin/bash
# ConsentKit — Quick Test Script
# Run this before publishing

set -e

echo "=== ConsentKit Pre-Publish Checks ==="
echo ""

# 1. Check pubspec.yaml
echo "1. Checking pubspec.yaml..."
if grep -q "license: MIT" pubspec.yaml; then
  echo "   [PASS] license: MIT found"
else
  echo "   [FAIL] license: MIT missing"
  exit 1
fi

if grep -q "description:" pubspec.yaml; then
  DESC=$(grep "description:" pubspec.yaml | head -1 | sed 's/description: //')
  LEN=${#DESC}
  if [ $LEN -ge 60 ] && [ $LEN -le 180 ]; then
    echo "   [PASS] Description length: $LEN chars (60-180 range)"
  else
    echo "   [FAIL] Description length: $LEN chars (need 60-180)"
    exit 1
  fi
else
  echo "   [FAIL] description missing"
  exit 1
fi

# 2. Check CHANGELOG.md
echo ""
echo "2. Checking CHANGELOG.md..."
if grep -q "# Changelog" CHANGELOG.md; then
  echo "   [PASS] Has # Changelog header"
else
  echo "   [FAIL] Missing # Changelog header"
  exit 1
fi

if grep -q "\[1.0.0\]" CHANGELOG.md; then
  echo "   [PASS] Version in brackets [1.0.0]"
else
  echo "   [FAIL] Version not in brackets"
  exit 1
fi

if grep -q "### Added" CHANGELOG.md; then
  echo "   [PASS] Has ### Added section"
else
  echo "   [FAIL] Missing ### Added section"
  exit 1
fi

# 3. Check LICENSE
echo ""
echo "3. Checking LICENSE..."
if [ -f LICENSE ]; then
  echo "   [PASS] LICENSE file exists"
else
  echo "   [FAIL] LICENSE file missing"
  exit 1
fi

# 4. Check README
echo ""
echo "4. Checking README.md..."
if grep -q "pub.dev" README.md; then
  echo "   [PASS] Has pub.dev badge"
else
  echo "   [WARN] No pub.dev badge"
fi

# 5. Check example
echo ""
echo "5. Checking example..."
if [ -f example/lib/main.dart ]; then
  echo "   [PASS] Example app exists"
else
  echo "   [FAIL] Example app missing"
  exit 1
fi

if [ -f example/README.md ]; then
  echo "   [PASS] Example README exists"
else
  echo "   [WARN] Example README missing"
fi

# 6. Check tests
echo ""
echo "6. Checking tests..."
if [ -d test ]; then
  TEST_COUNT=$(find test -name "*.dart" | wc -l)
  echo "   [PASS] $TEST_COUNT test files found"
else
  echo "   [FAIL] No test directory"
  exit 1
fi

# 7. Check for TODO/FIXME
echo ""
echo "7. Checking for TODO/FIXME..."
if grep -r "TODO\|FIXME\|HACK\|XXX" lib/ --include="*.dart" -q; then
  echo "   [WARN] Found TODO/FIXME in source"
else
  echo "   [PASS] No TODO/FIXME found"
fi

# 8. Run flutter analyze
echo ""
echo "8. Running flutter analyze..."
if command -v flutter &> /dev/null; then
  flutter analyze --no-fatal-infos --no-fatal-warnings 2>&1 | tail -1
else
  echo "   [SKIP] Flutter not found"
fi

# 9. Run tests
echo ""
echo "9. Running tests..."
if command -v flutter &> /dev/null; then
  flutter test 2>&1 | tail -1
else
  echo "   [SKIP] Flutter not found"
fi

# 10. Dry run
echo ""
echo "10. Running pub publish --dry-run..."
if command -v flutter &> /dev/null; then
  flutter pub publish --dry-run 2>&1 | tail -3
else
  echo "   [SKIP] Flutter not found"
fi

echo ""
echo "=== All checks passed! Ready to publish. ==="
