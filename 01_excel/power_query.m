// =============================================================================
// SokoPlus — requêtes Power Query du classeur 01_excel/sokoplus_preparation.xlsx
// Copie en texte, pour relire et versionner les transformations sur GitHub.
// =============================================================================

// === DossierExcel
// À modifier si le projet change de place : chemin du dossier 01_excel, avec la barre finale
"C:\Users\sall\Desktop\Project\01_excel\" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]

// === produits_clean
let
    Source = Excel.Workbook(File.Contents(DossierExcel & "produits_brut.xlsx"), null, true),
    Feuille = Source{[Item="Catalogue", Kind="Sheet"]}[Data],
    // 1. Le tableau commence en ligne 4 (titre, date de mise à jour et ligne vide au-dessus)
    SansTitre = Table.Skip(Feuille, 3),
    EnTetes = Table.PromoteHeaders(SansTitre, [PromoteAllScalars=true]),
    Renommees = Table.RenameColumns(EnTetes, List.Zip({Table.ColumnNames(EnTetes),
        {"produit_id", "nom_produit", "categorie", "prix_achat", "prix_vente", "fournisseur"}})),
    // 2. Espaces en trop
    Epuree = Table.TransformColumns(Renommees, {}, each if _ is text then Text.Trim(_) else _),
    SansVides = Table.SelectRows(Epuree, each [produit_id] <> null and [produit_id] <> ""),
    // 3-4. Une seule écriture par catégorie ; vide = Électronique (confirmé par le service Achats)
    Officielles = {"Alimentaire", "Boissons", "Hygiène & Entretien", "Petit électroménager", "Électronique"},
    Categories = Table.TransformColumns(SansVides, {{"categorie", each
        if _ = null or _ = "" then "Électronique"
        else List.First(List.Select(Officielles, (c) => Text.Lower(c) = Text.Lower(_)), "À VÉRIFIER : " & _), type text}}),
    // 5. "24,30 $" -> 24.30 (virgule décimale : paramètres régionaux fr-FR)
    EnNombre = (t) => if t is number then t else Number.FromText(Text.Remove(t, {"$", " ", "#(00A0)"}), "fr-FR"),
    Prix = Table.TransformColumns(Categories, {{"prix_achat", EnNombre, type number}, {"prix_vente", EnNombre, type number}}),
    // 6. Un produit apparaît deux fois
    SansDoublon = Table.Distinct(Prix, {"produit_id"}),
    Types = Table.TransformColumnTypes(SansDoublon, {{"produit_id", type text}, {"nom_produit", type text}, {"fournisseur", type text}})
in
    Types

// === objectifs_2026_long
let
    Source = Excel.Workbook(File.Contents(DossierExcel & "objectifs_2026.xlsx"), null, true),
    Feuille = Source{[Item="Objectifs 2026", Kind="Sheet"]}[Data],
    SansTitre = Table.Skip(Feuille, 2),
    EnTetes = Table.PromoteHeaders(SansTitre, [PromoteAllScalars=true]),
    // Retirer la ligne TOTAL et la colonne Total (sinon chaque objectif compterait deux fois)
    SansTotal = Table.SelectRows(EnTetes, each [Pays] <> null and Text.Upper(Text.Trim([Pays])) <> "TOTAL"),
    SansColTotal = Table.RemoveColumns(SansTotal, {"Total"}),
    // Dépivoter : 12 colonnes de mois -> 1 ligne par pays et par mois
    Depivote = Table.UnpivotOtherColumns(SansColTotal, {"Pays", "Ville"}, "mois_txt", "objectif_ca"),
    Mois = {"Janv", "Févr", "Mars", "Avr", "Mai", "Juin", "Juil", "Août", "Sept", "Oct", "Nov", "Déc"},
    AvecDate = Table.AddColumn(Depivote, "mois", each #date(2026, List.PositionOf(Mois, [mois_txt]) + 1, 1), type date),
    Colonnes = Table.SelectColumns(AvecDate, {"Pays", "Ville", "mois", "objectif_ca"}),
    Renommees = Table.RenameColumns(Colonnes, {{"Pays", "pays"}, {"Ville", "ville"}}),
    Types = Table.TransformColumnTypes(Renommees, {{"pays", type text}, {"ville", type text}, {"objectif_ca", type number}})
in
    Types
