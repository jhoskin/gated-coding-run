# shellcheck shell=bash
# AC-01: the plugin passes validation. Needs the claude CLI.
command -v claude >/dev/null 2>&1 || abort "the claude CLI is not on PATH"
run_in "$PLUGIN" claude plugin validate . --strict
expect_rc "claude plugin validate . --strict exits 0" 0
