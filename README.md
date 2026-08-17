# Codex Ultra Local Patcher

> Unofficial local customization for the Codex desktop app. Not affiliated with or endorsed by OpenAI.

This project applies a small, guarded patch to an already-installed macOS Codex desktop app:

- shows `Ultra` in the model picker when the installed model exposes it;
- skips the extra Ultra + Full Access confirmation dialog;
- keeps the existing local `danger-full-access` and `approval_policy` settings;
- optionally watches for app updates and reapplies the patch after a new version is installed.

The patcher never downloads or redistributes Codex, does not contain OpenAI application code, and does not handle credentials. It only edits the local `app.asar` and ad-hoc signs the local app bundle.

## Risks

Ultra with Full Access can run commands, access the network, and edit files without an approval prompt. Use this only on a machine and account where that risk is acceptable. This project is not an official OpenAI customization API, and updates may change the code layout or restore the official app bundle.

The script is fail-closed: if the expected patterns are missing or ambiguous, it logs a skip and does not modify the app.

## Install

```bash
git clone https://github.com/vincent-liuc/codex-ultra-local-patcher.git
cd codex-ultra-local-patcher
./install.sh
```

The installer creates a per-version backup under `~/.codex/auto-ultra-patch/` and installs a user LaunchAgent that checks once per minute. Restart Codex after an update so the running process loads the patched resources.

To apply once without installing the watcher:

```bash
./patch.sh
```

## Remove

```bash
./uninstall.sh
```

Removal disables the watcher and removes only this project's script and LaunchAgent. It does not delete app backups. Restore the relevant `app.asar.before` backup manually if needed, then reinstall the official app to restore its original signature.

## License

MIT. OpenAI trademarks, application code, and assets remain the property of their respective owners.
