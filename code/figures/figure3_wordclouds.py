"""
Figure 3: Emerging technologies discussed in an investment context, by period
(word clouds), drawn from the data in data/figures/figure3_data.csv:
number of emerging technology investment references per technology and period
(Panel A: 2001-2006, B: 2007-2012, C: 2013-2018, D: 2019-2022).

Usage: python code/figures/figure3_wordclouds.py
Output: output/figures/wordcloud_{01_06,07_12,13_18,19_22}.png

The word cloud package places words at random, so the layout differs between
runs; the word sizes (the counts) do not.
"""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns
from wordcloud import WordCloud

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data" / "figures" / "figure3_data.csv"
OUT = ROOT / "output" / "figures"
sns.set(style="whitegrid")

data = pd.read_csv(DATA)
OUT.mkdir(parents=True, exist_ok=True)
for period in ["01_06", "07_12", "13_18", "19_22"]:
    pt = data[data["period"] == period]
    wc = WordCloud(width=800, height=400, background_color="white", colormap="viridis")
    wc.generate_from_frequencies(dict(zip(pt["technology"], pt["references"])))
    plt.figure(figsize=(10, 5))
    plt.imshow(wc, interpolation="bilinear")
    plt.axis("off")
    plt.savefig(OUT / f"wordcloud_{period}.png", dpi=100, bbox_inches="tight")
    plt.close()
print(f"Word clouds written to {OUT}")
