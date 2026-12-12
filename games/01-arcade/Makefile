# The Arcade
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/arcade.bin

.PHONY: all run check compare test play balance clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/arcade_model.py
	python3 tools/make_tables.py

$(ROM): src/arcade.asm src/gen/tables0.inc ../../shared/*.inc
	mkdir -p build
	dasm src/arcade.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/arcade.lst -sbuild/arcade.sym

run: $(ROM)
	stella -bs F4SC -pp YES -ppblend 60 $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/arcade.png

compare: $(ROM)
	python3 tools/compare.py --ticks 9000 --seed 1
	python3 tools/compare.py --ticks 9000 --seed 77
	python3 tools/compare.py --ticks 9000 --seed 4242 --idle
	python3 tools/compare.py --ticks 5000 --seed 5 --level 0
	python3 tools/compare.py --ticks 5000 --seed 6 --level 2

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py 40 -v
clean:
	rm -rf build src/gen
.DELETE_ON_ERROR:
