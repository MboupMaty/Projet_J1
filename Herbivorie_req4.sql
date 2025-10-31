/*
////
-- =========================================================================== A
-- Herbivorie_req4.sql
-- ---------------------------------------------------------------------------
Activité : IFT187_2025-1
Encodage : UTF-8, sans BOM; fin de ligne Unix (LF)
Plateforme : PostgreSQL 9.4 à 17
Responsable : luc.lavoie@usherbrooke.ca
Version : 0.2.0a
Statut : Solutionnaire préliminaire
Résumé : Mise en oeuvre d'une vue unifiée des données météorologiques.
-- =========================================================================== A
*/

/*
////

-- =========================================================================== B
Mise en oeuvre des demandes de modifications Y3, Y4, Y5
(vue unifiée des données météorologiques).

.Notes de mise en oeuvre
a.  aucune.

////
-- =========================================================================== B
*/

--
-- Spécification du schéma
--
SET SCHEMA 'Herbivorie' ;

--
-- Y3.
-- Définir une vue donnant les conditions météorologiques complètes hors précipitation.
-- Maintenir les mêmes identifiants d'attributs qu'en Y1 (voir Meteo_cre.sql).
-- Clarification :
--   Que signifie complète ?
--     Réponse : Toutes les mesures (température ET humidité ET vents ET pression) doivent être présentes

--   Que faire si, pour une date donnée, certaines mesures sont absentes ?
--     Réponse : Le tuple n'est pas retenu (INNER JOIN ne retient que les tuples avec correspondance).
--
--   Toutes les mesures doivent être présentes pour qu'un tuple soit retenu.

--  Seules les dates ayant des observations de température ET d'humidité ET vents ET pression valides apparaissent dans la vue

