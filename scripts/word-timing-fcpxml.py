#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 overpolish
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Writes an FCPXML that tests Text's word timings.

One Text title per template, back to back in a 1080p project, each with a
sentence and Said Word keyframed with when each word is said. The value
counts the words: 0 at the clip's start, each word's number from 1 as it
starts, and one past the last word once the marks clear. Said Word is a
custom parameter, so its keyframes travel as a Motion channel inside the
param's value (said_word_value below, docs/host/parameters.md). Import it into
Final Cut Pro with Text's Motion template installed (scripts/motion-template.py install Text).

    scripts/word-timing-fcpxml.py [--out FILE] [--text TEXT] [--times SECONDS,...]
                                  [--templates ID,...] [--word-by-word]

Each title's Word by Word is its template's own, or on for every title with
--word-by-word.
"""

import argparse
import base64
import json
import plistlib
import xml.etree.ElementTree as ElementTree
from pathlib import Path
from xml.sax.saxutils import quoteattr

ROOT = Path(__file__).resolve().parent.parent
TEMPLATES = ROOT / "Text/Text/Plugin/Resources/Templates"
# The Motion template pins the plugin node, so every parameter has a fixed
# key (Text/README.md).
KEY = "9999/103028/103029/3/103006/{}"
UID = "~/Titles.localized/Keyframeless/Text/Text.moti"
SOURCE = Path.home() / "Movies/Motion Templates.localized/Titles.localized/Keyframeless/Text/Text.moti"
PARAMETERS = {
    "Text": 1, "Size": 4, "Color": 5, "Font Name": 7, "Look": 15, "Template": 17, "Word by Word": 22, "Said Word": 26,
}
# What a template's style holds beyond its look, which lives in its own
# parameters.
STYLE_ONLY = {"font", "textColor", "alignment", "anchor", "lineSpacing", "tracking"}
CLIP_SECONDS = 6
# Every title starts its own media at an hour, and its keyframes are at
# seconds from the clip's start on the title's own timeline, which Final Cut
# Pro stretches over the clip; times are whole frames of the 60 fps project.
START = 3600
FPS = 60

TEXT = "Every word lights up right as it is said"
# Uneven on purpose, with a pause in the middle, so even pacing would not match.
TIMES = "0.4,0.75,1.0,1.6,2.6,2.85,3.1,3.3,3.7"
DEFAULT_TEMPLATES = "highlight,karaoke,underline,glow,punch,stagger,flip"


def time(seconds):
    """An FCPXML time on a whole frame, in 6000ths of a second."""
    return f"{round(seconds * FPS) * (6000 // FPS)}/6000s"


def template_seconds():
    """How long the Motion title's own timeline runs, from its scene settings."""
    scene = ElementTree.parse(ROOT / "Text/Template/title.moti").find(".//scene/sceneSettings")
    rate = float(scene.findtext("frameRate")) * (1000 / 1001 if scene.findtext("NTSC") == "1" else 1)
    return float(scene.findtext("duration")) / rate


# Motion writes a custom parameter's values in its own base64, with this
# alphabet, each an 8-byte length, a marker byte and the archive, padded to a
# whole number of 3-byte groups.
MOTION_ALPHABET = "*-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"


def archived(objects, top):
    return plistlib.dumps({"$version": 100000, "$archiver": "NSKeyedArchiver", "$top": top, "$objects": objects},
                          fmt=plistlib.FMT_BINARY, sort_keys=False)


def said_word_value(word):
    """Said Word's value as Motion writes it: Text's TextSaidWordValue archived,
    inside the host's archive of a custom value."""
    inner = archived(["$null", {"word": word, "$class": plistlib.UID(2)},
                      {"$classname": "TextSaidWordValue", "$classes": ["TextSaidWordValue", "NSObject"]}],
                     {"Custom Data": plistlib.UID(1)})
    outer = archived(["$null", inner, False], {"DataIsLegacy": plistlib.UID(2), "BlindDataObject": plistlib.UID(1)})
    data = len(outer).to_bytes(8, "big") + b"*" + outer
    data += b"\0" * (-len(data) % 3)
    bits = "".join(f"{byte:08b}" for byte in data)
    return "".join(MOTION_ALPHABET[int(bits[i:i + 6], 2)] for i in range(0, len(bits), 6))


