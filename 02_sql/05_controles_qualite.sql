-- =============================================================================
-- SokoPlus Distribution — Étape SQL 5 : contrôler le nettoyage
-- Un analyste senior prouve que ses chiffres sont justes AVANT de les présenter.
-- =============================================================================

-- 1. Ce que le nettoyage a retiré
SELECT etape, nb FROM (
              SELECT 1 AS ordre, 'Clients bruts' AS etape,       COUNT(*) AS nb FROM raw.clients
    UNION ALL SELECT 2, 'Clients uniques',                       COUNT(*) FROM clean.dim_client
    UNION ALL SELECT 3, 'Commandes brutes',                      COUNT(*) FROM raw.commandes
    UNION ALL SELECT 4, 'Commandes rattachées à un client',      COUNT(*) FROM clean.commandes
    UNION ALL SELECT 5, 'Commandes livrées',                     COUNT(*) FROM clean.commandes WHERE statut = 'Livrée'
    UNION ALL SELECT 6, 'Lignes brutes',                         COUNT(*) FROM raw.lignes_commande
    UNION ALL SELECT 7, 'Lignes sans doublon',                   COUNT(DISTINCT ligne_id) FROM raw.lignes_commande
    UNION ALL SELECT 8, 'Lignes de commandes livrées',           COUNT(DISTINCT l.ligne_id)
                         FROM raw.lignes_commande l JOIN clean.commandes c USING (commande_id) WHERE c.statut = 'Livrée'
    UNION ALL SELECT 9, 'Lignes retenues (fact_ventes)',         COUNT(*) FROM clean.fact_ventes
) t ORDER BY ordre;
-- Résultat : 914 -> 900 clients · 14 226 -> 14 217 -> 13 201 commandes livrées
--            35 517 -> 35 367 -> 32 813 -> 32 641 lignes retenues
-- Entre 32 813 et 32 641 : 172 lignes à quantité impossible (<= 0 ou >= 1000).

-- 2. Il ne reste que 6 villes et 3 canaux propres (aucun NULL)
SELECT 'ville' AS colonne, ville AS valeur, COUNT(*) AS nb FROM clean.dim_client GROUP BY ville
UNION ALL
SELECT 'canal', canal, COUNT(*) FROM clean.commandes GROUP BY canal
UNION ALL
SELECT 'statut', statut, COUNT(*) FROM clean.commandes GROUP BY statut
ORDER BY colonne, valeur;
-- Résultat : 6 villes, 3 canaux, 3 statuts, aucun NULL.

-- 3. Dates : aucune valeur vide, période complète
SELECT COUNT(*) FILTER (WHERE date_commande IS NULL) AS dates_vides,
       MIN(date_commande) AS premiere, MAX(date_commande) AS derniere,
       COUNT(DISTINCT DATE_TRUNC('month', date_commande)) AS mois_couverts
FROM clean.commandes;
-- Résultat : 0 date vide · du 01/01/2025 au 31/12/2026 · 24 mois couverts.

-- 4. Cohérence comptable : CA brut − remises = CA net ; CA net − coût = marge (à l'arrondi près)
SELECT COUNT(*) FILTER (WHERE ABS(ca_brut - montant_remise - ca_net) > 0.011) AS lignes_ca_incoherentes,
       COUNT(*) FILTER (WHERE ABS(ca_net - cout_total - marge_brute) > 0.011) AS lignes_marge_incoherentes,
       ROUND(SUM(ca_brut - montant_remise - ca_net), 2)                       AS ecart_total_ca
FROM clean.fact_ventes;
-- Résultat : 0 ligne incohérente · 8,03 $ d'écart cumulé sur 3,9 M$, dû aux arrondis au centime.

-- 5. Chiffres de référence par année
SELECT EXTRACT(YEAR FROM date_commande)::INT AS annee,
       ROUND(SUM(ca_net))          AS ca_net,
       ROUND(SUM(marge_brute))     AS marge_brute,
       COUNT(DISTINCT commande_id) AS commandes
FROM clean.fact_ventes
GROUP BY 1 ORDER BY 1;
-- Résultat : 2025 = 1 750 572 $ (marge 364 643 $) · 2026 = 2 166 163 $ (marge 423 594 $).

-- 6. Test bloquant : le script s'arrête en erreur si un chiffre de contrôle n'est pas retrouvé
DO $$
BEGIN
    ASSERT (SELECT COUNT(*) FROM clean.dim_client)  = 900,   'Clients : attendu 900';
    ASSERT (SELECT COUNT(*) FROM clean.dim_produit) = 48,    'Produits : attendu 48';
    ASSERT (SELECT COUNT(*) FROM clean.objectifs)   = 72,    'Objectifs : attendu 72';
    ASSERT (SELECT COUNT(*) FROM clean.fact_ventes) = 32641, 'Ventes : attendu 32 641 lignes';
    ASSERT (SELECT ROUND(SUM(ca_net)) FROM clean.fact_ventes WHERE date_commande <  '2026-01-01') = 1750572, 'CA net 2025';
    ASSERT (SELECT ROUND(SUM(ca_net)) FROM clean.fact_ventes WHERE date_commande >= '2026-01-01') = 2166163, 'CA net 2026';
    ASSERT NOT EXISTS (SELECT 1 FROM clean.dim_client WHERE ville IS NULL),                      'Ville inconnue';
    ASSERT NOT EXISTS (SELECT 1 FROM clean.commandes WHERE canal IS NULL OR statut IS NULL
                                                        OR date_commande IS NULL),               'Commande incomplète';
    RAISE NOTICE 'Tous les chiffres de contrôle sont retrouvés.';
END $$;
