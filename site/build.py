#!/usr/bin/env python3
"""Builds the site's manual pages from the games.

    python3 site/build.py

For each game with a manual: its manual page, from the game's MANUAL.md.
The other pages are written by hand, and each game's `make site` copies
its cartridge file in. The browser player in site/player is built
separately: site/player-src, `npm install && npm run build`.
"""
import html
import os
import re

import markdown

SITE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(SITE)

GAMES = {"arcade": ("games/01-arcade", "Arcade"),      # site folder: (game folder, title)
         "junction": ("games/02-junction", "Junction"),
         "paddock": ("games/03-paddock", "Paddock"),
         "roadside": ("games/04-roadside", "Roadside"),
         "island": ("games/05-island", "Island"),
         "airfield": ("games/06-airfield", "Airfield")}

PAGE = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} manual · Keepers</title>
<meta name="description" content="The instruction booklet for {title}, an Atari 2600 game in Keepers.">
ICON
<link rel="stylesheet" href="../assets/site.css">
</head>
<body>
<header class="bar"><div class="wrap">
  <a class="brand" href="../">Keepers</a>
  <nav>
    <a href="./#play">Play</a>
    <a href="manual.html" aria-current="page">Manual</a>
    <a href="./#download">Download</a>
    <a href="../#games">The series</a>
  </nav>
</div></header>
<main class="manual">
{body}
</main>
FOOT
</body>
</html>
""".replace("ICON", """<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns=%27http://www.w3.org/2000/svg%27 viewBox=%270 0 16 16%27%3E%3Crect width=%2716%27 height=%2716%27 fill=%27%230c0a10%27/%3E%3Crect x=%274%27 y=%272%27 width=%278%27 height=%2712%27 fill=%27%23e8904c%27/%3E%3Crect x=%275%27 y=%274%27 width=%276%27 height=%274%27 fill=%27%230c0a10%27/%3E%3Crect x=%277%27 y=%2710%27 width=%272%27 height=%272%27 fill=%27%23fcd84c%27/%3E%3C/svg%3E">""").replace("FOOT", """<footer><div class="wrap">
  <p>The series idea and the game ideas are Michael Borck's. The specs, the code, the sound, the test tools and these pages were developed with the help of generative AI models, working under his direction. He reviewed, edited and approved the work. <a href="https://github.com/retroverse-studios/keepers/blob/main/AI-USE.md">How AI is used</a>.</p>
  <p>Code under the MIT licence. Text © Michael Borck, CC BY-NC 4.0. The browser player is <a href="https://github.com/6502ts/6502.ts">6502.ts</a> by Christian Speckner, MIT licence. Atari and Atari 2600 are trademarks of Atari Interactive, Inc. This is an independent project, not made or endorsed by Atari.</p>
  <p><a href="https://retroverse.studio">RetroVerse Studios</a> · <a href="https://2600.retroverse.studio/">More 2600 games</a> · <a href="https://worlds.retroverse.studio/">Cartridge Worlds</a></p>
</div></footer>""")


def manual_page(md_path, title):
    text = open(md_path, encoding="utf-8").read()
    text = re.sub(r"<!--.*?-->\n*", "", text, flags=re.S)        # notes for the author
    text = re.sub(r"\(\.\./\.\./site/[\w-]+/pictures/", "(pictures/", text)
    body = markdown.markdown(text, extensions=["tables"], output_format="html")
    return PAGE.format(title=html.escape(title), body=body)


def main():
    for site, (folder, title) in GAMES.items():
        out = os.path.join(SITE, site, "manual.html")
        with open(out, "w", encoding="utf-8") as f:
            f.write(manual_page(os.path.join(REPO, folder, "MANUAL.md"), title))
        print(f"{site}: manual.html")


if __name__ == "__main__":
    main()