def said_word_channel(keyframes):
    """The param value FCPXML carries for Said Word: a Motion channel of
    keypoints at media times from the title's start, each holding a word."""
    points = "".join(
        f"\t<keypoint>\n\t\t<time>{round((START + seconds) * FPS) * (6000 // FPS)} 6000 1 0</time>\n"
        f"\t\t<value>{said_word_value(number)}</value>\n\t</keypoint>\n"
        for seconds, number in keyframes
    )
    zero = said_word_value(0)
    channel = (
        '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE ozxmlscene>\n<ozml version="5.15">\n\n'
        '<factory id="1" uuid="6f69a722e95c4b7a870bfb0345c9f167">\n\t<description>Channel</description>\n'
        "\t<manufacturer>Apple</manufacturer>\n\t<version>1</version>\n</factory>\n\n\n"
        f'<parameter name="Said Word" id="{PARAMETERS["Said Word"]}" flags="12884901904">\n'
        f"\t<flags>12884901904</flags>\n\t<numberOfKeypoints>{len(keyframes)}</numberOfKeypoints>\n{points}"
        f"\t<defaultVal>{zero}</defaultVal>\n\t<dataValue>{zero}</dataValue>\n</parameter>\n\n</ozml>\n"
    )
    return base64.b64encode(channel.encode()).decode()


def colour(hex_value):
    digits = hex_value.lstrip("#")
    if len(digits) == 6:
        digits += "ff"
    return " ".join(f"{int(digits[i:i + 2], 16) / 255:.4f}" for i in range(0, 8, 2))


def param(name, value):
    return f'<param name="{name}" key="{KEY.format(PARAMETERS[name])}" value={quoteattr(str(value))}/>'


def title(manifest, text, times, offset, word_by_word):
    style = manifest.get("style", {})
    reveal = word_by_word if word_by_word is not None else bool(style.get("words", {}).get("reveal"))
    look = {key: value for key, value in style.items() if key not in STYLE_ONLY}
    keyframes = [(0, 0)] + [(seconds, index + 1) for index, seconds in enumerate(times)]
    keyframes.append((times[-1] + 0.8, len(times) + 1))
    stretch = template_seconds() / CLIP_SECONDS
    stretched = [(seconds * stretch, number) for seconds, number in keyframes]
    return (
        f'<title ref="r2" lane="1" offset="{time(START + offset)}" name={quoteattr(manifest["name"])} '
        f'start="{time(START)}" duration="{time(CLIP_SECONDS)}">'
        + param("Text", text)
        + param("Font Name", style.get("font", "HelveticaNeue"))
        + param("Color", colour(style.get("textColor", "#ffffff")))
        + param("Look", json.dumps(look, separators=(",", ":")))
        + param("Template", manifest["number"])
        + param("Word by Word", int(reveal))
        + param("Size", 90)
        + param("Said Word", said_word_channel(stretched))
        + "</title>"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", default=str(ROOT / "scripts/word-timing.fcpxml"))
    parser.add_argument("--text", default=TEXT)
    parser.add_argument("--times", default=TIMES, help="seconds into each clip at which each word starts")
    parser.add_argument("--templates", default=DEFAULT_TEMPLATES)
    parser.add_argument("--word-by-word", action="store_true", default=None,
                        help="turn Word by Word on for every title, not only where its template does")
    arguments = parser.parse_args()
    times = [float(value) for value in arguments.times.split(",")]
    if len(times) != len(arguments.text.split()):
        parser.error(f"{len(arguments.text.split())} words need as many times, not {len(times)}")
    titles = []
    identifiers = arguments.templates.split(",")
    for index, identifier in enumerate(identifiers):
        manifest = json.loads((TEMPLATES / f"{identifier}.kftemplate").read_text())
        titles.append(title(manifest, arguments.text, times, index * CLIP_SECONDS, arguments.word_by_word))
    total = CLIP_SECONDS * len(identifiers)
    document = f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE fcpxml>
<fcpxml version="1.11">
  <resources>
    <format id="r1" name="FFVideoFormat1080p60" frameDuration="100/6000s" width="1920" height="1080" colorSpace="1-1-1 (Rec. 709)"/>
    <effect id="r2" name="Text" uid="{UID}" src={quoteattr(SOURCE.as_uri())}/>
  </resources>
  <event name="Text word timings">
    <project name="Word timings">
      <sequence format="r1" duration="{time(total)}" tcStart="0s" tcFormat="NDF" audioLayout="stereo" audioRate="48k">
        <spine>
          <gap name="Gap" offset="0s" start="{time(START)}" duration="{time(total)}">
            {"".join(titles)}
          </gap>
        </spine>
      </sequence>
    </project>
  </event>
</fcpxml>
"""
    Path(arguments.out).write_text(document)
    print(arguments.out)


if __name__ == "__main__":
    main()
