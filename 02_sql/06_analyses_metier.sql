-- =============================================================================
-- SokoPlus Distribution — Étape SQL 6 : répondre aux questions de la Direction
-- -----------------------------------------------------------------------------
-- « Nos ventes ont fortement progressé en 2026, mais notre rentabilité baisse.
--   Où perdons-nous de la marge, et que faire en 2027 ? »
-- Pour chaque question : la requête, puis le résultat et l'interprétation.
-- =============================================================================

-- Q1. Indicateurs clés par année et évolution
WITH kpi AS (
    SELECT EXTRACT(YEAR FROM date_commande)::INT AS annee,
           SUM(ca_net)                 AS ca_net,
           SUM(marge_brute)            AS marge,
           COUNT(DISTINCT commande_id) AS commandes,
           COUNT(DISTINCT client_id)   AS clients_actifs
    FROM clean.fact_ventes
    GROUP BY 1
)
SELECT annee,
       ROUND(ca_net)                                                          AS ca_net,
       ROUND(100 * (ca_net / LAG(ca_net) OVER w - 1), 1)                      AS evol_ca_pct,
       ROUND(marge)                                                           AS marge_brute,
       ROUND(100 * (marge / LAG(marge) OVER w - 1), 1)                        AS evol_marge_pct,
       ROUND(100 * marge / ca_net, 2)                                         AS taux_marge_pct,
       ROUND(100 * (marge / ca_net - LAG(marge / ca_net) OVER w), 2)          AS ecart_taux_pts,
       commandes,
       ROUND(ca_net / commandes, 2)                                           AS panier_moyen,
       ROUND(100 * ((ca_net / commandes) / LAG(ca_net / commandes) OVER w - 1), 1) AS evol_panier_pct,
       clients_actifs
FROM kpi
WINDOW w AS (ORDER BY annee)
ORDER BY annee;
-- Résultat : CA +23,7 % · marge +16,2 % · taux de marge 20,83 % -> 19,56 % (-1,27 pt)
--            panier 287,03 $ -> 305,87 $ · clients actifs 748 -> 847
-- Lecture : la marge progresse en dollars, mais moins vite que les ventes.

-- Q2. Taux de marge par pays, 2025 vs 2026
SELECT c.pays,
       ROUND(100 * SUM(marge_brute) FILTER (WHERE date_commande <  '2026-01-01')
                 / SUM(ca_net)      FILTER (WHERE date_commande <  '2026-01-01'), 2) AS taux_2025,
       ROUND(100 * SUM(marge_brute) FILTER (WHERE date_commande >= '2026-01-01')
                 / SUM(ca_net)      FILTER (WHERE date_commande >= '2026-01-01'), 2) AS taux_2026,
       ROUND(100 * (SUM(marge_brute) FILTER (WHERE date_commande >= '2026-01-01')
                  / SUM(ca_net)      FILTER (WHERE date_commande >= '2026-01-01')
                  - SUM(marge_brute) FILTER (WHERE date_commande <  '2026-01-01')
                  / SUM(ca_net)      FILTER (WHERE date_commande <  '2026-01-01')), 2) AS ecart_pts
FROM clean.fact_ventes f
JOIN clean.dim_client c USING (client_id)
GROUP BY c.pays
ORDER BY ecart_pts;
-- Résultat : Sénégal -3,59 pts · Cameroun -3,23 pts · Togo -0,54 · Congo -0,21 · RDC +0,02 · Gabon +0,47
-- Lecture : la baisse est concentrée sur deux pays.

-- Q3. Piste n°1 — les remises : combinaisons pays × canal × semestre au-dessus de 8 %
SELECT c.pays, f.canal,
       EXTRACT(YEAR FROM date_commande)::INT || '-S' || CASE WHEN EXTRACT(MONTH FROM date_commande) <= 6 THEN 1 ELSE 2 END AS semestre,
       ROUND(100 * SUM(montant_remise) / SUM(ca_brut), 1) AS taux_remise_pct,
       ROUND(SUM(ca_brut))                                AS ca_brut
FROM clean.fact_ventes f
JOIN clean.dim_client c USING (client_id)
GROUP BY 1, 2, 3
HAVING SUM(montant_remise) / SUM(ca_brut) > 0.08
ORDER BY taux_remise_pct DESC;
-- Résultat : 4 lignes seulement, toutes « Commercial terrain » au Sénégal et au Cameroun en 2026
--            (S2 : 14,5 % et 14,2 % ; S1 : 9,9 % et 10,5 %).

-- Q3 bis. Point de comparaison : le taux de remise normal, par canal et par année
SELECT f.canal,
       EXTRACT(YEAR FROM date_commande)::INT AS annee,
       ROUND(100 * SUM(montant_remise) / SUM(ca_brut), 1) AS taux_remise_pct
