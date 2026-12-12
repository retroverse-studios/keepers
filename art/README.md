# Series art: Keepers

- `series-key.png`: the painting at the top of the series page. The arcade at
  night, and the attendant walking the aisle.

Made with a generative image model run on the author's own machine: limn,
through SwarmUI, with the SDXL model `juggernautXL_v9`, in the airbrush style
The Deep Six and Wake Diver use. The model cannot spell, so the prompt asks
for no lettering; the marks on the machines' signs are scribbles, not words.
Seed 81, at 1344 by 768. Seeds 82 and 83 were tried and not kept.

    limn -m juggernautXL_v9 -s 1344x768 --seed 81 \
      --negative "text, letters, numbers, words, typography, logo, watermark, signature, frame, border, photo, 3d render, anime, faces close up, modern, flat screen" \
      -o series-key.png \
      "1981 vintage video game box art, rich airbrushed painting: the inside of a small dim video arcade at night in 1981, two long rows of tall glowing arcade cabinets with blank bright screens lighting the room in orange, yellow and blue, a patterned carpet aisle running between them, one small attendant in a white shirt and blue trousers seen from behind walking down the aisle with a ring of keys, a few children playing at the machines, warm neon glow, deep shadows, saturated gouache and airbrush, 1980s illustration, no text"

`site/assets/series-key.jpg` is the same picture saved as a JPEG.

Under CC BY-NC 4.0: `LICENSE-DOCS`.
