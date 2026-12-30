# Roadside
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/road.bin

.PHONY: all run check compare test play balance site demo clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/road_model.py
	python3 tools/make_tables.py

$(ROM): src/road.asm src/gen/tables0.inc ../../shared/*.inc
	mkdir -p build
	dasm src/road.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/road.lst -sbuild/road.sym

run: $(ROM)
	stella -bs F4SC $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/road.png

# The site's copy of the cartridge, and its manual page.
site: $(ROM)
	mkdir -p ../../site/roadside
	cp $(ROM) ../../site/roadside/road.bin
	python3 ../../site/build.py

# A copy with a built-up town, for the site's pictures.
demo: src/gen/tables0.inc
	mkdir -p build
	dasm src/road.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym

# Hold the cartridge to the Python rules, tick by tick.
compare: $(ROM)
	python3 tools/compare.py --ticks 6000 --seed 1
	python3 tools/compare.py --ticks 6000 --seed 4 --level 2
	python3 tools/compare.py --ticks 6000 --seed 2 --churn

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py

clean:
	rm -rf build src/gen sims/__pycache__
.DELETE_ON_ERROR:
