# Airfield
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/field.bin

.PHONY: all run check compare site demo test balance clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/field_model.py
	python3 tools/make_tables.py

$(ROM): src/field.asm src/gen/tables0.inc ../../shared/*.inc
	mkdir -p build
	dasm src/field.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/field.lst -sbuild/field.sym

run: $(ROM)
	stella -bs F4SC $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/field.png

# The site's copy of the cartridge, and its manual page.
site: $(ROM)
	mkdir -p ../../site/airfield
	cp $(ROM) ../../site/airfield/field.bin
	python3 ../../site/build.py

# A copy with a busy field, for the site's pictures.
demo: src/gen/tables0.inc
	mkdir -p build
	dasm src/field.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym

# Hold the cartridge to the Python rules, tick by tick.
compare: $(ROM)
	python3 tools/compare.py --ticks 6000 --seed 1
	python3 tools/compare.py --ticks 6000 --seed 4 --level 2

test:
	cd sims && python3 test_model.py
balance:
	cd sims && python3 balance.py

clean:
	rm -rf build src/gen sims/__pycache__
.DELETE_ON_ERROR:
