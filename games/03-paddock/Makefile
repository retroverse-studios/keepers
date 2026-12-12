# Paddock
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/park.bin

.PHONY: all run check compare site demo test play balance clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/park_model.py
	python3 tools/make_tables.py

$(ROM): src/park.asm src/gen/tables0.inc ../../shared/*.inc
	mkdir -p build
	dasm src/park.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/park.lst -sbuild/park.sym

run: $(ROM)
	stella -bs F4SC $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/park.png

# The site's copy of the cartridge, and its manual page.
site: $(ROM)
	mkdir -p ../../site/paddock
	cp $(ROM) ../../site/paddock/park.bin
	python3 ../../site/build.py

# Copies for the site's pictures: a full park, and one with the tyrannosaur out.
demo: src/gen/tables0.inc
	mkdir -p build
	dasm src/park.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym
	dasm src/park.asm -Isrc -I../../shared -f3 -DDEMO=2 -obuild/demo2.bin -sbuild/demo2.sym

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py
# Hold the cartridge to the Python rules, tick by tick.
compare: all
	python3 tools/compare.py --ticks 6000 --seed 1
	python3 tools/compare.py --ticks 6000 --seed 4 --level 2 --alarm 0

clean:
	rm -rf build src/gen