FROM clean.fact_ventes f
GROUP BY 1, 2
ORDER BY 1, 2;
-- Résultat : terrain 4,9 % en 2025, WhatsApp 2,9 %, site web 2,1 %.
-- Lecture : la remise terrain normale est d'environ 5 %. Dans les deux pays, elle a triplé (à partir d'avril 2026).

-- Q4. Piste n°2 — les coûts : taux de marge par catégorie et par trimestre
SELECT TO_CHAR(date_commande, 'YYYY-"T"Q') AS trimestre,
       ROUND(100 * SUM(marge_brute) FILTER (WHERE categorie = 'Alimentaire')          / SUM(ca_net) FILTER (WHERE categorie = 'Alimentaire'), 1)          AS alimentaire,
       ROUND(100 * SUM(marge_brute) FILTER (WHERE categorie = 'Boissons')             / SUM(ca_net) FILTER (WHERE categorie = 'Boissons'), 1)             AS boissons,
       ROUND(100 * SUM(marge_brute) FILTER (WHERE categorie = 'Hygiène & Entretien')  / SUM(ca_net) FILTER (WHERE categorie = 'Hygiène & Entretien'), 1)  AS hygiene,
       ROUND(100 * SUM(marge_brute) FILTER (WHERE categorie = 'Petit électroménager') / SUM(ca_net) FILTER (WHERE categorie = 'Petit électroménager'), 1) AS electromenager,
       ROUND(100 * SUM(marge_brute) FILTER (WHERE categorie = 'Électronique')         / SUM(ca_net) FILTER (WHERE categorie = 'Électronique'), 1)         AS electronique
FROM clean.fact_ventes f
JOIN clean.dim_produit p USING (produit_id)
GROUP BY 1
ORDER BY 1;
-- Résultat : Alimentaire 13,5 % au T2 2026 -> 5,5 % aux T3 et T4. Les autres catégories restent stables.

-- Q4 bis. Est-ce le coût qui monte ou le prix qui baisse ? Alimentaire, base 100 = 1er semestre 2026
WITH a AS (
    SELECT f.produit_id,
           AVG(prix_unitaire) FILTER (WHERE date_commande BETWEEN '2026-01-01' AND '2026-06-30') AS prix_s1,
           AVG(prix_unitaire) FILTER (WHERE date_commande >= '2026-07-01')                       AS prix_s2,
           AVG(cout_unitaire) FILTER (WHERE date_commande BETWEEN '2026-01-01' AND '2026-06-30') AS cout_s1,
           AVG(cout_unitaire) FILTER (WHERE date_commande >= '2026-07-01')                       AS cout_s2
    FROM clean.fact_ventes f
    JOIN clean.dim_produit p USING (produit_id)
    WHERE p.categorie = 'Alimentaire'
    GROUP BY 1
)
SELECT ROUND(100 * AVG(prix_s2 / prix_s1), 1) AS indice_prix_vente_s2,
       ROUND(100 * AVG(cout_s2 / cout_s1), 1) AS indice_cout_achat_s2
FROM a;
-- Résultat : prix de vente 100,0 · coût d'achat 109,1
-- Lecture : les coûts ont augmenté de 9 % en juillet 2026 et les prix n'ont pas suivi.

-- Q5. Tendance mensuelle : CA net, cumul annuel, moyenne mobile sur 3 mois
WITH m AS (
    SELECT DATE_TRUNC('month', date_commande)::DATE AS mois, SUM(ca_net) AS ca_net
    FROM clean.fact_ventes GROUP BY 1
)
SELECT mois,
       ROUND(ca_net) AS ca_net,
       ROUND(SUM(ca_net) OVER (PARTITION BY EXTRACT(YEAR FROM mois) ORDER BY mois)) AS cumul_annuel,
       -- la moyenne n'est affichée qu'à partir de 3 mois disponibles
       CASE WHEN ROW_NUMBER() OVER (ORDER BY mois) >= 3
            THEN ROUND(AVG(ca_net) OVER (ORDER BY mois ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)) END AS moyenne_mobile_3m
FROM m
ORDER BY mois;
-- Résultat : décembre est le meilleur mois des deux années (213 277 $ puis 248 131 $).
-- Lecture : les ventes sont saisonnières, on compare donc toujours à la même période de l'an dernier.

-- Q6. Les 3 produits les plus contributeurs à la marge dans chaque catégorie en 2026
SELECT categorie, rang, nom_produit, marge_brute
FROM (
    SELECT p.categorie, p.nom_produit,
           ROUND(SUM(f.marge_brute)) AS marge_brute,
           RANK() OVER (PARTITION BY p.categorie ORDER BY SUM(f.marge_brute) DESC) AS rang
    FROM clean.fact_ventes f
    JOIN clean.dim_produit p USING (produit_id)
    WHERE f.date_commande >= '2026-01-01'
    GROUP BY p.categorie, p.nom_produit
) t
WHERE rang <= 3
ORDER BY categorie, rang;
-- Résultat : Farine 50 kg, Riz 25 kg et Huile 5 L dominent l'alimentaire ; Ventilateur sur pied (31 332 $)
--            est le premier contributeur à la marge, toutes catégories confondues.

