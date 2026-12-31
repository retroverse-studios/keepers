# Paddock
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/park.bin

.DELETE_ON_ERROR:
.PHONY: all run check compare strange crowd site demo test play balance plans clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/park_model.py
	python3 tools/make_tables.py

src/gen/qrtab.inc: ../../shared/qr/send.py ../../shared/qr/qr.py tools/report.py
	mkdir -p src/gen
	python3 -B ../../shared/qr/send.py tools/report.py $@

$(ROM): src/park.asm src/code_zp.inc src/notes.inc src/pack.inc src/gen/tables0.inc src/gen/qrtab.inc ../../shared/*.inc ../../shared/qr/*.inc
	mkdir -p build
	dasm src/park.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/park.lst -sbuild/park.sym

run: $(ROM)
	stella -bs 3E -pp YES -ppblend 60 $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/park.png

# The site's copy of the cartridge, and its manual page.
site: $(ROM)
	mkdir -p ../../site/paddock
	cp $(ROM) ../../site/paddock/park.bin
	python3 -B ../../shared/qr/spec.py $(ROM:.bin=.sym) src/gen/qrtab.inc ../../site/paddock/report.json
	python3 ../../site/build.py

# Copies for the site's pictures: a full park, and one with the tyrannosaur out.
demo: src/gen/tables0.inc src/gen/qrtab.inc
	mkdir -p build
	dasm src/park.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym
	dasm src/park.asm -Isrc -I../../shared -f3 -DDEMO=2 -obuild/demo2.bin -sbuild/demo2.sym

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py
plans:
	cd sims && python3 -B plans.py

# Hold the cartridge to the Python rules, tick by tick.
compare: all
	python3 tools/compare.py --ticks 6000 --seed 1
	python3 tools/compare.py --ticks 6000 --seed 4 --level 2 --alarm 0
	python3 tools/compare.py --ticks 40000 --seed 1 --level 2 --plan "never mends, wardens"
	python3 tools/compare.py --ticks 40000 --seed 3 --level 1 --plan "three, mends late, open"
	python3 tools/compare.py --ticks 40000 --seed 1 --level 1 --plan "sells park, summer 1929"
	python3 tools/compare.py --ticks 40000 --seed 1 --level 0 --plan "three, mends late, wardens"

# the report's code, of games no one would play
strange: $(ROM)
	python3 -B tools/strange.py 24 1
	python3 -B tools/strange.py 24 2

# the time left over with the park as busy as it can be
crowd: $(ROM)
	python3 -B tools/crowd.py 5000 1
	python3 -B tools/crowd.py 5000 2

clean:
	rm -rf build src/gen
