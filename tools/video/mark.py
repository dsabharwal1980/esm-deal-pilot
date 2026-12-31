"""mark.py KEY -> logs a time marker (LAPSE_START / LAPSE_END) into $CAPLOG without changing the caption."""
import os, sys, time
with open(os.environ['CAPLOG'], 'a') as f: f.write(f"{int(time.time() * 1000)}|{sys.argv[1]}\n")
