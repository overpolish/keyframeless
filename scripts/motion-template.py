#!/usr/bin/env python3
"""Build, check and install the Motion templates that publish our plug-ins to Final Cut Pro.

The published controls and their order come from the plug-in's own
`addParametersWithError:`, exported by the `ParameterExport` suite its
`<Plugin>/Tests/run.sh` runs, so the
inspector layout is changed in code rather than by republishing parameters in
Motion. Everything else comes from the skeleton in `scripts/templates` and the
per-plug-in manifest in `<Plugin>/Template/template.json`.

Usage:
  scripts/motion-template.py build     [plugin ...]
  scripts/motion-template.py check     [plugin ...]
  scripts/motion-template.py install   [--system] [plugin ...]
  scripts/motion-template.py uninstall [plugin ...]
"""

import argparse
import json
import os
import plistlib
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKELETONS = ROOT / "scripts" / "templates"
# Both locations are read by Final Cut Pro and Motion. Released builds are
# installed for every account by the package; the per-user folder is where
# Motion saves its own templates and is the one a developer can write without
# privileges. Final Cut Pro's sandbox reaches the per-user folder through a
# link to ~/Movies, so it is one folder, not two.
USER_INSTALL_ROOT = Path.home() / "Movies" / "Motion Templates.localized"
SYSTEM_INSTALL_ROOT = Path("/Library/Application Support/Final Cut Pro/Templates.localized")
INSTALL_ROOTS = (USER_INSTALL_ROOT, SYSTEM_INSTALL_ROOT)


# Motion writes the plug-in node's scene id, a filter's or a generator's, into
# the node and every publish target, and Final Cut Pro puts it in the FCPXML
# key of every parameter (`9999/<group>/<node>/2/1/<id>` for a generator in a
# title, `9999/<group>/<title background>/3/<node>/<id>` for a filter on its
# Title Background). Any value works as long as they agree, so the generator
# pins one: documents stay byte-stable and FCPXML keys never move.
PLUGIN_NODE_ID = "103006"

# Where a published parameter sits under the plug-in node: directly under a
# filter, and in the Object folder's plug-in group under a generator.
CHANNEL_PREFIX = {"Effects": "./", "Titles": "./2/1/", "Generators": "./2/1/"}

# The FxPlug protocol a template of each kind hosts.
PLUGIN_PROTOCOL = {"Effects": "FxFilter", "Titles": "FxGenerator", "Generators": "FxGenerator"}

# A title can host a filter on its Title Background, the layer Final Cut Pro
# fills with what lies under the title, instead of a generator: the filter
# then receives that picture as its source, as an effect on an adjustment
# layer does, and its parameters sit directly under it.
TITLE_BACKGROUND = "titleBackground"


def plugin_protocol(manifest):
    return "FxFilter" if manifest.get("host") == TITLE_BACKGROUND else PLUGIN_PROTOCOL.get(manifest["kind"])


def channel_prefix(manifest):
    return "./" if manifest.get("host") == TITLE_BACKGROUND else CHANNEL_PREFIX[manifest["kind"]]

# FCP 11 reads Motion 6.2 documents. A newer Motion silently writes 5.15/6.3 on
# save, which drops FCP 11 support, so the floor is pinned and checked.
OZML_VERSION = "5.14"
DISPLAY_VERSION = "6.2"

# Motion's own preset reference. Absolute, and shipped that way by every Motion
# template; pinned here so a machine-specific variant cannot leak in.
PRESET_PATH = (
    "/Applications/Motion.app/Contents/Resources/Presets/Project/en.lproj/"
    "Broadcast HD 1080.preset"
)

# Sizes the installed template carries, rendered from the plug-in's master.
THUMBNAIL_SIZES = {"large": (640, 360), "small": (192, 108)}
THUMBNAIL_DIR = "Thumbnails"


class Failure(Exception):
    pass


def manifests(names):
    found = sorted(ROOT.glob("*/Template/template.json"))
    if names:
        wanted = {name.rstrip("/") for name in names}
        found = [path for path in found if path.parts[-3] in wanted]
        missing = wanted - {path.parts[-3] for path in found}
        if missing:
            raise Failure(f"no template manifest for {', '.join(sorted(missing))}")
    if not found:
        raise Failure("no template manifests found")
    return found


