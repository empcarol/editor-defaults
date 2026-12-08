# editor-defaults

Editor defaults in one TOML file, rendered into the formats editors actually
read. `.editorconfig` is the checked-in entry point; per-language indentation
and whitespace overrides live in `config/editor-defaults.toml`.

```
./bin/editor-defaults --format ini > .editorconfig
./bin/editor-defaults --format json
```

Sections map to globs: `python` -> `*.{py,pyi}`, `go` -> `*.go`, `makefile`
-> `{Makefile,*.mk}`. Anything unmapped falls back to `*`.

Tests: `bash tests/run.sh`
