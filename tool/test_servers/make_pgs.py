#!/usr/bin/env python3
"""Writes a Blu-ray PGS subtitle stream (.sup) for the test library.

    make_pgs.py <out.sup> <seconds> <label>

A cue every 5 s reading "<LABEL> <n>s", white with a black edge, bottom
centre of a 1920x1080 picture, as the SRT test movies do, so a screenshot
shows which track is on screen and where. ffmpeg has no PGS encoder; it
muxes the result into a test movie (make_media.sh). Needs Pillow.
"""
import struct
import sys

from PIL import Image, ImageDraw, ImageFont

WIDTH, HEIGHT = 1920, 1080
CLOCK = 90000  # PGS timestamps are in 90 kHz ticks.

# Palette entries: 0 transparent, 1 white, 2 black (Y, Cr, Cb, alpha).
PALETTE = [(0, 16, 128, 128, 0), (1, 235, 128, 128, 255), (2, 16, 128, 128, 255)]


def segment(kind, pts, data):
    return b'PG' + struct.pack('>IIBH', pts, 0, kind, len(data)) + data


def rle(pixels, width, height):
    """PGS run-length coding, line by line, each line ended by 00 00."""
    out = bytearray()
    for y in range(height):
        row = pixels[y * width:(y + 1) * width]
        x = 0
        while x < width:
            color = row[x]
            run = 1
            while x + run < width and row[x + run] == color and run < 16383:
                run += 1
            if color == 0:
                out += bytes([0, run]) if run < 64 else bytes([0, 0x40 | (run >> 8), run & 0xff])
            elif run < 3:
                out += bytes([color]) * run
            elif run < 64:
                out += bytes([0, 0x80 | run, color])
            else:
                out += bytes([0, 0xc0 | (run >> 8), run & 0xff, color])
            x += run
        out += b'\x00\x00'
    return bytes(out)


def bitmap(text, font):
    """The cue's picture as palette indices, with its size."""
    probe = ImageDraw.Draw(Image.new('RGBA', (1, 1)))
    left, top, right, bottom = probe.textbbox((0, 0), text, font=font, stroke_width=4)
    w, h = right - left + 8, bottom - top + 8
    image = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(image).text((4 - left, 4 - top), text, font=font, fill=(255, 255, 255, 255),
                               stroke_width=4, stroke_fill=(0, 0, 0, 255))
    data = image.get_flattened_data() if hasattr(image, 'get_flattened_data') else image.getdata()
    pixels = [0 if a < 128 else (1 if r > 128 else 2) for r, _, _, a in data]
    return pixels, w, h


def display_set(number, pts, text, font):
    pixels, w, h = bitmap(text, font)
    x, y = (WIDTH - w) // 2, HEIGHT - h - 80
    pcs = struct.pack('>HHBHBBBB', WIDTH, HEIGHT, 0x10, number, 0x80, 0, 0, 1) + struct.pack('>HBBHH', 0, 0, 0, x, y)
    wds = struct.pack('>BBHHHH', 1, 0, x, y, w, h)
    pds = struct.pack('>BB', 0, 0) + b''.join(struct.pack('>BBBBB', *p) for p in PALETTE)
    data = rle(pixels, w, h)
    ods = struct.pack('>HBB', 0, 0, 0xc0) + (len(data) + 4).to_bytes(3, 'big') + struct.pack('>HH', w, h) + data
    return (segment(0x16, pts, pcs) + segment(0x17, pts, wds) + segment(0x14, pts, pds) + segment(0x15, pts, ods)
            + segment(0x80, pts, b''), (x, y, w, h))


def clear_set(number, pts, window):
    pcs = struct.pack('>HHBHBBBB', WIDTH, HEIGHT, 0x10, number, 0x00, 0, 0, 0)
    wds = struct.pack('>BBHHHH', 1, 0, *window)
    return segment(0x16, pts, pcs) + segment(0x17, pts, wds) + segment(0x80, pts, b'')


def main():
    out, seconds, label = sys.argv[1], int(sys.argv[2]), sys.argv[3]
    try:
        font = ImageFont.truetype('DejaVuSans-Bold.ttf', 56)
    except OSError:
        font = ImageFont.load_default(size=56)
    stream = bytearray()
    number = 0
    for t in range(0, seconds, 5):
        shown, window = display_set(number, t * CLOCK, f'{label} {t}s', font)
        stream += shown
        stream += clear_set(number + 1, (t + 4) * CLOCK + CLOCK // 2, window)
        number += 2
    with open(out, 'wb') as f:
        f.write(stream)


if __name__ == '__main__':
    main()
