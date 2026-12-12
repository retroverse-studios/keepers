# Branch Line
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/line.bin

.PHONY: all run check compare test play balance site demo clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/line_model.py
	python3 tools/make_tables.py

$(ROM): src/line.asm src/gen/tables0.inc ../../shared/*.inc
	mkdir -p build
	dasm src/line.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/line.lst -sbuild/line.sym

run: $(ROM)
	stella -bs F4SC $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/line.png

compare: $(ROM)
	python3 tools/compare.py --ticks 9000 --seed 1
	python3 tools/compare.py --ticks 9000 --seed 77 --level 2
	python3 tools/compare.py --ticks 9000 --seed 5 --level 0
	python3 tools/compare.py --ticks 3000 --seed 9 --idle

# Copy the cartridge file to its page on the site, and build the manual's page.
site: $(ROM)
	cp $(ROM) ../../site/branch-line/line.bin
	python3 ../../site/build.py

# A copy that starts with all four tracks busy, for the site's picture of the line.
demo: src/gen/tables0.inc
	mkdir -p build
	dasm src/line.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py
clean:
	rm -rf build src/gen
