# Claude Code

Installs Claude Code for the current user with [Anthropic's native installer](https://code.claude.com/docs/en/setup). Do not run it with `sudo`.

```bash
./install.sh
./test.sh
```

The command is installed in `~/.local/bin/claude` and updates itself. An existing installation, such as one made with npm, is left unchanged.

Claude Desktop is installed by the `vendor-apt` module.
