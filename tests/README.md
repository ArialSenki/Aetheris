# Testing Aetheris

**English** · [Español](README.es.md)

Run the following from the repository root after building. You can pass individual test names. The runner summarizes failures at the end.

```bash
./tests/ejecutar
./tests/ejecutar test-ventanas test-selector test-organizador
./tests/ejecutar test-logo test-acerca test-eter
./tests/ejecutar --todas
```

The first command runs a short selection. The last includes integration tests with additional dependencies. Each test runs in a separate process with a 150-second timeout. The runner exits with an error if any test fails.

- **Interface**. QML tests use temporary copies and modules from `stage/lib/qt6/qml`. Some require Wayland. The optional `--live` flag for `test-ui` inspects the active session and stays outside the automated suite.
- **Windows**. Lua simulates Hyprland events. When a local Aetheris profile exists, the test also validates a copy of its configuration.
- **Updates**. The test builds a local recipe and cancels the Pacman transaction in a temporary root. It needs a systemd user session.
- **Authentication and networking**. Tests use sample data. Start with `test-bloqueo-visual` for lock screen changes.

When reporting a failure, include the command, error message, Hyprland and Quickshell versions and the shortest steps to reproduce it. Remove network names, personal paths and account details from logs.