-- Q7. Loi de Pareto : combien de clients font 80 % du CA 2026 ?
WITH ca AS (
    SELECT client_id, SUM(ca_net) AS ca
    FROM clean.fact_ventes
    WHERE date_commande >= '2026-01-01'
    GROUP BY client_id
), cumul AS (
    SELECT client_id, ca,
           -- part cumulée AVANT ce client : on inclut ainsi celui qui fait franchir les 80 %
           (SUM(ca) OVER (ORDER BY ca DESC, client_id) - ca) / SUM(ca) OVER () AS part_avant
    FROM ca
)
SELECT COUNT(*) FILTER (WHERE part_avant < 0.8)                              AS clients_80pct_ca,
       COUNT(*)                                                              AS clients_actifs_2026,
       ROUND(100.0 * COUNT(*) FILTER (WHERE part_avant < 0.8) / COUNT(*), 1) AS part_clients_pct
FROM cumul;
-- Résultat : 202 clients sur 847 (23,8 %) font 80 % du CA 2026.

-- Q8. Clients à risque : actifs en 2025, aucune commande depuis le 1er juillet 2026
WITH inactifs AS (
    SELECT client_id, MAX(date_commande) AS derniere,
           SUM(ca_net) FILTER (WHERE date_commande < '2026-01-01') AS ca_2025
    FROM clean.fact_ventes
    GROUP BY client_id
    HAVING MAX(date_commande) < '2026-07-01'
       AND MIN(date_commande) < '2026-01-01'
)
SELECT COUNT(*)                AS clients_silencieux,
       ROUND(SUM(ca_2025))     AS ca_2025_expose,
       ROUND(100 * SUM(ca_2025) / (SELECT SUM(ca_net) FROM clean.fact_ventes WHERE date_commande < '2026-01-01'), 1) AS part_ca_2025_pct
FROM inactifs;
-- Résultat : 124 clients silencieux, qui pesaient 214 304 $ en 2025 (12,2 % du CA).

-- Q8 bis. Les 10 plus gros d'entre eux
SELECT c.client_id, c.nom_client, c.type_client, c.pays, MAX(f.date_commande) AS derniere_commande,
       ROUND(SUM(f.ca_net) FILTER (WHERE f.date_commande < '2026-01-01')) AS ca_2025
FROM clean.fact_ventes f
JOIN clean.dim_client c USING (client_id)
GROUP BY c.client_id, c.nom_client, c.type_client, c.pays
HAVING MAX(f.date_commande) < '2026-07-01' AND MIN(f.date_commande) < '2026-01-01'
ORDER BY ca_2025 DESC
LIMIT 10;
-- Résultat : les 10 premiers totalisent 129 226 $ de CA 2025 ; 8 sur 10 sont des grossistes.

-- Q9. Réalisé vs objectif 2026 par pays
-- On agrège chaque table AVANT la jointure, sinon les objectifs seraient comptés plusieurs fois.
WITH r AS (
    SELECT c.pays, SUM(f.ca_net) AS realise
    FROM clean.fact_ventes f JOIN clean.dim_client c USING (client_id)
    WHERE f.date_commande >= '2026-01-01'
    GROUP BY c.pays
), o AS (
    SELECT pays, SUM(objectif_ca) AS objectif FROM clean.objectifs GROUP BY pays
)
SELECT COALESCE(pays, 'TOTAL')                             AS pays,
       ROUND(SUM(realise))                                 AS realise,
       ROUND(SUM(objectif))                                AS objectif,
       ROUND(SUM(realise) - SUM(objectif))                 AS ecart,
       ROUND(100 * SUM(realise) / SUM(objectif), 1)        AS atteinte_pct
FROM r JOIN o USING (pays)
GROUP BY ROLLUP (pays)
ORDER BY (pays IS NULL), atteinte_pct DESC;
-- Résultat : Sénégal 111,6 % · Togo 105,8 % · Cameroun 97,6 % · RDC 95,7 % · Congo 94,0 % · Gabon 93,2 %
--            TOTAL 99,3 % (-15 337 $)
-- Lecture : 2 pays sur 6 atteignent leur objectif, dont le Sénégal avec des remises trois fois supérieures à la normale.

-- ✍️ CONCLUSION SQL
--   1. La marge se perd à deux endroits : remises terrain au Sénégal et au Cameroun, coûts alimentaires partout.
--   2. Les deux problèmes ont une date de début nette : avril 2026 et juillet 2026.
--   3. 124 clients, dont de gros grossistes, ne commandent plus : ils sont à appeler en priorité.