-- NOTE sur le remplacement de NATURAL JOIN par INNER JOIN explicite :
--   NATURAL JOIN était problématique car il joint automatiquement sur TOUTES les colonnes communes.
--   Or, toutes les tables (ObsTemperature, ObsHumidite, ObsVents, ObsPression) possèdent :
--     - la colonne 'date' (clé primaire)
--     - la colonne 'code_U' (code d'unité de mesure)
--   Avec NATURAL JOIN successifs, PostgreSQL aurait tenté de joindre sur 'date' ET 'code_U',
--   ce qui aurait causé une ambiguïté : la colonne 'code_U' aurait été spécifiée plusieurs fois
--   dans le résultat, provoquant l'erreur "column pres_max specified more than once".
--
--   Solution : Utiliser des INNER JOIN explicites avec ON date = date, qui joignent
--   uniquement sur la date. On sélectionne ensuite manuellement les colonnes désirées,
--   en excluant les doublons (code_U), et en ne prenant la colonne 'note' que depuis ObsTemperature.

CREATE VIEW Meteo_HP
(
  date      ,   -- date de la prise de donnée
  note      ,   -- note supplémentaire à propos des conditions du jour
  temp_min  ,   -- la température minimale,
  temp_max  ,   -- la température maximale,
  hum_min   ,   -- le taux d'humidité absolue minimal (en pourcentage),
  hum_max   ,   -- le taux d'humidité absolue maximal (en pourcentage),
  vent_min  ,   -- la vitesse minimale des vents (en km/h),
  vent_max  ,   -- la vitesse maximale des vents (en km/h),
  pres_min  ,   -- la pression atmosphérique minimale (en hPa),
  pres_max      -- la pression atmosphérique maximale (en hPa)
) AS
    SELECT
      ot.date,
      ot.note,
      ot.temp_min,
      ot.temp_max,
      oh.hum_min,
      oh.hum_max,
      ov.vent_min,
      ov.vent_max,
      op.pres_min,
      op.pres_max
    FROM ObsTemperature ot
      INNER JOIN ObsHumidite oh ON ot.date = oh.date
      INNER JOIN ObsVents ov ON ot.date = ov.date
      INNER JOIN ObsPression op ON ot.date = op.date;

-- Remarque :
-- - INNER JOIN explicite sur 'date' : Garantit que seules les dates présentes dans toutes
--   les tables sont retenues (température ET humidité ET vents ET pression).
-- - Sélection manuelle des colonnes : Évite les doublons et permet de prendre la colonne
--   'note' uniquement depuis ObsTemperature (qui est la seule table à la posséder).
-- - Exclusion de 'code_U' : Cette colonne n'est pas nécessaire dans la vue, car elle est
--   déjà spécifiée dans les commentaires des attributs.

--
-- Y4.
-- Retirer les données météorologiques du 17 au 19 juin si la température minimale
-- rapportée est en deçà de 4 C (le capteur était défectueux).
-- Utiliser l'instruction DELETE.
-- Clarification :
--    Seules les données de températures doivent être détruites.
--    Seule l'année 2016 est concernée.
--
-- Fonctionnement :
--   Supprime tous les enregistrements de ObsTemperature pour la période du 17 au 19 juin 2016
--   dont la température minimale est inférieure à 4°C.
--   Seules les données de températures sont détruites.
--   Les autres mesures (humidité, vents, pression) restent intactes.
--
-- Seuils fixés du projet :
--   - Période : 17 au 19 juin 2016
--   - Seuil : 4°C (capteur défectueux)

CREATE OR REPLACE PROCEDURE deleteTemp(
    date_debut TEXT,
    date_fin TEXT,
    seuil_temp_min INTEGER
)
    LANGUAGE plpgsql
AS $$
DECLARE
    lignes_supprimees INTEGER;
    date_debut_conv DATE_ECO;
    date_fin_conv DATE_ECO;
BEGIN
    -- Conversion des dates
    date_debut_conv := date_eco_conv(date_debut);
    date_fin_conv := date_eco_conv(date_fin);

    -- Suppression
    DELETE FROM ObsTemperature
    WHERE date BETWEEN date_debut_conv AND date_fin_conv
      AND temp_min < seuil_temp_min;

    GET DIAGNOSTICS lignes_supprimees = ROW_COUNT;
    RAISE NOTICE 'Suppression complétée : % lignes supprimées.', lignes_supprimees;
END;
$$;

-- Vérification de la procédure Y4
CALL deleteTemp(
        '2016-06-17', '2016-06-19', 4);

-- Y5.
-- Augmenter les températures rapportées de 10 % entre le 20 et 30 juin
-- (le capteur était mal calibré).
-- Utiliser l'instruction UPDATE.
-- Clarification :
--    Seule l'année 2016 est concernée.
--    L'augmentation est relative à la valeur absolue de la temperature.
--
-- Fonctionnement :
--   Augmente les températures minimales et maximales (temp_min et temp_max)
--   de 10% pour toutes les observations situées entre le 20 et 30 juin 2016.
--
--   Formule appliquée :
--     temp_min_corrigée = temp_min + (10/100) * abs(temp_min)
--     temp_max_corrigée = temp_max + (10/100) * abs(temp_max)
--
-- Clarifications :
--   - L'augmentation est relative à la valeur absolue de la température.
--   - Cela permet de corriger un capteur mal calibré de manière uniforme.
--
-- Exemple :
--   Si temp_min = 20°C → 20 + 0.1 * 20 = 22°C
--   Si temp_min = -10°C → -10 + 0.1 * 10 = -9°C
--
-- Seuils fixés du projet :
--   - Période : 20 au 30 juin 2016
--   - Pourcentage : 10% (capteur mal calibré)

CREATE OR REPLACE PROCEDURE updateTemp(
    date_debut TEXT,
    date_fin TEXT,
    pourcentage NUMERIC
)
    LANGUAGE plpgsql
AS $$
DECLARE
    lignes_modifiees INTEGER;
    date_debut_conv DATE_ECO;
    date_fin_conv DATE_ECO;
BEGIN
    -- Conversion des dates
    date_debut_conv := date_eco_conv(date_debut);
    date_fin_conv := date_eco_conv(date_fin);

    UPDATE ObsTemperature
    SET temp_min = temp_min + (pourcentage / 100.0) * abs(temp_min),
        temp_max = temp_max + (pourcentage / 100.0) * abs(temp_max)
    WHERE date BETWEEN date_debut_conv AND date_fin_conv;

    GET DIAGNOSTICS lignes_modifiees = ROW_COUNT;
    RAISE NOTICE 'Mise à jour complétée : % lignes modifiées.', lignes_modifiees;
END;
$$;
-- Vérification de la procédure Y4
CALL updateTemp('2016-06-20', '2016-06-30', 10);
/*
-- =========================================================================== Z
////
.Contributeurs :
* (CK01) christina.khnaisser@usherbrooke.ca
* (LL01) luc.lavoie@usherbrooke.ca

.Tâches projetées
* ...

.Tâches réalisées
* 2025-02-05 LL01. Revue sommaire
  - Coquilles et ponctuation.
* 2017-09-24 LL01. Création
  - Version initiale.

.Références
* [EPP] {CoFELI}/Exemple/Herbivorie/pub/Herbivorie_EPP.pdf
* [SML] {CoFELI}/Exemple/Herbivorie/pub/Herbivorie_SML.pdf
////

.Adresse, droits d'auteur et copyright :
  Groupe Metis
  Département d'informatique
  Faculté des sciences
  Université de Sherbrooke
  Sherbrooke (Québec)  J1K 2R1
  Canada
  http://info.usherbrooke.ca/llavoie/
  [CC-BY-NC-4.0 (http://creativecommons.org/licenses/by-nc/4.0)]

-- -----------------------------------------------------------------------------
-- fin de {CoFELI}/Exemple/Herbivorie/src/Herbivorie_req4.sql
-- =========================================================================== Z
*/