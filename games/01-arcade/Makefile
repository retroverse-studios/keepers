# Arcade
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/arcade.bin

.PHONY: all run check compare strange crowd test play balance plans site clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/arcade_model.py
	python3 tools/make_tables.py

src/gen/qrtab.inc: ../../shared/qr/send.py ../../shared/qr/qr.py tools/report.py
	mkdir -p src/gen
	python3 -B ../../shared/qr/send.py tools/report.py $@

$(ROM): src/arcade.asm src/code_zp.inc src/notes.inc src/pack.inc src/gen/tables0.inc src/gen/qrtab.inc ../../shared/*.inc ../../shared/qr/*.inc
	mkdir -p build
	dasm src/arcade.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/arcade.lst -sbuild/arcade.sym

run: $(ROM)
	stella -bs 3E -pp YES -ppblend 60 $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/arcade.png

compare: $(ROM)
	python3 tools/compare.py --ticks 9000 --seed 1
	python3 tools/compare.py --ticks 9000 --seed 77 --level 2
	python3 tools/compare.py --ticks 5000 --seed 5 --level 0
	python3 tools/compare.py --ticks 5000 --seed 4242 --furnished --idle
	python3 tools/compare.py --ticks 33000 --seed 21 --plan "by pull, swaps"
	python3 tools/compare.py --ticks 33000 --seed 22 --level 2 --plan "50c from 7"

# the report's code, of games no one would play
strange: $(ROM)
	python3 -B tools/strange.py 24 1
	python3 -B tools/strange.py 24 2

# the time left over with the floor as busy as it can be
crowd: $(ROM)
	python3 -B tools/crowd.py 5000 1
	python3 -B tools/crowd.py 5000 2

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py 40 -v
plans:
	cd sims && python3 -B plans.py
# Copy the cartridge file to its page on the site, and build the manual's page.
site: $(ROM)
	cp $(ROM) ../../site/arcade/arcade.bin
	python3 -B ../../shared/qr/spec.py $(ROM:.bin=.sym) src/gen/qrtab.inc ../../site/arcade/report.json
	python3 ../../site/build.py

clean:
	rm -rf build src/gen
.DELETE_ON_ERROR:
