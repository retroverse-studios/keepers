# Paddock
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/park.bin

.PHONY: all run check compare test play balance clean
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

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py
clean:
	rm -rf build src/gen