def display_name(info, strings_path):
    """Resolve the FxPlug display name, which Info.plist holds as a strings key."""
    key = info["displayName"]
    if not strings_path.exists():
        return key
    text = strings_path.read_text(encoding="utf-8")
    match = re.search(rf'"{re.escape(key)}"\s*=\s*"([^"]*)"\s*;', text)
    return match.group(1) if match else key


def plugin_identity(manifest, directory):
    """The plug-in's UUID, its display name, and whether it draws on-screen controls."""
    plist_path = ROOT / manifest["plugin"]["infoPlist"]
    with plist_path.open("rb") as handle:
        plist = plistlib.load(handle)
    entries = plist["ProPlugPlugInList"]
    protocol = plugin_protocol(manifest)
    if not protocol:
        raise Failure(f"unknown template kind {manifest['kind']!r}")
    plugins = [e for e in entries if protocol in e.get("protocolNames", [])]
    if len(plugins) != 1:
        raise Failure(f"{plist_path} must register exactly one {protocol}")
    uuid = plugins[0]["uuid"]
    controls = [
        e
        for e in entries
        if "FxOnScreenControl" in e.get("protocolNames", [])
        and uuid in e.get("supportedPlugins", [])
    ]
    strings = ROOT / manifest["plugin"]["strings"]
    return uuid, display_name(plugins[0], strings), bool(controls)


def export_parameters(plugin):
    """Run the plug-in's parameter registration and read back the ordered result."""
    runner = ROOT / plugin / "Tests" / "run.sh"
    if not runner.exists():
        raise Failure(f"{runner} is missing; the exporter runs through it")
    with tempfile.TemporaryDirectory() as scratch:
        out = Path(scratch) / "parameters.json"
        environment = dict(os.environ, KF_TEST_SUITES="ParameterExport")
        result = subprocess.run(
            [str(runner), str(out)], env=environment, cwd=ROOT, capture_output=True, text=True
        )
        if result.returncode != 0:
            raise Failure(
                f"parameter export failed\n{result.stdout}{result.stderr}"
            )
        return json.loads(out.read_text())


def hidden_published(manifest):
    """The hidden parameters the plug-in shows later, by ID: the manifest's
    "publishHidden", of IDs and "first-last" ranges."""
    ids = set()
    for entry in manifest.get("publishHidden", []):
        if isinstance(entry, int):
            ids.add(entry)
        else:
            first, last = (int(part) for part in str(entry).split("-"))
            ids.update(range(first, last + 1))
    return ids


def runs(ids):
    """IDs in order, with each run of three or more consecutive ones as first-last."""
    parts, start = [], 0
    while start < len(ids):
        end = start
        while end + 1 < len(ids) and ids[end + 1] == ids[end] + 1:
            end += 1
        if end - start >= 2:
            parts.append(f"{ids[start]}-{ids[end]}")
        else:
            parts.extend(str(i) for i in ids[start : end + 1])
        start = end + 1
    return ", ".join(parts)


def published(parameters, manifest):
    """Controls the host shows, in registration order: that is the FCP inspector order.

    Hidden parameters hold values a custom view edits or the plug-in keeps for
    itself; FCPXML still reaches them by ID without their being published.
    Those the plug-in shows later are published too, since FCP shows only what
    the template published when the effect was applied.
    """
    later = hidden_published(manifest)
    return [p for p in parameters if not p["hidden"] or p["id"] in later]


def render(manifest, directory, parameters):
    skeleton = (SKELETONS / manifest["skeleton"]).read_text(encoding="utf-8")
    uuid, name, draws_controls = plugin_identity(manifest, directory)
    targets = "\n\t\t".join(
        # Motion publishes a control under its own name; a custom view's is
        # empty because the view draws its own label.
        f'<target object="{PLUGIN_NODE_ID}" channel="{channel_prefix(manifest)}{p["id"]}" '
        f'name="{escape(p["name"])}"/>'
        for p in published(parameters, manifest)
    )
    if not targets:
        raise Failure("the plug-in registers no visible controls to publish")
    document = skeleton.replace("__PUBLISH_TARGETS__", targets)
    document = document.replace("__PLUGIN_NODE_ID__", PLUGIN_NODE_ID)
    document = document.replace("__PLUGIN_UUID__", uuid)
    # Motion labels the node with the plug-in's display name; FCP matches on the UUID.
    document = document.replace("__PLUGIN_NAME__", escape(name))
    # Without this the host never instantiates the on-screen control class, so
    # drawOSC never fires even though rendering and parameters work.
    document = document.replace("__PUBLISH_OSC__", "1" if draws_controls else "0")
    return document


