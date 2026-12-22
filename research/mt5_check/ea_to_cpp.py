# Turns mt5/SMC_Signals_EA.mq5 into C++ for the simulated broker in sim.cpp (mechanical: arrays -> std::vector, inputs -> globals).
import re, sys
src = open(sys.argv[1]).read()
out = []
for line in src.split('\n'):
    if line.startswith('#property') or line.startswith('input group'): continue
    line = line.replace('#include <Trade/Trade.mqh>', '#include "mt5mock.h"').replace('#include "SMC_Core.mqh"', '#include "../../mt5/SMC_Core.mqh"').replace('#include "SMC_Patterns.mqh"', '#include "../../mt5/SMC_Patterns.mqh"').replace('#include "SMC_Edge.mqh"', '#include "../../mt5/SMC_Edge.mqh"')
    if line.startswith('input '): line = line[6:]
    line = re.sub(r'\b(\w+)\s+(\w+)\[\];', r'std::vector<\1> \2;', line)
    line = re.sub(r'\b(\w+) &(\w+)\[\]', r'std::vector<\1> &\2', line)
    line = re.sub(r'\(string\)([\w.]+(?:\(\))?)', r'ToStr(\1)', line)
    line = re.sub(r"C'(\d+),(\d+),(\d+)'", r'((color)(\1 | (\2 << 8) | (\3 << 16)))', line)
    out.append(line)
open(sys.argv[2], 'w').write('\n'.join(out))
