#!/bin/sh
# Run every automated suite. None of them builds or registers a plugin.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
"$root/WrapperApplication/Tests/run.sh"
"$root/ControlGeometry/Tests/run.sh"
"$root/MotionTiming/Tests/run.sh"
"$root/PoseLanes/Tests/run.sh"
"$root/RenderSupport/Tests/run.sh"
"$root/ShaderSupport/Tests/run.sh"
"$root/CodeEditor/Tests/run.sh"
"$root/OnScreenControls/Tests/run.sh"
"$root/InspectorControls/Tests/run.sh"
"$root/PluginHost/Tests/run.sh"
"$root/Text/Tests/run.sh"
# A committed Motion template publishes its plugin's controls in registration
# order, so a parameter change that is not regenerated would ship an inspector
# that no longer matches the code.
if ls "$root"/*/Template/template.json >/dev/null 2>&1; then
  "$root/scripts/motion-template.py" check
fi
