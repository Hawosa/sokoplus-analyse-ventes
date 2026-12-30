-- =============================================================================
-- SokoPlus Distribution — Étape SQL 3 : profiler les données brutes
-- Règle d'or : on ne nettoie JAMAIS sans avoir d'abord mesuré les problèmes.
-- Les résultats constatés sont notés en commentaire sous chaque contrôle.
-- =============================================================================

-- 0. Volumes bruts
SELECT 'clients' AS table_source, COUNT(*) AS nb FROM raw.clients
UNION ALL SELECT 'commandes', COUNT(*) FROM raw.commandes
UNION ALL SELECT 'lignes_commande', COUNT(*) FROM raw.lignes_commande;
-- Résultat : 914 clients · 14 226 commandes · 35 517 lignes

-- 1. client_id présents plusieurs fois
SELECT client_id, COUNT(*) AS nb
FROM raw.clients
GROUP BY client_id
HAVING COUNT(*) > 1
ORDER BY client_id;
-- Résultat : 14 clients en double

-- 1 bis. Ces doublons sont-ils identiques ? (sinon, il faudrait choisir quelle version garder)
SELECT COUNT(*) AS clients_avec_versions_differentes
FROM (
    SELECT client_id FROM (SELECT DISTINCT * FROM raw.clients) d
    GROUP BY client_id HAVING COUNT(*) > 1
) x;
-- Résultat : 0 -> copies strictement identiques, on peut en garder une sans perte

-- 2. Écritures différentes des villes (les crochets rendent visibles les espaces)
SELECT '[' || ville || ']' AS ecriture, MIN(pays) AS pays, COUNT(*) AS nb
FROM raw.clients
GROUP BY ville
ORDER BY pays, ecriture;
-- Résultat : 25 écritures différentes pour 6 villes réelles (casse, espaces, accents, abréviations)

-- 3. Champs clients vides
SELECT
    COUNT(*) FILTER (WHERE COALESCE(TRIM(type_client), '') = '') AS type_client_vide,
    COUNT(*) FILTER (WHERE COALESCE(TRIM(email), '') = '')       AS email_vide
FROM raw.clients;
-- Résultat : 21 types de client vides · 162 e-mails vides (sur 914 lignes brutes)

-- 4. Formats de date
SELECT
    CASE
        WHEN date_commande ~ '^\d{4}-\d{2}-\d{2}$' THEN 'AAAA-MM-JJ'
        WHEN date_commande ~ '^\d{2}/\d{2}/\d{4}$' THEN 'JJ/MM/AAAA'
        ELSE 'autre'
    END AS format_date,
    COUNT(*)                                 AS nb,
    MAX(SPLIT_PART(date_commande, '/', 2))   AS max_2e_bloc   -- <= 12 : c'est bien le mois
FROM raw.commandes
GROUP BY 1;
-- Résultat : 13 385 AAAA-MM-JJ · 841 JJ/MM/AAAA (2e bloc max = 12) · aucun autre format

-- 5. Valeurs de canal et de statut
SELECT 'canal' AS colonne, canal AS valeur, COUNT(*) AS nb FROM raw.commandes GROUP BY canal
UNION ALL
SELECT 'statut', statut, COUNT(*) FROM raw.commandes GROUP BY statut
ORDER BY colonne, valeur;
-- Résultat : 6 écritures pour 3 canaux · 8 écritures pour 3 statuts

-- 6. Commandes orphelines (client inconnu)
SELECT COUNT(*) AS commandes_orphelines
FROM raw.commandes c
LEFT JOIN raw.clients cl ON cl.client_id = c.client_id
WHERE cl.client_id IS NULL;
-- Résultat : 9 commandes orphelines

-- 7. Lignes de commande en double
SELECT COUNT(*) - COUNT(DISTINCT ligne_id) AS lignes_en_double FROM raw.lignes_commande;
-- Résultat : 150 lignes en double (copies strictement identiques)

-- 8. Valeurs suspectes dans les lignes
SELECT
    COUNT(*) FILTER (WHERE quantite::INT <= 0)                  AS quantites_nulles_ou_negatives,
    COUNT(*) FILTER (WHERE quantite::INT >= 1000)               AS quantites_aberrantes,
    COUNT(*) FILTER (WHERE prix_unitaire LIKE '%,%')            AS prix_avec_virgule,
    COUNT(*) FILTER (WHERE COALESCE(TRIM(remise_pct), '') = '') AS remises_vides
FROM raw.lignes_commande;
-- Résultat : 180 quantités <= 0 · 6 quantités à 9 999 · 1 006 prix avec virgule · 1 422 remises vides

-- ✍️ SYNTHÈSE : règles de nettoyage appliquées à l'étape 4
--   R1  Clients : une seule ligne par client_id.
--   R2  Villes  : 25 écritures ramenées à 6 noms officiels ; espaces retirés.
--   R3  Type de client vide -> 'Non renseigné' (on n'invente pas) ; e-mail vide -> NULL.
--   R4  Dates   : les deux formats convertis en DATE.
--   R5  Canal et statut : 3 libellés officiels chacun.
--   R6  Commandes orphelines exclues (client et pays inconnus).
--   R7  Lignes en double supprimées.
--   R8  Prix '12,50' -> 12.50 ; remise vide -> 0 (hypothèse : pas de remise saisie = pas de remise).
--   R9  Quantités <= 0 ou >= 1000 exclues (erreurs de saisie).
--   R10 Seules les commandes livrées sont analysées (définition validée avec la Direction).
