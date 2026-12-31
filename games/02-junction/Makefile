# Junction
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/line.bin

.DELETE_ON_ERROR:
.PHONY: all run check compare strange crowd site demo test play balance clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/line_model.py
	python3 tools/make_tables.py

src/gen/qrtab.inc: ../../shared/qr/send.py ../../shared/qr/qr.py tools/report.py
	mkdir -p src/gen
	python3 -B ../../shared/qr/send.py tools/report.py $@

$(ROM): src/line.asm src/code_zp.inc src/notes.inc src/pack.inc src/gen/tables0.inc src/gen/qrtab.inc ../../shared/*.inc ../../shared/qr/*.inc
	mkdir -p build
	dasm src/line.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/line.lst -sbuild/line.sym

run: $(ROM)
	stella -bs 3E -pp YES -ppblend 60 $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/line.png

# The site's copy of the cartridge, and its manual page.
site: $(ROM)
	mkdir -p ../../site/junction
	cp $(ROM) ../../site/junction/line.bin
	python3 -B ../../shared/qr/spec.py $(ROM:.bin=.sym) src/gen/qrtab.inc ../../site/junction/report.json
	python3 ../../site/build.py

# A copy that starts with all four tracks busy, for the site's picture of the line.
demo: src/gen/tables0.inc src/gen/qrtab.inc
	mkdir -p build
	dasm src/line.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py

# Hold the cartridge to the Python rules, tick by tick.
compare: all
	python3 tools/compare.py --ticks 9000 --seed 77 --level 2
	python3 tools/compare.py --ticks 3000 --seed 9 --idle
	python3 tools/compare.py --ticks 40000 --seed 1 --level 1
	python3 tools/compare.py --ticks 40000 --seed 2 --level 2 --plan "mail only"
	python3 tools/compare.py --ticks 40000 --seed 5 --level 0 --plan "steady" --sellat 11
	python3 tools/compare.py --ticks 40000 --seed 1 --level 0 --plan "borrows"

# the report's code, of games no one would play
strange: $(ROM)
	python3 -B tools/strange.py 24 1
	python3 -B tools/strange.py 24 2

# the time left over with the line as busy as it can be
crowd: $(ROM)
	python3 -B tools/crowd.py 5000 1
	python3 -B tools/crowd.py 5000 2

clean:
	rm -rf build src/gen