def escape(value):
    return value.replace("&", "&amp;").replace("<", "&lt;").replace('"', "&quot;")


def png_size(path):
    header = path.read_bytes()[:24]
    if header[:8] != b"\x89PNG\r\n\x1a\n":
        raise Failure(f"{path} is not a PNG")
    return struct.unpack(">II", header[16:24])


def derive_thumbnails(manifest, directory):
    """Render the installed sizes from the one master the plug-in keeps."""
    master = directory / manifest["thumbnail"]
    if not master.exists():
        raise Failure(f"{master.relative_to(ROOT)} is missing")
    out = directory / THUMBNAIL_DIR
    out.mkdir(exist_ok=True)
    rendered = {}
    for key, (width, height) in THUMBNAIL_SIZES.items():
        path = out / f"{key}.png"
        result = subprocess.run(
            ["sips", "-s", "format", "png", "-z", str(height), str(width), str(master),
             "--out", str(path)],
            capture_output=True, text=True,
        )
        if result.returncode != 0 or not path.exists():
            raise Failure(f"sips could not render {key}.png\n{result.stderr}")
        rendered[key] = path
    return rendered


def validate(manifest, directory, document, parameters):
    problems = []
    if f'<ozml version="{OZML_VERSION}">' not in document:
        problems.append(f"ozml version must stay at {OZML_VERSION} for FCP 11")
    if f"<displayversion>{DISPLAY_VERSION}</displayversion>" not in document:
        problems.append(f"displayversion must stay at {DISPLAY_VERSION} for FCP 11")
    for tag in ("dataValue", "defaultVal"):
        if f"<{tag}>" in document:
            problems.append(f"{tag} blobs bake plug-in defaults into the template")
    for absolute in re.findall(r"<pathURL>(/[^<]*)</pathURL>", document):
        problems.append(f"absolute media path {absolute}")
    for preset in re.findall(r"<presetPath>([^<]*)</presetPath>", document):
        if preset != PRESET_PATH:
            problems.append(f"unexpected preset path {preset}")
    identifiers = {p["id"] for p in parameters}
    for target in re.findall(r'channel="\./(\d+)"', document):
        if int(target) not in identifiers:
            problems.append(f"published channel {target} is not a registered parameter")
    _, _, draws_controls = plugin_identity(manifest, directory)
    if draws_controls and '"Publish OSC" id="10005" flags="4311744512" default="0" value="1"' not in document:
        problems.append("Publish OSC must be on, or the on-screen control never draws")
    master = directory / manifest["thumbnail"]
    if not master.exists():
        problems.append(f"missing thumbnail master {master.relative_to(ROOT)}")
    else:
        width, height = png_size(master)
        # sips resizes to exact dimensions, so a master of the wrong shape would
        # be squashed rather than cropped. Refuse it instead.
        if abs(width * 9 - height * 16) > height:
            problems.append(f"{master.relative_to(ROOT)} must be 16:9, is {width}x{height}")
        if (width, height) < THUMBNAIL_SIZES["large"]:
            problems.append(
                f"{master.relative_to(ROOT)} must be at least "
                f"{'x'.join(str(v) for v in THUMBNAIL_SIZES['large'])}, is {width}x{height}"
            )
    # The installed plugin carries the same path in its Info.plist: the package
    # stages the template from this manifest, and the uninstaller reads the
    # application's copy back. They have to agree.
    declared = plistlib.loads((ROOT / manifest["appInfoPlist"]).read_bytes())
    installed = declared.get("KFInstall", {}).get("TemplateRelativePath")
    if installed != str(template_relative(manifest)):
        problems.append(
            f"{manifest['appInfoPlist']} installs {installed!r}, "
            f"manifest says {str(template_relative(manifest))!r}"
        )
    for path in [directory / manifest["document"], directory, *directory.rglob("*")]:
        if not str(path.relative_to(ROOT)).isascii():
            problems.append(f"non-ASCII repository path {path.relative_to(ROOT)}")
    return problems


def template_relative(manifest):
    return Path(f"{manifest['kind']}.localized") / manifest["category"] / manifest["name"]


def installed_directory(manifest, root):
    return root / template_relative(manifest)


def writable(path):
    """Whether `path` could be created or replaced, testing its nearest existing parent."""
    probe = path
    while not probe.exists():
        probe = probe.parent
    return os.access(probe, os.W_OK)


