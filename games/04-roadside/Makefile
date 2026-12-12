# Roadside. The rules only, so far: there is no cartridge yet.
.PHONY: test play balance clean

test:
	cd sims && python3 test_model.py
play:
	cd sims && python3 play.py
balance:
	cd sims && python3 balance.py

clean:
	rm -rf sims/__pycache__
