# The Arcade
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/floor.bin

.PHONY: all run check test play balance clean
all: $(ROM)

src/gen/tables.inc: tools/make_tables.py sims/arcade_model.py
	python3 tools/make_tables.py

$(ROM): src/floor.asm src/gen/tables.inc ../../shared/*.inc
	mkdir -p build
	dasm src/floor.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/floor.lst -sbuild/floor.sym

run: $(ROM)
	stella -bs F4SC -pp YES -ppblend 60 $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/floor.png

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py 40 -v
clean:
	rm -rf build src/gen
.DELETE_ON_ERROR:
