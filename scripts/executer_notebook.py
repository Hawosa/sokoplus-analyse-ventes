"""Exécute 03_python/analyse_sokoplus.ipynb et vérifie qu'il a bien lu PostgreSQL."""
from pathlib import Path

import nbformat
from nbclient import NotebookClient

DOSSIER = Path(__file__).resolve().parents[1] / "03_python"
FICHIER = DOSSIER / "analyse_sokoplus.ipynb"

nb = nbformat.read(FICHIER, as_version=4)
NotebookClient(nb, timeout=120, kernel_name="python3", resources={"metadata": {"path": str(DOSSIER)}}).execute()

texte = "".join(s.get("text", "") for c in nb.cells for s in c.get("outputs", []))
if "Source : PostgreSQL" not in texte:
    raise SystemExit("Le notebook n'a pas pu se connecter à PostgreSQL.")
nbformat.write(nb, FICHIER)
print("\n".join(l for l in texte.splitlines() if l.startswith(("Source", "✅", "Remises", "124"))))
