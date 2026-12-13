#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 overpolish
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Writes a realistic Text test: graded, zooming 4K footage with a few titles.

Generates 30 seconds of 4K 60 fps HEVC footage with fine noise, standing in
for camera video, and writes an FCPXML with two projects over it, both graded
with a colour grading preset and a vignette and slowly zooming in and out:
one with six Text titles, at most five showing and two arriving on the same
frame, and one without, so measuring both with text-stress.py shows Text's
share. Import the FCPXML with File > Import > XML, then measure each project:

    scripts/stress/text-realistic.py
    scripts/stress/text-stress.py --project "Realistic with titles" --duration 30 --passes 2
    scripts/stress/text-stress.py --project "Realistic footage only" --duration 30 --passes 2
"""

import json
import subprocess
from pathlib import Path
from xml.sax.saxutils import quoteattr

ROOT = Path(__file__).resolve().parents[2]
TEMPLATES = ROOT / "Text/Text/Plugin/Resources/Templates"
OUT = ROOT / "DerivedData/Stress"
FOOTAGE = OUT / "footage-4k60.mov"
KEY = "9999/103028/103029/3/103006/{}"
STYLE_ONLY = {"font", "textColor", "alignment", "anchor", "lineSpacing", "tracking"}
SECONDS = 30
GRADE = ".../Effects.localized/Color Grading Presets.localized/Cool Shadows with Warm Highs.localized/Cool Shadows with Warm Highs.moef"
VIGNETTE = ".../Effects.localized/Stylize.localized/Vignette.localized/Vignette.moef"
# Template, text, start and end in seconds, position as fractions of the frame.
TITLES = [
    ("box", "Jessie Villa", 1, 28, (0.22, 0.14)),
    ("highlight", "Every word lights up as it is said", 2, 29, (0.5, 0.82)),
    ("label", "Look here", 6, 12, (0.72, 0.6)),
    ("glow", "New", 6, 12, (0.3, 0.55)),
    ("neon", "Open late", 14, 20, (0.7, 0.4)),
    ("label", "And here", 18, 24, (0.35, 0.65)),
]


def time(seconds):
    return f"{round(seconds * 60) * 100}/6000s"


def colour(hex_value):
    digits = hex_value.lstrip("#")
    digits += "ff" if len(digits) == 6 else ""
    return " ".join(f"{int(digits[i:i + 2], 16) / 255:.4f}" for i in range(0, 8, 2))


def footage():
    if FOOTAGE.exists():
        return
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "lavfi", "-i",
                    "testsrc2=size=3840x2160:rate=60,noise=alls=12:allf=t", "-t", str(SECONDS),
                    "-c:v", "hevc_videotoolbox", "-b:v", "60M", "-tag:v", "hvc1", str(FOOTAGE)], check=True)


def title(index, template, text, start, end, position):
    manifest = json.loads((TEMPLATES / f"{template}.kftemplate").read_text())
    style = manifest.get("style", {})
    look = {key: value for key, value in style.items() if key not in STYLE_ONLY}
    params = [("Text", 1, text), ("Font Name", 7, style.get("font", "HelveticaNeue")),
              ("Color", 5, colour(style.get("textColor", "#ffffff"))),
              ("Look", 15, json.dumps(look, separators=(",", ":"))), ("Template", 17, manifest["number"]),
              ("Size", 4, 90), ("Position", 2, f"{position[0]} {position[1]}")]
    body = "".join(f'<param name="{n}" key="{KEY.format(i)}" value={quoteattr(str(v))}/>' for n, i, v in params)
    return (f'<title ref="r3" lane="{index + 1}" offset="{time(start)}" name="{template} {index + 1}" '
            f'start="3600s" duration="{time(end - start)}">{body}</title>')


def project(name, with_titles):
    titles = "".join(title(i, *t) for i, t in enumerate(TITLES)) if with_titles else ""
    zoom = (f'<adjust-transform><param name="scale"><keyframeAnimation>'
            f'<keyframe time="0s" value="1 1"/><keyframe time="{time(15)}" value="1.3 1.3"/>'
            f'<keyframe time="{time(SECONDS)}" value="1 1"/></keyframeAnimation></param></adjust-transform>')
    return f"""    <project name="{name}">
      <sequence format="r1" duration="{time(SECONDS)}" tcStart="0s" tcFormat="NDF" audioLayout="stereo" audioRate="48k">
        <spine>
          <asset-clip ref="r2" offset="0s" name="Footage" duration="{time(SECONDS)}" format="r1" tcFormat="NDF">
            {zoom}{titles}<filter-video ref="r4" name="Grade"/><filter-video ref="r5" name="Vignette"/>
          </asset-clip>
        </spine>
      </sequence>
    </project>
"""


def main():
    footage()
    xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE fcpxml>
<fcpxml version="1.11">
  <resources>
    <format id="r1" name="FFVideoFormat3840x2160p60" frameDuration="100/6000s" width="3840" height="2160" colorSpace="1-1-1 (Rec. 709)"/>
    <asset id="r2" name="Footage" start="0s" duration="{time(SECONDS)}" hasVideo="1" format="r1" videoSources="1">
      <media-rep kind="original-media" src={quoteattr(FOOTAGE.as_uri())}/>
    </asset>
    <effect id="r3" name="Text" uid="~/Titles.localized/Keyframeless/Text/Text.moti"/>
    <effect id="r4" name="Grade" uid={quoteattr(GRADE)}/>
    <effect id="r5" name="Vignette" uid={quoteattr(VIGNETTE)}/>
  </resources>
  <event name="Text realistic">
{project("Realistic with titles", True)}{project("Realistic footage only", False)}  </event>
</fcpxml>
"""
    path = OUT / "text-realistic.fcpxml"
    path.write_text(xml)
    print(path)


if __name__ == "__main__":
    main()
