# helper

Safe macOS disk cleanup utility to reclaim space by removing caches, logs, and temp files.

## Usage
`./cleanup_mac.sh [--dry-run] [--verbose]`

## Features
- Dry-run mode to preview deletions
- Interactive menu for selective cleanup
- Scans Xcode/iOS data, old downloads, large files

## Security
- Checks directory existence before operations
- Non-interactive deletes (`rm -rf`)
- Never commits secrets

## Testing
Verify via `--dry-run` output (no automated tests)

## Linting
`shellcheck cleanup_mac.sh`

## Code Style
- 4-space indentation
- snake_case functions
- ANSI color codes for output

MIT License