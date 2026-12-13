#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 overpolish
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Stress-tests Text in Final Cut Pro through SpliceKit.

Writes a 4K 60 fps project of many Text titles laid on lanes so a fixed number
show at once, imports it into the SpliceKit build of Final Cut Pro, plays it
through twice with background rendering paused, and samples the Text XPC
service, Final Cut Pro and the GPU every second. Text's own timings
(Core/TextRenderStats.h) are switched on for the run and read back with Final
Cut Pro's viewer statistics for dropped frames. A footprint that keeps
climbing from one pass to the next, or past what the titles on screen need, is
a leak; `leaks` checks the service's heap at the end. Results go to
DerivedData/Stress as JSON, with a summary printed.

    scripts/stress/text-stress.py [--titles 1000] [--lanes 20] [--seconds 3]
                                  [--passes 2] [--write-only]
"""

import argparse
import json
import re
import socket
import subprocess
import threading
import time
from pathlib import Path
from xml.sax.saxutils import quoteattr

ROOT = Path(__file__).resolve().parents[2]
TEMPLATES = ROOT / "Text/Text/Plugin/Resources/Templates"
OUT = ROOT / "DerivedData/Stress"
KEY = "9999/103028/103029/3/103006/{}"
UID = "~/Titles.localized/Keyframeless/Text/Text.moti"
STYLE_ONLY = {"font", "textColor", "alignment", "anchor", "lineSpacing", "tracking"}
FPS = 60
START = 3600
PROJECT = "Text stress {titles}x{lanes} {stamp}"
SERVICE = "Text XPC Service"
WORDS = "quick brown foxes jump over lazy dogs while every caption keeps pace with speech".split()


def time_of(seconds):
    """An FCPXML time on a whole frame of the project, in 6000ths of a second."""
    return f"{round(seconds * FPS) * (6000 // FPS)}/6000s"


def colour(hex_value):
    digits = hex_value.lstrip("#")
    digits += "ff" if len(digits) == 6 else ""
    return " ".join(f"{int(digits[i:i + 2], 16) / 255:.4f}" for i in range(0, 8, 2))


def title_xml(manifest, index, lane, offset, seconds):
    style = manifest.get("style", {})
    look = {key: value for key, value in style.items() if key not in STYLE_ONLY}
    text = " ".join(WORDS[(index + i) % len(WORDS)] for i in range(2 + index % 4))
    params = [("Text", 1, text), ("Font Name", 7, style.get("font", "HelveticaNeue")),
              ("Color", 5, colour(style.get("textColor", "#ffffff"))),
              ("Look", 15, json.dumps(look, separators=(",", ":"))), ("Template", 17, manifest["number"]),
              ("Size", 4, 60)]
    body = "".join(f'<param name="{n}" key="{KEY.format(i)}" value={quoteattr(str(v))}/>' for n, i, v in params)
    return (f'<title ref="r2" lane="{lane}" offset="{time_of(START + offset)}" name="Stress {index + 1}" '
            f'start="{time_of(START)}" duration="{time_of(seconds)}">{body}</title>')


def stress_fcpxml(titles, lanes, seconds, project):
    manifests = [json.loads(p.read_text()) for p in sorted(TEMPLATES.glob("*.kftemplate"))]
    per_lane = -(-titles // lanes)
    total = per_lane * seconds
    clips = []
    for index in range(titles):
        lane, slot = index % lanes, index // lanes
        clips.append(title_xml(manifests[index % len(manifests)], index, lane + 1, slot * seconds, seconds))
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE fcpxml>
<fcpxml version="1.11">
  <resources>
    <format id="r1" name="FFVideoFormat3840x2160p60" frameDuration="100/6000s" width="3840" height="2160" colorSpace="1-1-1 (Rec. 709)"/>
    <effect id="r2" name="Text" uid="{UID}"/>
  </resources>
  <event name="Text stress">
    <project name="{project}">
      <sequence format="r1" duration="{time_of(total)}" tcStart="0s" tcFormat="NDF" audioLayout="stereo" audioRate="48k">
        <spine><gap name="Gap" offset="0s" start="{time_of(START)}" duration="{time_of(total)}">{"".join(clips)}</gap></spine>
      </sequence>
    </project>
  </event>
</fcpxml>
""", total


