# Island
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/island.bin

.DELETE_ON_ERROR:
.PHONY: all run check compare strange crowd site demo test balance clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/island_model.py
	python3 tools/make_tables.py

src/gen/qrtab.inc: ../../shared/qr/send.py ../../shared/qr/qr.py tools/report.py
	mkdir -p src/gen
	python3 -B ../../shared/qr/send.py tools/report.py $@

$(ROM): src/island.asm src/code_zp.inc src/notes.inc src/pack.inc src/pack2.inc src/gen/tables0.inc src/gen/qrtab.inc ../../shared/*.inc ../../shared/qr/*.inc
	mkdir -p build
	dasm src/island.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/island.lst -sbuild/island.sym

run: $(ROM)
	stella -bs 3E -pp YES -ppblend 60 $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/island.png

# The site's copy of the cartridge, and its manual page.
site: $(ROM)
	mkdir -p ../../site/island
	cp $(ROM) ../../site/island/island.bin
	python3 -B ../../shared/qr/spec.py $(ROM:.bin=.sym) src/gen/qrtab.inc ../../site/island/report.json
	python3 ../../site/build.py

# A copy with a built-up island, for the site's pictures.
demo: src/gen/tables0.inc src/gen/qrtab.inc
	mkdir -p build
	dasm src/island.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym

# Hold the cartridge to the Python rules, tick by tick.
compare: $(ROM)
	python3 tools/compare.py --ticks 6000 --seed 1
	python3 tools/compare.py --ticks 6000 --seed 4 --level 2
	python3 tools/compare.py --ticks 6000 --seed 6 --fickle
	python3 tools/compare.py --ticks 6000 --seed 2 --tear

# the report's code, of games no one would play
strange: $(ROM)
	python3 -B tools/strange.py 21 1
	python3 -B tools/strange.py 21 2

# the time left over with the island as busy as it can be
crowd: $(ROM)
	python3 -B tools/crowd.py 5000 1
	python3 -B tools/crowd.py 5000 2

test:
	cd sims && python3 test_model.py
balance:
	cd sims && python3 balance.py

clean:
	rm -rf build src/gen sims/__pycache__
.DELETE_ON_ERROR:
