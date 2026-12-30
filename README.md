# SokoPlus Distribution — Pourquoi la marge baisse quand les ventes montent ?

**Projet de data analyst de bout en bout : Excel · SQL (PostgreSQL) · Python · Power BI**

> Projet de fin de bootcamp DataLendo. Entreprise et données fictives.

![Page 1 du tableau de bord](images/dashboard_page1.png)

## Le contexte
SokoPlus Distribution approvisionne des commerçants dans six capitales africaines. En 2026, ses ventes ont fortement progressé, mais sa rentabilité a baissé. La Directrice commerciale demande où l'entreprise perd de la marge, pourquoi, et que faire en 2027.

## Les résultats en 30 secondes
| Constat | Chiffre |
|---|---|
| Croissance du CA 2026 | +23,7 % (1 750 572 $ → 2 166 163 $) |
| Évolution du taux de marge | −1,3 point (20,8 % → 19,6 %) |
| Marge perdue, cause n°1 : remises terrain triplées au Sénégal et au Cameroun depuis avril | ≈ 33 900 $ |
| Marge perdue, cause n°2 : coûts alimentaires +9 % depuis juillet, prix inchangés | ≈ 27 300 $ |
| Pays ayant atteint leur objectif | 2 sur 6 (Sénégal, Togo) |
| Clients qui font 80 % du CA | 202 sur 847 (24 %) |
| Clients actifs en 2025, silencieux depuis juillet 2026 | 124, soit 214 000 $ de CA 2025 |

**Recommandations 2027**
- Plafonner à 5 % les remises terrain au Sénégal et au Cameroun.
- Renégocier cinq produits alimentaires, ou augmenter leurs prix d'environ 9 %.
- Appeler en janvier les dix plus gros clients silencieux.
- Suivre remises et marge chaque mois dans le tableau de bord.

→ Synthèse complète : [Markdown](05_rapport/synthese.md) · [PDF](05_rapport/synthese.pdf)

## La démarche
```mermaid
flowchart LR
    A[ERP<br/>CSV bruts] --> C[(PostgreSQL<br/>raw → clean → analytics)]
    B[Fichiers Excel] -->|Power Query| C
    C --> D[Python<br/>pandas · Plotly · RFM]
    D -->|segments| C
    C -->|CSV nettoyés| E[Power BI]
    D -->|segments| E
    E --> F[Recommandations]
```

| Étape | Outil | Ce que j'ai fait |
|---|---|---|
| 1 | Excel | Nettoyage du catalogue et dépivotage des objectifs avec Power Query ([classeur](01_excel/sokoplus_preparation.xlsx), [code M](01_excel/power_query.m)) |
| 2 | SQL | Mesure des défauts, nettoyage, modèle en étoile, contrôles bloquants, 9 analyses métier ([scripts](02_sql/)) |
| 3 | Python | Chiffrage des deux causes, cascade du taux de marge, segmentation RFM ([notebook](03_python/analyse_sokoplus.ipynb)) |
| 4 | Power BI | Modèle en étoile, mesures DAX, tableau de bord de 3 pages ([fichier .pbix](04_powerbi/SokoPlus_Dashboard.pbix), [projet .pbip](04_powerbi/SokoPlus_Dashboard.pbip)) |
| 5 | Rapport | Synthèse d'une page pour le Comité de direction |

### Ce que le nettoyage a retiré
| | Brut | Retenu | Raison |
|---|---:|---:|---|
| Clients | 914 | 900 | 14 doublons |
| Commandes | 14 226 | 13 201 | 9 sans client connu, 1 016 annulées ou retournées |
| Lignes de vente | 35 517 | 32 641 | 150 doublons, 2 554 lignes de commandes écartées, 172 quantités impossibles |

## Aperçu
![Taux de remise par pays et canal](images/02_remises_pays_canal.png)
![Cascade du taux de marge](images/04_cascade_taux_de_marge.png)
![Page 2 du tableau de bord](images/dashboard_page2.png)
![Page 3 du tableau de bord](images/dashboard_page3.png)

## Reproduire le projet
**Prérequis :** PostgreSQL 15+, Python 3.10+, Excel 2016+, Power BI Desktop.

```bash
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt

# Ajouter « -p 5433 » si votre serveur PostgreSQL n'écoute pas sur le port 5432
psql -U postgres -c "CREATE DATABASE sokoplus;"
psql -U postgres -d sokoplus -f 02_sql/01_creer_schemas.sql      # supprime et recrée les 3 schémas
psql -U postgres -d sokoplus -f 02_sql/02_charger_donnees.sql
# … puis les scripts 03 à 08 dans l'ordre
```

1. Copier `.env.example` en `.env`, y mettre le mot de passe et le port PostgreSQL. Sans PostgreSQL, le notebook lit les CSV de `data/processed/`.
2. Exécuter `03_python/analyse_sokoplus.ipynb`.
3. Ouvrir `04_powerbi/SokoPlus_Dashboard.pbip`, adapter le paramètre `DossierDonnees` (*Transformer les données → Modifier les paramètres*), puis *Actualiser*. Même principe pour `DossierExcel` dans le classeur Excel.

Le sujet du projet est conservé dans [docs/CONSIGNES_PROJET.md](docs/CONSIGNES_PROJET.md).

## Compétences démontrées
- Contrôle qualité des données : mesurer avant de corriger, prouver les totaux
- Modélisation en étoile, SQL avec fonctions de fenêtrage
- Chiffrage des causes d'une baisse de marge
- Segmentation clients RFM, avec des règles justifiées
- Tableau de bord et synthèse pour des décideurs

## Auteur
**Hawo Sall** — [GitHub](https://github.com/Hawosa)
