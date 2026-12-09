# Provenance only: generates arrhenius.pdf and arrhenius.svg for the example
# paper. Not run by the build or the tests (AGENTS.md rule 1, ADR 0002).
# Illustrative curve from the Arrhenius equation; no measured data.
# Run key example.arrhenius.relative-rate in ../figure-provenance.json.
import sys
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
matplotlib.rcParams["svg.hashsalt"] = "scipub"
R = 8.314462618  # J mol^-1 K^-1 (CODATA 2018)
Ea = 50e3        # J mol^-1, illustrative only
T_ref = 298.15   # K
t_c = np.linspace(25, 250, 226)
T = t_c + 273.15
rel = np.exp(-Ea / R * (1 / T - 1 / T_ref))
fig, ax = plt.subplots(figsize=(5.0, 3.2), dpi=100)
ax.semilogy(t_c, rel, color="0.15", lw=1.5)
ax.set_xlabel("Temperature (°C)")
ax.set_ylabel("Rate relative to 25 °C")
ax.set_xlim(25, 250)
ax.grid(True, which="both", lw=0.3, color="0.8")
fig.tight_layout()
out = sys.argv[1]
fig.savefig(out + ".svg", metadata={"Date": None})
fig.savefig(out + ".pdf", metadata={"CreationDate": None, "ModDate": None})
print(rel[-1])
