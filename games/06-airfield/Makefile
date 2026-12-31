# Airfield
CHECK = node $(HOME)/.claude/skills/atari-2600/scripts/check.mjs
ROM = build/field.bin

.DELETE_ON_ERROR:
.PHONY: all run check compare strange crowd site demo test balance clean
all: $(ROM)

src/gen/tables0.inc: tools/make_tables.py sims/field_model.py
	python3 tools/make_tables.py

src/gen/qrtab.inc: ../../shared/qr/send.py ../../shared/qr/qr.py tools/report.py
	mkdir -p src/gen
	python3 -B ../../shared/qr/send.py tools/report.py $@

$(ROM): src/field.asm src/code_zp.inc src/notes.inc src/pack.inc src/gen/tables0.inc src/gen/qrtab.inc ../../shared/*.inc ../../shared/qr/*.inc
	mkdir -p build
	dasm src/field.asm -Isrc -I../../shared -f3 -o$(ROM) -lbuild/field.lst -sbuild/field.sym

run: $(ROM)
	stella -bs 3E -pp YES -ppblend 60 $(ROM)

check: $(ROM)
	$(CHECK) $(ROM) --png build/field.png

# The site's copy of the cartridge, and its manual page.
site: $(ROM)
	mkdir -p ../../site/airfield
	cp $(ROM) ../../site/airfield/field.bin
	python3 -B ../../shared/qr/spec.py $(ROM:.bin=.sym) src/gen/qrtab.inc ../../site/airfield/report.json
	python3 ../../site/build.py

# A copy with a busy field, for the site's pictures.
demo: src/gen/tables0.inc src/gen/qrtab.inc
	mkdir -p build
	dasm src/field.asm -Isrc -I../../shared -f3 -DDEMO=1 -obuild/demo.bin -sbuild/demo.sym

# Hold the cartridge to the Python rules, tick by tick.
compare: all
	python3 tools/compare.py --ticks 6000 --seed 1
	python3 tools/compare.py --ticks 6000 --seed 4 --level 2

# the report's code, of games no one would play
strange: $(ROM)
	python3 -B tools/strange.py 24 1
	python3 -B tools/strange.py 24 2

# the time left over with the field as busy as it can be
crowd: $(ROM)
	python3 -B tools/crowd.py 5000 1
	python3 -B tools/crowd.py 5000 2

test:
	cd sims && python3 test_model.py
balance:
	cd sims && python3 balance.py

clean:
	rm -rf build src/gen sims/__pycache__