def copy_template(manifest, directory, destination):
    document = directory / manifest["document"]
    if not document.exists():
        raise Failure(f"{document.relative_to(ROOT)} is missing; build it first")
    shutil.rmtree(destination, ignore_errors=True)
    destination.mkdir(parents=True)
    shutil.copyfile(document, destination / f"{manifest['name']}{document.suffix}")
    for key, path in derive_thumbnails(manifest, directory).items():
        shutil.copyfile(path, destination / f"{key}.png")


def build(paths, check):
    failed = False
    for manifest_path in paths:
        directory = manifest_path.parent
        plugin = manifest_path.parts[-3]
        manifest = json.loads(manifest_path.read_text())
        parameters = export_parameters(plugin)["parameters"]
        document = render(manifest, directory, parameters)
        target = directory / manifest["document"]
        problems = validate(manifest, directory, document, parameters)
        order = runs([p["id"] for p in published(parameters, manifest)])
        if check:
            current = target.read_text(encoding="utf-8") if target.exists() else None
            if current != document:
                problems.append(
                    f"{target.relative_to(ROOT)} is stale; run scripts/motion-template.py build"
                )
        else:
            target.write_text(document, encoding="utf-8")
            if not problems:
                derive_thumbnails(manifest, directory)
        if problems:
            failed = True
            print(f"{plugin}: template check failed", file=sys.stderr)
            for problem in problems:
                print(f"  - {problem}", file=sys.stderr)
        else:
            verb = "checked" if check else "built"
            print(f"{plugin}: {verb} {target.relative_to(ROOT)}, publishing {order}")
    return 1 if failed else 0


def install(paths, root):
    for manifest_path in paths:
        manifest = json.loads(manifest_path.read_text())
        destination = installed_directory(manifest, root)
        if not writable(destination):
            raise Failure(f"{destination} needs root; re-run with sudo")
        copy_template(manifest, manifest_path.parent, destination)
        print(f"installed {destination}")
        # The hosts read every template folder: a leftover copy in another one
        # shows up as a second identical entry.
        for other in INSTALL_ROOTS:
            duplicate = installed_directory(manifest, other)
            if other != root and duplicate.exists():
                print(f"warning: {duplicate} is also installed", file=sys.stderr)
    return 0


def stage(paths, root):
    """Lay out the templates the way an installer payload carries them."""
    for manifest_path in paths:
        manifest = json.loads(manifest_path.read_text())
        destination = installed_directory(manifest, root)
        copy_template(manifest, manifest_path.parent, destination)
        print(f"staged {destination}")
    return 0


def uninstall(paths):
    """Remove both copies, so neither location keeps a template the other replaced."""
    blocked = []
    for manifest_path in paths:
        manifest = json.loads(manifest_path.read_text())
        found = False
        for root in INSTALL_ROOTS:
            destination = installed_directory(manifest, root)
            if not destination.exists():
                continue
            found = True
            # A copy installed by the package is owned by root. Remove the rest
            # rather than stopping, and report what is left at the end.
            if not writable(destination):
                blocked.append(destination)
                continue
            shutil.rmtree(destination)
            print(f"removed {destination}")
            category = destination.parent
            if not any(category.iterdir()):
                category.rmdir()
        if not found and not blocked:
            print(f"not installed: {manifest['name']}")
    for destination in blocked:
        print(f"error: {destination} needs root; re-run with sudo", file=sys.stderr)
    return 1 if blocked else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("build", "check", "install", "stage", "uninstall"))
    parser.add_argument("plugins", nargs="*", help="plug-in directory names; default is all")
    parser.add_argument(
        "--system",
        action="store_true",
        help="install for every account, where the installer package puts it",
    )
    parser.add_argument("--into", type=Path, help="destination root for stage")
    arguments = parser.parse_args()
    try:
        paths = manifests(arguments.plugins)
        if arguments.action in ("build", "check"):
            return build(paths, arguments.action == "check")
        if arguments.action == "stage":
            if not arguments.into:
                raise Failure("stage needs --into <directory>")
            return stage(paths, arguments.into)
        if arguments.action == "install":
            return install(paths, SYSTEM_INSTALL_ROOT if arguments.system else USER_INSTALL_ROOT)
        return uninstall(paths)
    except Failure as failure:
        print(f"error: {failure}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
