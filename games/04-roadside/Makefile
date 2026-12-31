# Roadside
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/road.bin

.DELETE_ON_ERROR:
.PHONY: all run check compare strange crowd test play balance site demo clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/road_model.py
	python3 tools/make_tables.py

src/gen/qrtab.inc: ../../shared/qr/send.py ../../shared/qr/qr.py tools/report.py
	mkdir -p src/gen
	python3 -B ../../shared/qr/send.py tools/report.py $@

$(ROM): src/road.asm src/code_zp.inc src/notes.inc src/pack.inc src/gen/tables0.inc src/gen/qrtab.inc ../../shared/*.inc ../../shared/qr/*.inc
	mkdir -p build
	dasm src/road.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/road.lst -sbuild/road.sym

run: $(ROM)
	stella -bs 3E -pp YES -ppblend 60 $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/road.png

# The site's copy of the cartridge, and its manual page.
site: $(ROM)
	mkdir -p ../../site/roadside
	cp $(ROM) ../../site/roadside/road.bin
	python3 -B ../../shared/qr/spec.py $(ROM:.bin=.sym) src/gen/qrtab.inc ../../site/roadside/report.json
	python3 ../../site/build.py

# A copy with a built-up town, for the site's pictures.
demo: src/gen/tables0.inc src/gen/qrtab.inc
	mkdir -p build
	dasm src/road.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym

# Hold the cartridge to the Python rules, tick by tick.
compare: $(ROM)
	python3 tools/compare.py --ticks 6000 --seed 1
	python3 tools/compare.py --ticks 6000 --seed 4 --level 2
	python3 tools/compare.py --ticks 6000 --seed 2 --churn

# the report's code, of games no one would play
strange: $(ROM)
	python3 -B tools/strange.py 24 1
	python3 -B tools/strange.py 24 2

# the time left over with the street as busy as it can be
crowd: $(ROM)
	python3 -B tools/crowd.py 5000 1
	python3 -B tools/crowd.py 5000 2

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py

clean:
	rm -rf build src/gen sims/__pycache__
