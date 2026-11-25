#!/usr/bin/env python3
"""Writes the Team RVM icons that tool/brand_icons_test.dart drew.

Reads build/brand_icons/manifest.json and puts each drawn PNG where the
Android and iOS projects expect it (team_app #156, build plan step 13):

  webp       lossless WebP with alpha (the Android mipmaps, as before);
  png        PNG with alpha (the notification icons);
  pngOpaque  PNG with no alpha channel (the iOS app icons: the App Store
             icon may not have one). The drawing must already be opaque.

Needs Pillow with WebP support (10.2 was used). It is a local tool, not an
app package. Run it through tool/brand_icons.sh, from the app's directory.
"""

import json
import os
import sys

from PIL import Image, features

STAGE = 'build/brand_icons'


def main() -> int:
    if not features.check('webp'):
        print('Pillow has no WebP support', file=sys.stderr)
        return 1
    with open(os.path.join(STAGE, 'manifest.json'), encoding='utf-8') as f:
        manifest = json.load(f)
    for item in manifest:
        target = item['target']
        size = item['size']
        fmt = item['format']
        with Image.open(os.path.join(STAGE, item['png'])) as drawn:
            image = drawn.convert('RGBA')
        if image.size != (size, size):
            print(f'{target}: drawn {image.size}, wants {size}', file=sys.stderr)
            return 1
        os.makedirs(os.path.dirname(target), exist_ok=True)
        if fmt == 'webp':
            image.save(target, 'WEBP', lossless=True, quality=100, method=6)
        elif fmt == 'png':
            image.save(target, 'PNG', optimize=True)
        elif fmt == 'pngOpaque':
            low, _ = image.getchannel('A').getextrema()
            if low != 255:
                print(f'{target}: not opaque', file=sys.stderr)
                return 1
            image.convert('RGB').save(target, 'PNG', optimize=True)
        else:
            print(f'{target}: unknown format {fmt}', file=sys.stderr)
            return 1
        print(f'{target} {size}x{size} {fmt}')
    print(f'{len(manifest)} icons written')
    return 0


if __name__ == '__main__':
    sys.exit(main())
