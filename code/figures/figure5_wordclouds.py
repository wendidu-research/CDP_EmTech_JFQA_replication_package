"""
Figure 5: Emerging technologies discussed in an investment context, by CPC
section of the technology's top patent classes (word clouds), drawn from the
data in data/figures/figure5_data.csv: number of emerging technology investment
references per technology, for each CPC section (A, B, C, E, F, G, H).

Usage: python code/figures/figure5_wordclouds.py
Output: output/figures/wordcloud_cpc_{A,B,C,E,F,G,H}.png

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
DATA = ROOT / "data" / "figures" / "figure5_data.csv"
OUT = ROOT / "output" / "figures"
sns.set(style="whitegrid")

data = pd.read_csv(DATA)
OUT.mkdir(parents=True, exist_ok=True)
for cpc_sec in ["A", "B", "C", "E", "F", "G", "H"]:
    pt = data[data["cpc_section"] == cpc_sec]
    wc = WordCloud(width=800, height=400, background_color="white", colormap="viridis")
    wc.generate_from_frequencies(dict(zip(pt["technology"], pt["references"])))
    plt.figure(figsize=(10, 5))
    plt.imshow(wc, interpolation="bilinear")
    plt.axis("off")
    plt.savefig(OUT / f"wordcloud_cpc_{cpc_sec}.png", dpi=100, bbox_inches="tight")
    plt.close()
print(f"Word clouds written to {OUT}")
