"""
Figure 4: Percentage of firms referencing artificial intelligence, blockchain
and cloud computing in their earnings calls, by year, drawn from the data in
data/figures/figure4_data.csv (year, p_firm_ai, p_firm_bc, p_firm_cc; in %).

Usage: python code/figures/figure4_trends.py
Output: output/figures/tech_example_trends.png
"""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data" / "figures" / "figure4_data.csv"
OUT = ROOT / "output" / "figures"

pt_number = pd.read_csv(DATA, index_col="year")
OUT.mkdir(parents=True, exist_ok=True)

fig, ax1 = plt.subplots(1, 1, figsize=(16, 9), dpi=80)
ln1 = ax1.plot(pt_number.index, pt_number["p_firm_ai"], label="Artificial intelligence", marker="*", markersize=1.5, linewidth=5, linestyle="-", color="blue")
ln2 = ax1.plot(pt_number.index, pt_number["p_firm_bc"], label="Blockchain", marker="*", markersize=1.5, linewidth=5, linestyle="--", color="darkgreen")
ln3 = ax1.plot(pt_number.index, pt_number["p_firm_cc"], label="Cloud computing", linestyle="dashdot", linewidth=5, color="#B82E2E")

ax1.set_xlabel("Year", fontsize=25)
ax1.tick_params(axis="x", rotation=0, labelsize=25)
ax1.set_ylabel("Percentage of Firms (%)", fontsize=25)
ax1.tick_params(axis="y", rotation=0, labelsize=25)
ax1.grid(alpha=.4)

lns = ln1 + ln2 + ln3
labs = [l.get_label() for l in lns]
plt.legend(lns, labs, loc="upper left", fontsize=25)

fig.tight_layout()
plt.savefig(OUT / "tech_example_trends.png")
print(f"Figure written to {OUT / 'tech_example_trends.png'}")
