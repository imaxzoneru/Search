#!/usr/bin/env python3
"""Float the video on its own › Tabs or apps, with another app's window over the
video (CoverSensor.swift), in a hidden probe.

Build first (`./build.sh`), then `python3 Tests/float_covered.py`. A hidden
probe's window is on no screen, so the bench's `seam` says what the sensor
would ("covered"); a real window over a real video is by hand.

Checked: the page says where its video is, and again once scrolled; off,
a window over it floats nothing; on, it floats, and lands once uncovered; put
back by hand while covered, it stays; floated by Tabs or apps as the whole
window was covered, it lands once uncovered too.
"""
import functools
import shutil
import sys
import tempfile
import threading
import time
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import split_view as sv  # noqa: E402
from float_scrolled import PAGE  # noqa: E402

sv.use("float-covered")


def main():
    pages = tempfile.mkdtemp(prefix="search-covered-")
    Path(pages, "video.html").write_text(PAGE)

    class Quiet(SimpleHTTPRequestHandler):
        def log_message(self, *args):
            pass
    server = ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=pages))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    t = sv.T()
    try:
        sv.setup(**{"float.leave": False, "autoplay.127.0.0.1": True}); sv.launch()
        sv.cmd({"do": "window"}); time.sleep(1)
        tab = sv.sp("open", url=f"http://127.0.0.1:{server.server_port}/video.html")["resultID"]
        sv.cmd({"do": "select", "id": tab}); time.sleep(1.5)

        def seam(wait=0.8, **f):
            return sv.cmd({"do": "seam", "wait": wait, **f})

        def play():
            sv.ev(tab, "document.querySelector('video').play(), 1")

        seam(drawn=True, visible=True); play()
        s = seam(covered=True, wait=1.5)
        t.ok("off, it stays", s["showing"] is False and s["at"] == [], s)

        s = seam(covers=True)
        t.ok("on, the page says where its video is", s["at"][2:] == [640, 360], s["at"])
        top = s["at"][1]
        sv.ev(tab, "window.scrollTo(0, 100); 0")
        s = seam()
        t.ok("and again once scrolled", abs(s["at"][1] - (top - 100)) < 1, s["at"])

        play()
        s = seam(covered=True, active=True, wait=1.5)
        t.ok("covered with Search in front, it stays", s["showing"] is False, s)
        s = seam(covered=True, wait=1.5)
        t.ok("covered, it floats", s["showing"] is True, s)
        s = seam(covered=False, wait=2)
        t.ok("uncovered, it lands", s["showing"] is False, s)

        play()
        s = seam(covered=True, wait=1.5)
        t.ok("covered again, it floats again", s["showing"] is True, s)
        sv.cmd({"do": "seam", "land": True})
        s = seam(wait=1.5)
        t.ok("put back by hand while covered, it stays", s["showing"] is False, s)
        s = seam(covered=False, wait=1)
        t.ok("uncovered then, nothing more happens", s["showing"] is False, s)

        # Another app over the whole window: Tabs or apps floats it first,
        # before the sensor has settled. It still lands once uncovered.
        seam(app="back"); play()
        seam(visible=False); seam(app="left", wait=1)
        s = seam(covered=True, wait=1)
        t.ok("the whole window covered, it floats", s["showing"] is True, s)
        s = seam(covered=False, visible=True, wait=2)
        t.ok("and lands once uncovered, Search still behind", s["showing"] is False, s)
        play()
        s = seam(covered=True, wait=1.5)
        t.ok("and the next window over it floats it again", s["showing"] is True, s)
        s = seam(covered=False, wait=2)
        t.ok("and it lands again", s["showing"] is False, s)

        # Gone before the video was out: Search in front brings it back.
        play(); seam(covered=True, wait=0); seam(covered=False, wait=2)
        s = seam(app="back", wait=2)
        t.ok("uncovered on its way out, it still lands", s["showing"] is False, s)

        # Search in front again, the window still over it.
        play(); seam(covered=True, wait=1.5)
        s = seam(app="back", wait=2)
        t.ok("Search in front again, it lands", s["showing"] is False, s)

        seam(real=True)
    finally:
        t.done(); sv.finish()
        server.shutdown()
        shutil.rmtree(pages, ignore_errors=True)
    sys.exit(1 if t.failed else 0)


if __name__ == "__main__":
    main()