class SpliceKit:
    """Newline-delimited JSON-RPC to the SpliceKit dylib inside Final Cut Pro."""

    def __init__(self):
        self.sock = socket.create_connection(("127.0.0.1", 9876), timeout=120)
        self.buffer, self.next_id = b"", 0

    def call(self, method, **params):
        self.next_id += 1
        request = {"jsonrpc": "2.0", "method": method, "params": params, "id": self.next_id}
        self.sock.sendall(json.dumps(request).encode() + b"\n")
        while True:
            while b"\n" not in self.buffer:
                chunk = self.sock.recv(1 << 24)
                if not chunk:
                    raise RuntimeError("SpliceKit closed the connection")
                self.buffer += chunk
            line, self.buffer = self.buffer.split(b"\n", 1)
            if not line.strip():
                continue
            reply = json.loads(line)
            if "method" in reply or reply.get("id") != self.next_id:
                continue
            if "error" in reply:
                raise RuntimeError(f"{method}: {reply['error']}")
            return reply.get("result", {})


def pid_of(pattern):
    found = subprocess.run(["pgrep", "-f", pattern], capture_output=True, text=True).stdout.split()
    return int(found[0]) if found else None


def footprint_mb(pid):
    text = subprocess.run(["footprint", "-p", str(pid)], capture_output=True, text=True).stdout
    match = re.search(r"Footprint: ([\d.]+) (KB|MB|GB)", text)
    if not match:
        return None
    return float(match.group(1)) * {"KB": 1 / 1024, "MB": 1, "GB": 1024}[match.group(2)]


def cpu_percent(pid):
    text = subprocess.run(["ps", "-o", "%cpu=", "-p", str(pid)], capture_output=True, text=True).stdout.strip()
    return float(text) if text else None


def gpu():
    text = subprocess.run(["ioreg", "-r", "-d", "1", "-c", "IOAccelerator"], capture_output=True, text=True).stdout
    numbers = {key: int(value) for key, value in re.findall(r'"([A-Za-z %]+)"=(\d+)', text)}
    return {"utilisation": numbers.get("Device Utilization %"),
            "memory_mb": (numbers.get("In use system memory") or 0) / (1 << 20)}


class Monitor(threading.Thread):
    """Samples the service, Final Cut Pro and the GPU once a second, tagged with the phase."""

    def __init__(self, fcp):
        super().__init__(daemon=True)
        self.fcp, self.samples, self.phase, self.running = fcp, [], "idle", True

    def run(self):
        started = time.time()
        while self.running:
            service = pid_of(SERVICE)
            self.samples.append({
                "t": round(time.time() - started, 1), "phase": self.phase,
                "service_mb": footprint_mb(service) if service else None,
                "service_cpu": cpu_percent(service) if service else None,
                "fcp_mb": footprint_mb(self.fcp), "fcp_cpu": cpu_percent(self.fcp), "gpu": gpu()})
            time.sleep(1)


def logged(since, predicate):
    return subprocess.run(["log", "show", "--start", since, "--info", "--predicate", predicate, "--style", "compact"],
                          capture_output=True, text=True).stdout.splitlines()


def render_stats(since):
    """Text's own timings, one line per two seconds (Core/TextRenderStats.h)."""
    pattern = re.compile(r"states (\d+) mean ([\d.]+) ms max ([\d.]+) ms; renders (\d+) mean ([\d.]+) ms max ([\d.]+) ms")
    rows = []
    for line in logged(since, 'subsystem == "com.keyframeless.Text" AND category == "stats"'):
        match = pattern.search(line)
        if match:
            values = [float(v) for v in match.groups()]
            rows.append({"at": line[:23], "states": values[0], "state_mean": values[1], "state_max": values[2],
                         "renders": values[3], "render_mean": values[4], "render_max": values[5]})
    return rows


def viewer_drops(since):
    """Final Cut Pro's viewer queue statistics, logged by Core Media during playback."""
    pattern = re.compile(r"enqueued: (\d+), displayed: (\d+), dropped: (\d+)")
    rows = []
    for line in logged(since, 'process == "Final Cut Pro" AND eventMessage CONTAINS "piqca_gmstats_dump"'):
        match = pattern.search(line)
        if match:
            rows.append({"at": line[:23], "enqueued": int(match.group(1)), "displayed": int(match.group(2)),
                         "dropped": int(match.group(3))})
    return rows


