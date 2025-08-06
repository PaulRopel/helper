# AGENTS.md

## Build/Lint/Test Commands
- Lint: `shellcheck cleanup_mac.sh`
- Run script: `./cleanup_mac.sh [--dry-run] [--verbose]`
- No automated tests; verify via dry-run output

## Code Style Guidelines
- Indentation: 4 spaces
- Function names: snake_case
- Always start scripts with `set -e`
- Local variables within functions
- ANSI color codes for output (see print_color)
- Comments before function declarations
- Use safe_du() for directory size checks
- Check directory existence before operations
- Handle errors with explicit return codes
- Prefer absolute paths for file operations

## Security Notes
- Avoids rm -i (non-interactive deletes)
- Never commits secrets (no config files present)