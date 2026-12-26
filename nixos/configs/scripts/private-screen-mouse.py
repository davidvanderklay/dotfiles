"""Clicks or scrolls on a private screen, as a minimal VNC client.

private-screen-mouse SOCKET click X Y [left|middle|right]
private-screen-mouse SOCKET scroll X Y up|down [STEPS]
"""

import socket
import struct
import sys
import time

BUTTONS = {"left": 1, "middle": 2, "right": 4, "up": 8, "down": 16}


def main(path: str, action: str, x: str, y: str, *rest: str) -> None:
    default = "left" if action == "click" else "down"
    button = BUTTONS[rest[0] if rest else default]
    times = int(rest[1]) if len(rest) > 1 else 1

    with socket.socket(socket.AF_UNIX) as vnc:
        vnc.settimeout(5)
        vnc.connect(path)
        stream = vnc.makefile("rb")
        stream.read(12)  # version
        vnc.sendall(b"RFB 003.008\n")
        stream.read(stream.read(1)[0])  # security types
        vnc.sendall(b"\x01")  # none, the socket is private
        if stream.read(4) != bytes(4):
            sys.exit("the screen refused the connection")
        vnc.sendall(b"\x01")  # leave other viewers connected
        width, height, _, name = struct.unpack(">HH16sI", stream.read(24))
        stream.read(name)
        if not (0 <= int(x) < width and 0 <= int(y) < height):
            sys.exit(f"{x},{y} is outside the {width}x{height} screen")

        def pointer(buttons: int) -> None:
            vnc.sendall(struct.pack(">BBHH", 5, buttons, int(x), int(y)))
            time.sleep(0.1)

        # The mouse exists only while this is connected. Let the app notice it.
        pointer(0)
        time.sleep(0.3)
        for _ in range(times):
            pointer(button)
            pointer(0)
        time.sleep(0.2)


if __name__ == "__main__":
    if len(sys.argv) < 5:
        sys.exit(__doc__)
    try:
        main(*sys.argv[1:])
    except (KeyError, ValueError):
        sys.exit(__doc__)