def summarise(samples, phase):
    rows = [s for s in samples if s["phase"] == phase and s["service_mb"] is not None]
    if not rows:
        return {}
    mb = [s["service_mb"] for s in rows]
    cpu = [s["service_cpu"] or 0 for s in rows]
    return {"service_mb_start": mb[0], "service_mb_peak": max(mb), "service_mb_end": mb[-1],
            "service_cpu_mean": sum(cpu) / len(cpu), "fcp_cpu_mean": sum(s["fcp_cpu"] or 0 for s in rows) / len(rows),
            "gpu_mean": sum(s["gpu"]["utilisation"] or 0 for s in rows) / len(rows),
            "gpu_memory_peak_mb": max(s["gpu"]["memory_mb"] for s in rows)}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--titles", type=int, default=1000)
    parser.add_argument("--lanes", type=int, default=20)
    parser.add_argument("--seconds", type=float, default=3)
    parser.add_argument("--passes", type=int, default=2)
    parser.add_argument("--write-only", action="store_true", help="write the FCPXML and stop")
    parser.add_argument("--project", help="measure this project, already imported, instead of importing one")
    parser.add_argument("--duration", type=float, help="the measured project's length in seconds, with --project")
    arguments = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    project = PROJECT.format(titles=arguments.titles, lanes=arguments.lanes, stamp=stamp)
    xml, total = stress_fcpxml(arguments.titles, arguments.lanes, arguments.seconds, project)
    if arguments.project and arguments.duration:
        total = arguments.duration
    if not arguments.project:
        (OUT / "text-stress.fcpxml").write_text(xml)
    print(f"{arguments.titles} titles, {arguments.lanes} at once, {total:.0f} s: {OUT / 'text-stress.fcpxml'}")
    if arguments.write_only:
        return
    kit = SpliceKit()
    fcp = kit.call("system.version")["pid"]
    # Importing asks which library to import into, in a panel SpliceKit's
    # dialog check does not see; with --project the import is done by hand
    # (File > Import > XML) and only measured here.
    if arguments.project:
        project = arguments.project
    else:
        kit.call("fcpxml.import", xml=xml, internal=True)
    for _ in range(360):
        try:
            kit.call("project.open", name=project)
            break
        except RuntimeError:
            time.sleep(5)
    else:
        raise RuntimeError(f"{project} did not appear in Final Cut Pro")
    kit.call("backgroundRender.control", action="hold_off", seconds=total * arguments.passes + 600)
    since = time.strftime("%Y-%m-%d %H:%M:%S")
    subprocess.run(["defaults", "write", "com.keyframeless.Text.PlugIn", "RenderStats", "-bool", "YES"], check=True)
    monitor = Monitor(fcp)
    monitor.start()
    time.sleep(10)
    for number in range(1, arguments.passes + 1):
        monitor.phase = f"pass {number}"
        kit.call("playback.action", action="playFromStart")
        time.sleep(total + 1)
        kit.call("playback.action", action="stopPlaying")
        monitor.phase = f"rest {number}"
        time.sleep(15)
    monitor.running = False
    monitor.join()
    subprocess.run(["defaults", "delete", "com.keyframeless.Text.PlugIn", "RenderStats"], check=False)
    service = pid_of(SERVICE)
    leaks = subprocess.run(["leaks", str(service)], capture_output=True, text=True).stdout if service else ""
    leak_line = next((line for line in leaks.splitlines() if "leaks for" in line), "leaks: not run")
    result = {"titles": arguments.titles, "lanes": arguments.lanes, "seconds": total, "leaks": leak_line,
              "phases": {phase: summarise(monitor.samples, phase)
                         for phase in dict.fromkeys(s["phase"] for s in monitor.samples)},
              "render_stats": render_stats(since), "viewer": viewer_drops(since), "samples": monitor.samples}
    (OUT / f"text-stress-{stamp}.leaks.txt").write_text(leaks)
    busy = [row for row in result["render_stats"] if row["renders"]]
    if busy:
        result["render_summary"] = {
            "renders_per_second": sum(r["renders"] for r in busy) / (2 * len(busy)),
            "render_mean_ms": sum(r["render_mean"] * r["renders"] for r in busy) / sum(r["renders"] for r in busy),
            "render_max_ms": max(r["render_max"] for r in busy),
            "state_mean_ms": sum(r["state_mean"] * r["states"] for r in busy) / max(sum(r["states"] for r in busy), 1),
            "state_max_ms": max(r["state_max"] for r in busy)}
    result["viewer_summary"] = {key: sum(row[key] for row in result["viewer"]) for key in ("enqueued", "displayed", "dropped")}
    (OUT / f"text-stress-{stamp}.json").write_text(json.dumps(result, indent=1))
    print(json.dumps({key: result.get(key) for key in ("leaks", "phases", "render_summary", "viewer_summary")}, indent=1))


if __name__ == "__main__":
    main()
