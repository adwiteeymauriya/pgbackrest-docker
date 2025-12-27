#!/bin/bash
# Don't use set -e as we handle errors manually

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test counters
TESTS_PASSED=0
TESTS_FAILED=0

# Helper functions
log_info() {
    echo -e "${YELLOW}[INFO]${NC} $1"
}

log_pass() {
    echo -e "${GREEN}[PASS]${NC} $1"
    ((TESTS_PASSED++))
}

log_fail() {
    echo -e "${RED}[FAIL]${NC} $1"
    ((TESTS_FAILED++))
}

# Cleanup function
cleanup() {
    log_info "Cleaning up test environment..."
    docker compose -f docker-compose.test.yml down -v --remove-orphans 2>/dev/null || true
}

# Run command in pgbackrest container
run_pgbackrest() {
    docker compose -f docker-compose.test.yml exec -T pgbackrest "$@"
}

# Run command in postgres container
run_postgres() {
    docker compose -f docker-compose.test.yml exec -T postgres "$@"
}

# Main test execution
main() {
    cd "$(dirname "$0")"

    echo "============================================"
    echo "  pgBackRest Docker E2E Tests"
    echo "============================================"
    echo ""

    # Cleanup any previous test run
    cleanup

    # ===========================================
    # Test 1: Build and start containers
    # ===========================================
    log_info "Test 1: Building and starting test containers..."
    if docker compose -f docker-compose.test.yml up -d --build; then
        log_pass "Containers started successfully"
    else
        log_fail "Failed to start containers"
        exit 1
    fi

    # Wait for containers to be ready
    log_info "Waiting for PostgreSQL to be ready..."
    sleep 5

    # ===========================================
    # Test 2: Verify pgBackRest version
    # ===========================================
    log_info "Test 2: Checking pgBackRest version..."
    VERSION=$(run_pgbackrest pgbackrest version 2>&1)
    if echo "$VERSION" | grep -q "pgBackRest"; then
        log_pass "pgBackRest version: $VERSION"
    else
        log_fail "Could not get pgBackRest version"
    fi

    # ===========================================
    # Test 3: Verify PostgreSQL connection
    # ===========================================
    log_info "Test 3: Verifying PostgreSQL connection..."
    if run_postgres psql -U postgres -c "SELECT 1" > /dev/null 2>&1; then
        log_pass "PostgreSQL connection successful"
    else
        log_fail "PostgreSQL connection failed"
    fi

    # ===========================================
    # Test 4: Check PostgreSQL archive mode
    # ===========================================
    log_info "Test 4: Checking PostgreSQL archive mode..."
    ARCHIVE_MODE=$(run_postgres psql -U postgres -t -c "SHOW archive_mode;" | tr -d ' ')
    if [ "$ARCHIVE_MODE" = "on" ]; then
        log_pass "PostgreSQL archive_mode is ON"
    else
        log_fail "PostgreSQL archive_mode is OFF (got: $ARCHIVE_MODE)"
    fi

    # ===========================================
    # Test 5: Create stanza
    # ===========================================
    log_info "Test 5: Creating pgBackRest stanza..."
    if run_pgbackrest pgbackrest --stanza=test stanza-create 2>&1; then
        log_pass "Stanza created successfully"
    else
        log_fail "Stanza creation failed"
    fi

    # ===========================================
    # Test 6: Check stanza info
    # ===========================================
    log_info "Test 6: Checking stanza info..."
    STANZA_INFO=$(run_pgbackrest pgbackrest --stanza=test info 2>&1)
    if echo "$STANZA_INFO" | grep -q "stanza: test"; then
        log_pass "Stanza info retrieved successfully"
    else
        log_fail "Stanza info check failed"
    fi

    # ===========================================
    # Test 7: Insert test data
    # ===========================================
    log_info "Test 7: Inserting test data into PostgreSQL..."
    run_postgres psql -U postgres -d testdb -c "
        CREATE TABLE IF NOT EXISTS test_data (
            id SERIAL PRIMARY KEY,
            name VARCHAR(100),
            created_at TIMESTAMP DEFAULT NOW()
        );
        INSERT INTO test_data (name) VALUES ('test1'), ('test2'), ('test3');
    " > /dev/null 2>&1

    ROW_COUNT=$(run_postgres psql -U postgres -d testdb -t -c "SELECT COUNT(*) FROM test_data;" | tr -d ' ')
    if [ "$ROW_COUNT" = "3" ]; then
        log_pass "Test data inserted: $ROW_COUNT rows"
    else
        log_fail "Test data insertion failed (expected 3, got: $ROW_COUNT)"
    fi

    # ===========================================
    # Test 8: Run full backup (skip archive check for test env)
    # ===========================================
    log_info "Test 8: Running full backup..."
    if run_pgbackrest pgbackrest --stanza=test --type=full --archive-check=n backup 2>&1; then
        log_pass "Full backup completed"
    else
        log_fail "Full backup failed"
    fi

    # ===========================================
    # Test 9: Verify backup exists
    # ===========================================
    log_info "Test 9: Verifying backup exists..."
    BACKUP_INFO=$(run_pgbackrest pgbackrest --stanza=test info 2>&1)
    if echo "$BACKUP_INFO" | grep -q "full backup"; then
        log_pass "Backup verified in repository"
    else
        log_fail "Backup not found in repository"
    fi

    # ===========================================
    # Test 10: Insert more data and run incremental
    # ===========================================
    log_info "Test 10: Running incremental backup..."
    run_postgres psql -U postgres -d testdb -c "
        INSERT INTO test_data (name) VALUES ('incremental1'), ('incremental2');
    " > /dev/null 2>&1

    if run_pgbackrest pgbackrest --stanza=test --type=incr --archive-check=n backup 2>&1; then
        log_pass "Incremental backup completed"
    else
        log_fail "Incremental backup failed"
    fi

    # ===========================================
    # Test 11: Verify backup integrity
    # ===========================================
    log_info "Test 11: Verifying backup integrity..."
    if run_pgbackrest pgbackrest --stanza=test verify 2>&1; then
        log_pass "Backup verification passed"
    else
        log_fail "Backup verification failed"
    fi

    # ===========================================
    # Summary
    # ===========================================
    echo ""
    echo "============================================"
    echo "  Test Summary"
    echo "============================================"
    echo -e "  ${GREEN}Passed:${NC} $TESTS_PASSED"
    echo -e "  ${RED}Failed:${NC} $TESTS_FAILED"
    echo "============================================"

    # Cleanup
    cleanup

    # Exit with appropriate code
    if [ $TESTS_FAILED -gt 0 ]; then
        echo -e "${RED}Some tests failed!${NC}"
        exit 1
    else
        echo -e "${GREEN}All tests passed!${NC}"
        exit 0
    fi
}

# Run main function
main "$@"
