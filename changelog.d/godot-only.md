### Removed

- **The terminal frontend and the MCP server.** Godot is the only frontend. `carrier play`, `carrier fight` and `carrier mcp` are gone, and `carrier crack` and `carrier breach` only run their bot simulations (`--sim N`). `carrier gen`, `sim`, `rules` and `replay` remain as dev tools; `replay` now prints the event log. The `macOS binary` workflow, which built the terminal game for playtesters, is gone too: the Godot workflow ships the Mac download.
