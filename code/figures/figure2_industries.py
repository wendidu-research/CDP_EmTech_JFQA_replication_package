"""
Figure 2: Emerging technology investment references by industry, drawn from
the data in data/figures/figure2_data.csv: for each Fama-French 12 industry,
the share of the regression-sample earnings calls (129,066 calls) with at
least one emerging technology investment reference (mean of ET INVESTMENT, 0/1).

Usage: python code/figures/figure2_industries.py
Output: output/figures/industry_level.png
"""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data" / "figures" / "figure2_data.csv"
OUT = ROOT / "output" / "figures"
sns.set(style="whitegrid")

data = pd.read_csv(DATA).sort_values(by="share_et_investment")
OUT.mkdir(parents=True, exist_ok=True)
plt.figure(figsize=(15, 15))
plt.barh(data["ff12_name"], data["share_et_investment"], color="b")
plt.xlabel("Average of ET Investment (0/1)", fontsize=25)
plt.ylabel("Industries", fontsize=25)
plt.tick_params(axis="x", labelsize=25)
plt.tick_params(axis="y", labelsize=25)
plt.savefig(OUT / "industry_level.png", bbox_inches="tight")
print(f"Figure written to {OUT / 'industry_level.png'}")
