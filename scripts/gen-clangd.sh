#!/usr/bin/env bash
# Configure source indexing after a Debug build.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
derived=${KF_DERIVED_DATA:-$root/DerivedData/Keyframeless}
sdk=$(xcrun --show-sdk-path)
python3 - "$root" "$derived" "$sdk" <<'PY'
import json, sys
from pathlib import Path
root, derived, sdk = map(Path, sys.argv[1:])
products = derived / 'Build/Products/Debug'
sdkframeworks = '-F/Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks'
base = ['-fmodules', '-fobjc-arc', '-isysroot', str(sdk), '-F'+str(products), '-F/Library/Developer/Frameworks']
modulemaps = derived/'Build/Intermediates.noindex/GeneratedModuleMaps'
# Components that compile against FxPlug headers, and the packages each imports.
fxplug = {'Text', 'OnScreenControls', 'PluginHost'}
dependencies = {
    'Text': ['WrapperApplication', 'RenderSupport', 'OnScreenControls', 'ControlGeometry', 'InspectorControls', 'PluginHost'],
    'OnScreenControls': ['ControlGeometry', 'RenderSupport'],
}
blocks = []
for component, path in [('Text', 'Text/Text'), ('WrapperApplication', 'WrapperApplication/Sources'),
                        ('ControlGeometry', 'ControlGeometry/Sources'), ('RenderSupport', 'RenderSupport/Sources'),
                        ('OnScreenControls', 'OnScreenControls/Sources'), ('InspectorControls', 'InspectorControls/Sources'),
                        ('PluginHost', 'PluginHost/Sources')]:
    flags = list(base)
    flags += ['-I'+str(p) for p in sorted({h.parent for h in (root/path).rglob('*.h')})]
    if component in fxplug: flags += [sdkframeworks]
    for module in dependencies.get(component, []):
        flags += ['-I'+str(root/module/'Sources'/module/'include')]
        modulemap = modulemaps/(module+'.modulemap')
        if modulemap.exists(): flags += ['-fmodule-map-file='+str(modulemap)]
    blocks += ['If:\n  PathMatch: '+component+'/.*\nCompileFlags:\n  Add: '+json.dumps(flags)]
(root/'.clangd').write_text('\n---\n'.join(blocks)+'\n')
print('Updated', root/'.clangd')
PY
