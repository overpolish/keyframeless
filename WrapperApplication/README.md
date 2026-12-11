# WrapperApplication

PlugInKit registers an FxPlug plugin from the application that embeds it, so every plugin ships inside a wrapper application. This package is that application, apart from the Info.plist each plugin declares itself. A plugin's wrapper target links it and its `main()` is one call to `KFWrapperApplicationMain()`.

- `KFWrapperApplication.m` starts the application with a minimal menu and opens the uninstall window, which is its only interface.
- `KFInstallation.m` reads the `KFInstall` dictionary from the application's Info.plist and lists what is on disk: the application, the Motion template in either template folder, and the saved preferences. `scripts/build-pkg.sh` reads the same dictionary, so the installer and the uninstaller agree on every path.
- `KFUninstaller.m` removes the installation, unregisters the service from PlugInKit and leaves shared folders that another plugin still uses. Whatever the user cannot delete goes into one privileged command.
- `KFUninstallWindowController.m` shows the product name and version, a Keep saved defaults checkbox and the Uninstall button.

See [distribution](../Distribution/README.md) for the `KFInstall` keys and what the installer writes.

## Tests

```sh
WrapperApplication/Tests/run.sh
```

Builds the installation model with AddressSanitizer and UndefinedBehaviorSanitizer against a temporary directory tree standing in for the system: what is found, what needs privileges, how paths are quoted for the privileged command, that an ordinary removal authenticates nothing, and that a folder another plugin still uses survives. It needs no built plugin.
