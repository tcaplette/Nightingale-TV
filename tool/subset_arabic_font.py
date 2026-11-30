#!/usr/bin/env python3
"""Builds the bundled Arabic interface font (arabic-language D7).

Downloads Noto Sans Arabic UI (SIL OFL 1.1) at a pinned release, checks its
checksum, and cuts Regular and Bold down to the Arabic Unicode blocks, plus
the joining and bidi controls. All OpenType layout features are kept, so
letters join (`init`, `medi`, `fina`, `rlig`, `liga`) and diacritics sit in
place (`mark`, `mkmk`).

It cuts by Unicode block, not by the characters the ARB file uses: the Arabic
alphabet is small, the whole set still draws Arabic titles from media
servers, and the font never goes stale when a message changes. Run it again
only to move to a new release:

    python3 tool/subset_arabic_font.py

It writes:
    assets/fonts/NotoSansArabic-UI-Regular.ttf
    assets/fonts/NotoSansArabic-UI-Bold.ttf
    assets/fonts/NotoSansArabic-UI.json   (source version, checksums, characters)
    assets/fonts/OFL-NotoSansArabic.txt   (the licence)

Needs fontTools (`pip3 install --user fonttools`, or a venv that has it).
"""

import hashlib
import io
import json
import os
import sys
import tempfile
import urllib.request
import zipfile

try:
    from fontTools import subset
    from fontTools.ttLib import TTFont
except ImportError:
    sys.exit('fontTools is missing: pip3 install --user fonttools')

RELEASE = 'NotoSansArabicUI-v2.011'
ARCHIVE = (f'https://github.com/notofonts/arabic/releases/download/{RELEASE}/{RELEASE}.zip',
           'f775ee259557195721466e99ec0316bbcd897f0429e25955f5d9582ca1202ce7')
# Unhinted: Flutter draws with its own rasteriser, and hinting is most of the
# file (the CJK font drops it too).
WEIGHTS = {
    'Regular': 'NotoSansArabicUI/unhinted/ttf/NotoSansArabicUI-Regular.ttf',
    'Bold': 'NotoSansArabicUI/unhinted/ttf/NotoSansArabicUI-Bold.ttf',
}
LICENCE = 'OFL.txt'

BLOCKS = [
    range(0x0600, 0x0700),  # Arabic
    range(0x0750, 0x0780),  # Arabic Supplement
    range(0xFB50, 0xFE00),  # Arabic Presentation Forms-A
    range(0xFE70, 0xFF00),  # Arabic Presentation Forms-B
]
# ZWNJ, ZWJ, LRM, RLM, the embeddings and overrides, and the isolates the
# Arabic messages wrap placeholders in (arabic-language D6).
CONTROLS = [0x200C, 0x200D, 0x200E, 0x200F, *range(0x202A, 0x202F), *range(0x2066, 0x206A)]

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = os.path.join(ROOT, 'assets', 'fonts')


def fetch(url, sha256, folder):
    path = os.path.join(folder, url.rsplit('/', 1)[1])
    if not os.path.exists(path):
        print(f'Downloading {url}')
        urllib.request.urlretrieve(url, path)
    with open(path, 'rb') as f:
        digest = hashlib.sha256(f.read()).hexdigest()
    if digest != sha256:
        os.remove(path)
        sys.exit(f'{url}: checksum {digest}, expected {sha256}')
    return path


def main():
    cache = os.environ.get('NTV_FONT_CACHE') or os.path.join(tempfile.gettempdir(), 'ntv-noto-arabic')
    os.makedirs(cache, exist_ok=True)
    archive = zipfile.ZipFile(fetch(*ARCHIVE, cache))
    wanted = sorted({c for block in BLOCKS for c in block} | set(CONTROLS))
    versions, digests, drawn = {}, {}, None
    for weight, member in WEIGHTS.items():
        data = archive.read(member)
        digests[weight] = hashlib.sha256(data).hexdigest()
        font = TTFont(io.BytesIO(data))
        versions[weight] = font['name'].getDebugName(5)
        # Only what the font has: the blocks have unassigned code points.
        has = set(font.getBestCmap())
        chars = [c for c in wanted if c in has]
        drawn = len(chars) if drawn is None else min(drawn, len(chars))
        options = subset.Options()
        options.layout_features = ['*']
        options.layout_scripts = ['*']
        options.name_IDs = ['*']
        options.name_languages = ['*']
        options.notdef_outline = True
        options.glyph_names = False
        options.hinting = False
        subsetter = subset.Subsetter(options)
        subsetter.populate(unicodes=chars)
        subsetter.subset(font)
        out = os.path.join(FONTS, f'NotoSansArabic-UI-{weight}.ttf')
        font.save(out)
        print(f'{out}: {os.path.getsize(out)} bytes, {len(chars)} characters')
    with open(os.path.join(FONTS, 'OFL-NotoSansArabic.txt'), 'w', encoding='utf-8') as out:
        out.write(archive.read(LICENCE).decode('utf-8'))
    record = {
        'source': f'Noto Sans Arabic UI {RELEASE} (notofonts/arabic)',
        'archiveSha256': ARCHIVE[1],
        'version': versions,
        'sha256': digests,
        'blocks': [f'U+{b.start:04X}-U+{b.stop - 1:04X}' for b in BLOCKS],
        'characters': drawn,
    }
    with open(os.path.join(FONTS, 'NotoSansArabic-UI.json'), 'w', encoding='utf-8') as f:
        json.dump(record, f, indent=2, ensure_ascii=False)
        f.write('\n')


if __name__ == '__main__':
    main()
